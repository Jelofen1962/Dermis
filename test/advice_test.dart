import 'dart:convert';
import 'package:dermis/advice.dart';
import 'package:dermis/history.dart';
import 'package:dermis/gap_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const sample =
    '''{"explanation":{"summary":"بررسی عکس، نور","why":"پاسخ } و [","caution":"احتیاط"},"products":[{"id":"p1","kind":"spf","name":"ضدآفتاب","reason":"محافظت"},{"id":"p2","kind":"cream","name":"کرم","reason":"مراقبت"}],"routine":[{"period":"am","time":"08:00","product":"p1","use":"طبق راهنما"},{"period":"pm","time":"21:00","product":"p2","use":"کم"}]}''';

void main() {
  test('prompt example validates and excludes archive identifiers', () {
    final a = Analysis(
      DateTime(2026, 1, 12),
      {
        whole: {'value': 1.2345},
      },
      {},
      {},
    );
    final text = prompt(a, {0: questions.values.first.first});
    expect(text, isNot(contains(a.id)));
    expect(text, isNot(contains(a.date)));
    expect(text, contains('1.23}'));
    expect(text, contains(questions.keys.first));
    expect(
      Guide(
        jsonDecode(
          instructions.split('\n').firstWhere((s) => s.startsWith('{')),
        ),
      ).steps,
      hasLength(2),
    );
  });
  test('reject truncated responses and duplicate sections', () {
    for (final s in [
      sample.substring(0, sample.length - 1),
      sample.replaceFirst('{', '{"routine":[],'),
    ]) {
      final stream = GuideStream((_) {});
      expect(() {
        stream.add(s);
        stream.finish();
      }, throwsFormatException);
    }
  });
  test('three completed parts across arbitrary chunks', () {
    final parts = <int>[];
    final parser = GuideStream((p) => parts.add(p.length));
    for (final c in sample.split('')) {
      parser.add(c);
    }
    final g = parser.finish();
    expect(parts, [1, 2, 3]);
    expect(g.steps.last.minute, 1260);
    expect(g.steps.first.product, 'ضدآفتاب');
  });
  test(
    'invalid timing, unknown products and extra fields cannot change a plan',
    () {
      for (final s in [
        sample.replaceFirst('21:00', '27:80'),
        sample.replaceFirst('"product":"p1"', '"product":"p8"'),
        sample.replaceFirst('"name"', '"url"'),
        sample.replaceFirst('"pm"', '"am"'),
      ]) {
        expect(() => Guide(jsonDecode(s)), throwsFormatException);
      }
    },
  );
  test(
    'GapGPT uses a single fixed streaming request, including split UTF8',
    () async {
      var calls = 0;
      final client = MockClient.streaming((req, body) async {
        calls++;
        expect(req.url.toString(), 'https://api.gapgpt.ir/v1/chat/completions');
        expect(req.followRedirects, isFalse);
        expect(req.headers['Authorization'], 'Bearer synthetic');
        final payload = jsonDecode(await body.bytesToString());
        expect(payload['model'], 'custom/flash');
        expect(payload['stream'], true);
        expect(payload['response_format']['type'], 'json_object');
        expect(jsonEncode(payload), isNot(contains('synthetic')));
        final event = jsonEncode({
          'choices': [
            {
              'delta': {'content': sample},
            },
          ],
        });
        final raw = utf8.encode('data: $event\r\n\r\ndata: [DONE]\n\n');
        return http.StreamedResponse(
          Stream.fromIterable(raw.map((b) => [b])),
          200,
        );
      });
      final guide = await GuideApi(
        client,
        model: 'custom/flash',
      ).generate('synthetic', 'بررسی', (_) {});
      expect(guide.products, hasLength(2));
      expect(calls, 1);
    },
  );
  test('incomplete streams and HTTP errors fail closed', () async {
    for (final status in [200, 302, 401, 429]) {
      final api = GuideApi(
        MockClient(
          (_) async => http.Response('data: {"choices":[]}\n', status),
        ),
      );
      await expectLater(
        api.generate('synthetic', 'متن', (_) {}),
        throwsA(status == 200 ? isA<FormatException>() : isA<ProviderError>()),
      );
    }
  });
  test('Gemini dev probe and stream are separate and pinned', () async {
    final api = GuideApi(
      MockClient((request) async {
        expect(request.url.host, 'generativelanguage.googleapis.com');
        expect(request.headers['x-goog-api-key'], 'synthetic');
        expect(request.url.path, contains('gemini-3.8-flash'));
        final probe = request.url.path.endsWith(':generateContent');
        if (probe) expect(request.body, isNot(contains('private-input')));
        final event = jsonEncode({
          'candidates': [
            {
              'content': {
                'parts': [
                  {'text': probe ? 'OK' : sample},
                ],
              },
              'finishReason': 'STOP',
            },
          ],
        });
        return http.Response.bytes(
          utf8.encode(probe ? event : 'data: $event\n\n'),
          200,
        );
      }),
      gemini: true,
    );
    await api.testConnection('synthetic');
    final guide = await api.generate('synthetic', 'private-input', (_) {});
    expect(guide.steps.length, 2);
  });
}
