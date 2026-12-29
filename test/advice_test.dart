import 'dart:convert';
import 'package:dermis/advice.dart';
import 'package:dermis/history.dart';
import 'package:dermis/aimony.dart';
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
    'guide relay receives the optional image and no provider token',
    () async {
      final endpoint = Uri.https('guide.example.test', '/v1/guide');
      final client = MockClient((request) async {
        expect(request.url, endpoint);
        expect(request.followRedirects, false);
        expect(request.headers['authorization'], isNull);
        expect(jsonDecode(request.body), {'prompt': 'نمونه', 'image': 'AQID'});
        return http.Response.bytes(utf8.encode(sample), 200);
      });
      final guide = await GuideService(
        client,
        endpoint: endpoint,
      ).generate('نمونه', photo: base64Decode('AQID'));
      expect(guide.steps, hasLength(2));
    },
  );
}
