import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dermis/advice.dart' show Guide;
import 'advice_test.dart' show sample;
import 'package:dermis/history.dart';
import 'package:dermis/history_page.dart';
import 'package:dermis/progress_page.dart';
import 'package:dermis/regions.dart';
import 'package:dermis/report.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_test/flutter_test.dart';

import 'report_test.dart' show demo, portrait;

HistoryEntry example(int day, double? score) {
  final item = Analysis(
    DateTime(2026, 1, day),
    {
      whole: {if (score != null) indexMetric: score, 'Measured regions': 4},
      'Left cheek': {'Redness': -day.toDouble()},
    },
    {whole: '4 measured', 'Left cheek': 'Good'},
    {},
  );
  return HistoryEntry(Directory('test-$day'), item, 'Day $day', null);
}

class _Store extends HistoryStore {
  _Store() : super(Directory('unused'));

  final items = [example(3, 54), example(2, null), example(1, 50)];

  @override
  Future<List<HistoryEntry>> load() async => items.toList();

  @override
  Future<void> remove(HistoryEntry entry) async {
    items.remove(entry);
  }
}

void main() {
  test(
    'online history survives restart without inventing measurements',
    () async {
      final root = await Directory.systemTemp.createTemp('online-');
      addTearDown(() => root.delete(recursive: true));
      final now = DateTime.now();
      final id = now.microsecondsSinceEpoch.toString();
      final photo = Uint8List.fromList([1, 2, 3]);
      await HistoryStore(root).saveOnline(id, Guide(jsonDecode(sample)), photo);
      final store = HistoryStore(root);
      final entry = (await store.load()).single;
      expect(entry.id, id);
      expect(entry.guide!.steps, hasLength(2));
      expect(await entry.photo!.readAsBytes(), photo);
      expect(await store.latest(), isNull);
      expect((await store.latest(withPhoto: true))!.id, id);
      await store.rename(entry, 'test');
      expect((await store.load()).single.title, 'test');
      await store.remove(entry);
      expect(await store.load(), isEmpty);
    },
  );
  test(
    'shared worker snapshot invalidates on save, rename and removal',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final root = await Directory.systemTemp.createTemp('index-');
      const channel = MethodChannel('dermis/photo');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async => root.path);
      addTearDown(() async {
        messenger.setMockMethodCallHandler(channel, null);
        await root.delete(recursive: true);
      });
      final store = await HistoryStore.open();
      expect(await store.load(), isEmpty);
      await store.save(Analysis.capture(demo(portrait())), 'first', null);
      final second = await HistoryStore.open();
      final item = (await second.load()).single;
      expect(item.name, 'first');
      await store.rename(item, 'updated');
      expect((await second.load()).single.name, 'updated');
      await second.remove(item);
      expect(await store.load(), isEmpty);
    },
  );
  test('saves compact metrics, preserving partial and unavailable results', () {
    final report = demo(portrait());
    final json = jsonEncode(Analysis.capture(report));
    expect(json, isNot(contains('"pixels":')));
    expect(json, isNot(contains('bounds')));
    final item = Analysis.decode(json);
    expect(item.index, isNull);
    expect(item.values[whole]!['Strong regions'], 5);
    expect(item.predictions, report.predictions);
    final cheek = item.values['Left cheek']!;
    final texture = report.readings[Zone.left]!.texture;
    expect(cheek['Irregular texture (%)'], texture * 100);
    expect(cheek['Pore-like dots (count)'], isNull);
    expect(cheek['Highlights (count)'], 0);
    final weak = Analysis.capture(demo(portrait(focus: 80)));
    expect(weak.index, isNull);
    expect(weak.quality['Left cheek'], 'Limited');
    expect(changeText(weak.index, item.index), 'نامشخص');
    expect(changeText(15.75, 12.5), '-3.25');
    expect(changeText(1, 4), '+3');
    expect(() => Analysis.decode('{"version":2}'), throwsFormatException);
  });

  test('saves only opted-in photos and recovers after restart', () async {
    final root = await Directory.systemTemp.createTemp('dermis-test-');
    addTearDown(() => root.delete(recursive: true));
    final store = HistoryStore(root);
    final report = demo(portrait());
    final first = Analysis.capture(report);
    final last = Analysis.capture(
      PhotoReport(DateTime(2026, 2), report.readings, 'OK', {}),
    );
    final preview = Uint8List.fromList([1, 2, 3]);
    await store.save(last, 'Second', preview);
    await store.save(first, 'First', null);
    await expectLater(
      store.save(first, 'Duplicate', preview),
      throwsA(isA<FileSystemException>()),
    );
    final fresh = HistoryStore(root);
    final entries = await fresh.load();
    expect(entries.map((e) => e.title), ['Second', 'First']);
    expect(entries.last.photo, isNull);
    expect(await entries.first.photo!.readAsBytes(), preview);
    expect(await fresh.contains(last.time), isTrue);
    await fresh.rename(entries.last, ' First photo ');
    expect((await fresh.load()).last.title, 'First photo');
    await fresh.remove(entries.first);
    expect(await fresh.contains(last.time), isFalse);
    expect(await entries.first.photo!.exists(), isFalse);
    await root.createTemp('draft-');
    final remaining = await fresh.load();
    expect(remaining.first.title, 'First photo');
    expect(remaining.last.analysis, isNull);
    for (final entry in remaining) {
      await fresh.remove(entry);
    }
    expect(await fresh.load(), isEmpty);
  });

  testWidgets('preview storage is off by default', (tester) async {
    final report = demo(portrait());
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => saveAnalysis(context, report, Uint8List(0)),
            child: const Text('Save entry'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Save entry'));
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);
    await tester.tap(find.text('برگشت'));
    await tester.pumpAndSettle();
    expect(find.text('همراه با عکس'), findsNothing);
  });

  testWidgets('one online scan stays compact on a narrow RTL screen', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    final id = DateTime(2026, 1, 1, 14, 37).microsecondsSinceEpoch.toString();
    final store = _Store();
    store.items
      ..clear()
      ..add(
        HistoryEntry(Directory(id), null, '', null, Guide(jsonDecode(sample))),
      );
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: HistoryPage(store),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final row = find.byKey(ValueKey('entry-$id'));
    expect(tester.getSize(row).height, lessThanOrEqualTo(68));
    expect(find.byIcon(Icons.schedule_rounded), findsOneWidget);
    for (final label in ['آنلاین', '۱۴:۳۷']) {
      final rich = tester.widget<RichText>(
        find.descendant(of: find.text(label), matching: find.byType(RichText)),
      );
      expect(rich.text.style?.decoration, TextDecoration.none);
    }
    expect(find.text('مقایسه'), findsNothing);
    expect(
      tester.getCenter(find.byIcon(Icons.document_scanner_outlined)).dx,
      greaterThan(tester.getCenter(find.textContaining('آنلاین')).dx),
    );
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.text('نتیجه‌ی بررسی آنلاین'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
  });

  testWidgets('compares in time order and confirms deletion', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final store = _Store();
    await tester.pumpWidget(MaterialApp(home: HistoryPage(store)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('مقایسه'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('مقایسه (۲/۲)'));
    await tester.pumpAndSettle();
    expect(find.text('قبل و بعد'), findsOneWidget);
    await tester.tap(find.text('جزئیات اندازه‌گیری‌ها'));
    await tester.pumpAndSettle();
    expect(find.text('تغییر +۴.۰۰'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('لغو'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('گزینه‌های تاریخچه'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حذف کل تاریخچه'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('برگشت'));
    await tester.pumpAndSettle();
    expect(store.items, hasLength(3));
    await tester.tap(find.byTooltip('گزینه‌های تاریخچه'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حذف کل تاریخچه'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حذف همه'));
    await tester.pumpAndSettle();
    expect(store.items, isEmpty);
    expect(find.text('هنوز بررسی‌ای ذخیره نشده است'), findsOneWidget);
  });

  testWidgets('chart skips gaps and shows negative data', (tester) async {
    final entries = _Store().items;
    await tester.pumpWidget(MaterialApp(home: ProgressPage(entries)));
    expect(find.text('+۴.۰۰'), findsOneWidget);
    expect(find.textContaining('۲ از ۳'), findsOneWidget);
    await tester.tap(find.text('گونه‌ی چپ'));
    await tester.pumpAndSettle();
    expect(find.text('-۲.۰۰'), findsWidgets);
    expect(find.textContaining('۳ از ۳'), findsOneWidget);
  });
}
