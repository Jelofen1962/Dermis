import 'dart:io';

import 'package:dermis/advice.dart';
import 'package:dermis/history.dart';
import 'package:dermis/care.dart';
import 'package:dermis/patterns.dart';
import 'package:dermis/main.dart';
import 'package:dermis/regions.dart';
import 'package:dermis/resume.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'report_test.dart' show demo, portrait;

void main() {
  test(
    '100 distinct optional prompts per cycle even after reopening',
    () async {
      final dir = await Directory.systemTemp.createTemp('deck-');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/resume.json');
      var state = ResumeState();
      await state.load(file);
      expect(questions.length, 100);
      int? last;
      for (var cycle = 0; cycle < 2; cycle++) {
        final seen = <int>{};
        for (var i = 0; i < 100; i++) {
          if (i == 37 || i == 0) {
            state = ResumeState();
            await state.load(file);
          }
          final id = await state.draw();
          expect(id, isNot(last));
          expect(seen.add(id), isTrue);
          expect(questions.values.elementAt(id), isNotEmpty);
          last = id;
        }
      }
    },
  );

  test(
    'checkpoints survive restart and answers belong only to their scan',
    () async {
      final dir = await Directory.systemTemp.createTemp('state-');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/resume.json');
      final s = ResumeState();
      await s.load(file);
      s
        ..day = DateTime(2026, 3, 4)
        ..period = 1
        ..route = 'guide'
        ..tab = 2
        ..metric = 3
        ..zone = 1
        ..photoId = 'a'
        ..guideId = 'b';
      s.offsets['photo'] = 75;
      s.comparison.addAll(['a', 'b']);
      s.chartMetric = 'Model spot candidates';
      s.record('a', {0: questions.values.first.first});
      await s.persist();
      final t = ResumeState();
      await t.load(file);
      expect(
        (t.day, t.period, t.route, t.tab, t.metric, t.zone),
        (s.day, 1, 'guide', 2, 3, 1),
      );
      expect(t.answers('a'), s.answers('a'));
      expect(t.comparison, {'a', 'b'});
      expect(t.chartMetric, s.chartMetric);
      expect(t.answers('b'), isEmpty);
      expect(t.offsets['photo'], 75);
      t.forget('a');
      expect(t.answers('a'), isEmpty);
      expect(t.comparison, {'b'});
      expect(t.guideId, 'b');
      expect(t.photoId, isNull);
      expect(t.offsets, isEmpty);
    },
  );

  test(
    'only the most recent valid scan strictly under three hours qualifies',
    () async {
      final root = await Directory.systemTemp.createTemp('replace-');
      addTearDown(() => root.delete(recursive: true));
      final store = HistoryStore(root);
      final report = demo(portrait());
      final scan = Analysis.capture(report);
      expect(await store.replaceCandidate(scan.time), isNull);
      await store.save(scan, 'first', null);
      await Directory('${root.path}/${int.parse(scan.id) + 1}').create();
      expect(await store.replaceCandidate(scan.time), isNull);
      expect(
        await store.replaceCandidate(
          scan.time.subtract(const Duration(minutes: 1)),
        ),
        isNull,
      );
      expect(
        (await store.replaceCandidate(
          scan.time.add(
            const Duration(hours: 3) - const Duration(microseconds: 1),
          ),
        ))?.analysis?.id,
        scan.id,
      );
      expect(
        await store.replaceCandidate(scan.time.add(const Duration(hours: 3))),
        isNull,
      );
      expect(await store.latest(withPhoto: true), isNull);
      await expectLater(
        store.save(scan, 'new', null),
        throwsA(isA<FileSystemException>()),
      );
      expect((await store.latest())!.name, 'first');
    },
  );

  testWidgets('replace, keep and dismiss have distinct safe results', (
    tester,
  ) async {
    final entry = HistoryEntry(
      Directory('unused'),
      Analysis.capture(demo(portrait())),
      '',
      null,
    );
    bool? answer;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => TextButton(
            onPressed: () async {
              answer = await askReplace(ctx, entry, true);
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    for (final label in ['خیر، هر دو بمانند', 'بله، جایگزین شود', null]) {
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      if (label == null) {
        await tester.tapAt(const Offset(4, 4));
      } else {
        await tester.tap(find.text(label));
      }
      await tester.pumpAndSettle();
      expect(answer, label == 'بله، جایگزین شود');
    }
  });

  testWidgets('creator links are opt-in and use the two native openers', (
    tester,
  ) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    final methods = <String>[];
    messenger.setMockMethodCallHandler(bridge, (call) async {
      methods.add(call.method);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(bridge, null));
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => TextButton(
            onPressed: () => creatorMessage(ctx),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text(rights), findsOneWidget);
    expect(methods, isEmpty);
    for (final label in ['تماس تلفنی', 'تلگرام']) {
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    expect(methods, ['dialCreator', 'telegramCreator']);
  });

  testWidgets('vertical picker selects an area without moving the page', (
    tester,
  ) async {
    Zone? zone;
    PatternKind? selected;
    final kind = PatternKind.values.first;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 100,
            height: 330,
            child: LayerPicker(
              zones: Zone.values,
              selected: null,
              pattern: null,
              counts: {kind: 2},
              selectZone: (z) => zone = z,
              selectPattern: (k) => selected = k,
            ),
          ),
        ),
      ),
    );
    expect(
      tester.getCenter(find.text('بینی')).dy,
      greaterThan(tester.getCenter(find.text('پیشانی')).dy),
    );
    await tester.tap(find.text('بینی'));
    await tester.pumpAndSettle();
    expect(zone, Zone.nose);
    await tester.tap(find.bySemanticsLabel('لایه‌ها'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining(patternNames.first));
    await tester.pumpAndSettle();
    expect(selected, kind);
  });
}
