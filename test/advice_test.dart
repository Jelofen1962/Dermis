import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:dermis/advice.dart';
import 'package:dermis/advice_history.dart';
import 'package:dermis/gap_api.dart';
import 'package:dermis/gap_page.dart';
import 'package:dermis/history.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Analysis sample(int day) => Analysis(
  DateTime(2026, 1, day),
  {
    whole: {'Measured regions': 1},
    'Left cheek': {'Lightness (L*)': 50},
  },
  {'Left cheek': 'Limited'},
  {},
);

void main() {
  test('default ZIP contains only the report, measurements and prompt', () {
    final input = AdviceInput(sample(2), [], {}, {});
    final bytes = zipFiles(input.files(utf8.encode('synthetic report')));
    final archive = ZipDecoder().decodeBytes(bytes);
    expect(archive.files.map((f) => f.name), [
      'analysis.json',
      'prompt.txt',
      'report.pdf',
    ]);
    final prompt = utf8.decode(archive.findFile('prompt.txt')!.content);
    expect(prompt, input.prompt);
    expect(prompt, contains('منبع یا قیمت نساز'));
    expect(input.message, isNot(contains('profile.json')));
    expect(input.message, isNot(contains('history.json')));
    expect(input.message, contains('Limited'));
    expect(jsonEncode(input.request('demo')), isNot(contains('image_url')));
  });

  test('explicit selections appear in both transfer formats', () {
    final input = AdviceInput(
      sample(2),
      [sample(1)],
      {'Response language': 'فارسی'},
      {
        'maps/red.png': Uint8List.fromList([1, 2]),
        'photos/portrait.jpg': Uint8List.fromList([3, 4]),
      },
    );
    final files = input.files(Uint8List(2));
    expect(utf8.decode(files['profile.json']!), contains('فارسی'));
    expect(utf8.decode(files['history.json']!), contains(sample(1).id));
    expect(input.prompt, contains('maps/red.png'));
    final body = jsonEncode(input.request('vision'));
    expect(body, contains('data:image/png;base64,AQI='));
    expect(body, contains('data:image/jpeg;base64,AwQ='));
    expect(body, contains('فارسی'));
    expect(body, isNot(contains('report.pdf')));
  });

  test('model lookup is separate from the authorized chat call', () async {
    const key = 'synthetic-key';
    final input = AdviceInput(sample(2), [], {}, {});
    var calls = 0;
    final api = GapApi(
      MockClient((req) async {
        calls++;
        expect(req.url.origin, 'https://api.gapgpt.ir');
        expect(req.headers['Authorization'], 'Bearer $key');
        expect(req.body, isNot(contains(key)));
        if (req.method == 'GET') {
          expect(req.url.path, '/v1/models');
          expect(req.body, isEmpty);
          return http.Response(
            '{"data":[{"id":"z"},{"id":"a"},{"id":"a"}]}',
            200,
          );
        }
        expect(req.url.path, '/v1/chat/completions');
        expect(jsonDecode(req.body)['model'], 'a');
        expect(req.body, contains('Lightness'));
        return http.Response(
          '{"choices":[{"message":{"content":"reply $key"}}]}',
          200,
        );
      }),
    );
    expect(await api.models(key), ['a', 'z']);
    expect(calls, 1);
    expect(await api.recommend(key, 'a', input), 'reply [redacted]');
    expect(calls, 2);
  });

  test(
    'credentials and provider errors are never returned as advice',
    () async {
      final input = AdviceInput(sample(2), [], {}, {});
      var count = 0;
      final api = GapApi(
        MockClient((req) async {
          count++;
          return http.Response('sensitive error', 401);
        }),
      );
      await expectLater(api.models('bad\nkey'), throwsA(isA<GapError>()));
      expect(count, 0);
      await expectLater(
        api.recommend('secret', 'a', input),
        throwsA(
          isA<GapError>().having(
            (e) => e.message,
            'error',
            contains('API key'),
          ),
        ),
      );
      expect(count, 1);
    },
  );

  test('profile and advice persist separately and can be deleted', () async {
    final dir = await Directory.systemTemp.createTemp('advice-');
    addTearDown(() => dir.delete(recursive: true));
    final store = AdviceStore(dir);
    await store.setProfile({'Country': 'IR'});
    final a = Advice(DateTime(2026, 2), sample(1).time, 'Imported', 'سلام');
    await store.save(a);
    final fresh = AdviceStore(dir);
    final item = (await fresh.load()).single;
    expect(await fresh.profile(), {'Country': 'IR'});
    expect(item.analysis.isAtSameMomentAs(sample(1).time), isTrue);
    expect(item.text, 'سلام');
    await fresh.setProfile({});
    expect(await fresh.profile(), isEmpty);
    await fresh.remove(item);
    expect(await store.load(), isEmpty);
  });

  testWidgets('manual model entry requires confirmation before sending', (
    tester,
  ) async {
    final input = AdviceInput(sample(2), [], {}, {});
    await tester.pumpWidget(MaterialApp(home: GapPage(input)));
    await tester.enterText(find.byType(TextField).first, 'synthetic-key');
    await tester.enterText(find.byType(TextField).last, 'chosen-model');
    await tester.pumpAndSettle();
    final button = find.text('بررسی هزینه و تأیید');
    await tester.scrollUntilVisible(
      button,
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.textContaining('chosen-model از طریق'), findsOneWidget);
    expect(find.text('تأیید و ارسال'), findsOneWidget);
    await tester.tap(find.text('برگشت'));
    await tester.pumpAndSettle();
    expect(find.text('تأیید و ارسال'), findsNothing);
    await tester.scrollUntilVisible(
      button,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(button, findsOneWidget);
  });

  testWidgets('pasted responses are associated with the selected analysis', (
    tester,
  ) async {
    Advice? imported;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              final page = ImportPage(sample(1).time);
              imported = await Navigator.push<Advice>(
                context,
                MaterialPageRoute(builder: (_) => page),
              );
            },
            child: const Text('Import'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Import'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'پاسخ');
    await tester.tap(find.text('نمایش پاسخ'));
    await tester.pumpAndSettle();
    expect(imported!.text, 'پاسخ');
    expect(imported!.analysis, sample(1).time);
  });
}
