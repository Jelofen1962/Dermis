import 'dart:io';
import 'dart:convert';
import 'package:dermis/advice.dart';
import 'advice_test.dart' show sample;
import 'dart:async';
import 'package:dermis/main.dart';
import 'package:dermis/care.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
    first.dark.value = true;
    first.skipOffer = true;
    first.mode = ScanMode.online;
    await first.install('1', Guide(jsonDecode(sample)));
    final today = dayKey(DateTime.now());
    first.done[today] = {0, 1};
    final replacement = Guide(jsonDecode(sample.replaceFirst('کرم', 'آبرسان')));
    await first.previewGuide('2', replacement);
    expect(first.active, '1');
    expect(first.done[today], {0, 1});
    first.done['2026-01-01'] = {0};
    await first.persist();
    final second = Care();
    await second.load();
    expect(second.name, first.name);
    expect(second.autoSave, isFalse);
    expect(second.dark.value, isTrue);
    expect(second.skipOffer, isTrue);
    expect(second.mode, ScanMode.online);
    expect(second.guides['1']!.products, hasLength(2));
    expect(second.steps.last.product, 'کرم');
    expect(second.done['2026-01-01'], {0});
    expect(second.done['2026-01-02'], isNull);
    await second.install(
      '2',
      Guide(jsonDecode(sample.replaceFirst('کرم', 'آبرسان'))),
    );
    final third = Care();
    await third.load();
    expect(third.done[today], {0});
    expect(third.active, '2');
    expect(third.onDay('2026-01-01').last.product, 'کرم');
    expect(third.steps.last.product, 'آبرسان');
    await third.removeGuide('1');
    expect(third.active, '2');
    await third.removeGuide('2');
    expect(third.active, isNull);
    expect(third.steps, hasLength(5));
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
        if (call.method == 'modelStatus') {
          return {'installed': true, 'enabled': true};
        }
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
      await tester.tap(find.text('گرفتن عکس'));
      await tester.pumpAndSettle();
      expect(find.text('انتخاب از گالری'), findsNothing);
      await tester.tap(find.text('لغو و پاک کردن این بررسی'));
      pending.complete();
      await tester.pumpAndSettle();
      expect(methods, ['camera', 'cancelScan', 'endScan']);
      await tester.ensureVisible(find.text('انتخاب از گالری'));
      await tester.tap(find.text('انتخاب از گالری'));
      await tester.pumpAndSettle();
      expect(find.text(powerNote), findsOneWidget);
      expect(methods, isNot(contains('historyPath')));
    },
  );
}
