import 'dart:io';
import 'dart:async';
import 'package:dermis/main.dart';
import 'package:dermis/care.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only explicit daily rows can become steps', () {
    final rows = parseSteps(
      '## برنامه\nصبح | شوینده | آب ولرم\nشب | **کرم** | لایه نازک\nصبح | شوینده | تکرار\nهفتگی | ماسک | گاهی',
    );
    expect(rows.map((s) => s.period), [0, 1]);
    expect(rows.last.product, 'کرم');
    expect(rows.first.detail, 'آب ولرم');
    expect(parseSteps('صبح | نام \n دارو'), isEmpty);
    final defaults = Care();
    expect(defaults.api, isFalse);
    expect(defaults.reminders, [-1, -1]);
  });
  test('local care settings and daily steps survive restart', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final folder = await Directory.systemTemp.createTemp('care-');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(bridge, (call) async {
      expect(call.method, 'historyPath');
      return '${folder.path}/history';
    });
    addTearDown(() async {
      messenger.setMockMethodCallHandler(bridge, null);
      await folder.delete(recursive: true);
    });
    final first = Care();
    await first.load();
    first.name = 'مهسا';
    first.autoSave = false;
    first.api = true;
    first.steps = parseSteps('صبح | کرم | لایه نازک');
    first.done['2026-01-01'] = {0};
    await first.persist();
    final second = Care();
    await second.load();
    expect(second.name, first.name);
    expect(second.autoSave, isFalse);
    expect(second.api, isTrue);
    expect(second.steps.single.product, 'کرم');
    expect(second.done['2026-01-01'], {0});
    expect(second.done['2026-01-02'], isNull);
  });
  testWidgets('profile requires a name before continuing', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: studioTheme(),
        home: ProfileEditor(first: true, finish: () {}),
      ),
    );
    expect(find.byType(TextFormField), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.enterText(find.byType(TextFormField), 'باران');
    await tester.pump();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );
  });
  testWidgets(
    'scan lock cancels without writing history and handles power saver',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 760);
      addTearDown(tester.view.reset);
      final messenger = tester.binding.defaultBinaryMessenger;
      final pending = Completer<void>();
      final methods = <String>[];
      messenger.setMockMethodCallHandler(bridge, (call) async {
        methods.add(call.method);
        if (call.method == 'camera') await pending.future;
        if (call.method == 'choose') throw PlatformException(code: 'power');
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(bridge, null));
      await tester.pumpWidget(
        MaterialApp(
          theme: studioTheme(),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: PhotoPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('عکس بگیر'));
      await tester.pumpAndSettle();
      expect(find.text('انتخاب از گالری'), findsNothing);
      await tester.tap(find.text('لغو و پاک کردن این بررسی'));
      pending.complete();
      await tester.pumpAndSettle();
      expect(methods, ['camera', 'cancelScan', 'endScan']);
      await tester.tap(find.text('انتخاب از گالری'));
      await tester.pumpAndSettle();
      expect(find.text(powerNote), findsOneWidget);
      expect(methods, isNot(contains('historyPath')));
    },
  );
}
