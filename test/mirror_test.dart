import 'dart:convert';
import 'dart:io';
import 'package:dermis/advice.dart';
import 'package:dermis/main.dart';
import 'package:dermis/care.dart' show bridge;
import 'package:dermis/mirror.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'advice_test.dart' show sample;

void main() {
  final guide = Guide({
    ...jsonDecode(sample) as Map<String, dynamic>,
    'regions': [
      {
        'zone': 'cheek',
        'title': 'بافت گونه',
        'note': 'نمونه‌ی مشاهده',
        'x': .3,
        'y': .5,
      },
      {
        'zone': 'nose',
        'title': 'بافت بینی',
        'note': 'توضیح بینی',
        'x': .65,
        'y': .55,
      },
    ],
  });
  test('legacy and regional guides round-trip independently', () {
    expect(Guide(jsonDecode(sample)).regions, isEmpty);
    expect(
      Guide(jsonDecode(jsonEncode(guide.data))).regions.last.label,
      'بینی',
    );
    expect(RegionNote.coordinate(2), isNull);
    expect(RegionNote.coordinate('0.3'), isNull);
    expect(prompt(null, {}, onlinePhoto: true), contains('regions'));
  });
  testWidgets(
    'Mirror opens regional observations, product details and evening routine',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 700);
      addTearDown(t.view.reset);
      final bytes = await t.runAsync(
        () => File('art/portrait.png').readAsBytes(),
      );
      final photo = MemoryImage(bytes!);
      await t.pumpWidget(
        MaterialApp(
          theme: studioTheme(),
          home: Scaffold(
            body: Directionality(
              textDirection: TextDirection.rtl,
              child: ListView(
                children: [
                  MirrorResult(guide: guide, photo: photo, online: true),
                ],
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final context = t.element(find.byType(MirrorResult));
      await t.runAsync(
        () => precacheImage(
          ResizeImage.resizeIfNeeded(900, null, photo),
          context,
        ),
      );
      await t.pumpAndSettle();
      final messenger = t.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(bridge, (call) async {
        expect(call.method, 'modelStatus');
        return {
          'installed': false,
          'enabled': false,
          'bytes': 450000000,
          'space': 480000000,
          'progress': -1,
        };
      });
      addTearDown(() => messenger.setMockMethodCallHandler(bridge, null));
      await t.tap(find.byTooltip('باز کردن لایه‌های هوشمند'));
      await t.pumpAndSettle();
      expect(find.text('دانلود مدل‌ها'), findsOneWidget);
      await t.tap(find.text('بازگشت'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('mirror-cheek')));
      await t.pumpAndSettle();
      expect(find.text('نمونه‌ی مشاهده'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('mirror-nose')));
      await t.pumpAndSettle();
      expect(find.text('توضیح بینی'), findsOneWidget);
      final next = find.byTooltip('کارت بعدی');
      await t.ensureVisible(next);
      await t.pumpAndSettle();
      await t.tap(next);
      await t.pumpAndSettle();
      expect(find.text('۰۸:۰۰').hitTestable(), findsOneWidget);
      await t.ensureVisible(next);
      await t.pumpAndSettle();
      await t.tap(next);
      await t.pumpAndSettle();
      expect(find.text('۲۱:۰۰').hitTestable(), findsOneWidget);
      await t.tap(find.text('کرم').hitTestable());
      await t.pumpAndSettle();
      expect(find.text('کم'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'rounded scan frame stays visible without pause controls in both modes',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(320, 640);
      addTearDown(t.view.reset);
      final bytes = await t.runAsync(
        () => File('art/portrait.png').readAsBytes(),
      );
      final photo = MemoryImage(bytes!);
      for (final ai in [false, true]) {
        await t.pumpWidget(
          MaterialApp(
            theme: studioTheme(),
            home: MediaQuery(
              data: MediaQueryData(
                size: const Size(320, 640),
                disableAnimations: ai,
                textScaler: const TextScaler.linear(1.2),
              ),
              child: Scaffold(
                body: Directionality(
                  textDirection: TextDirection.rtl,
                  child: ScanWait(
                    ai: ai,
                    phase: 1,
                    stage: 'در حال بررسی تصویر',
                    photo: photo,
                    progress: ai ? null : .5,
                    cancel: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        await t.pump(const Duration(milliseconds: 420));
        final frame = find.byKey(const ValueKey('scanPortrait'));
        expect(
          t.widget<ClipRRect>(frame).borderRadius,
          BorderRadius.circular(32),
        );
        expect(t.getSize(frame).width, 288);
        expect(find.byType(IconButton), findsNothing);
        expect(
          find.text('لغو و پاک کردن این بررسی').hitTestable(),
          findsOneWidget,
        );
        expect(t.takeException(), isNull);
      }
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets('scan tips and cancellation work while waiting', (t) async {
    var stopped = false;
    await t.pumpWidget(
      MaterialApp(
        theme: studioTheme(),
        home: Scaffold(
          body: ScanWait(
            stage: 'بررسی',
            progress: .32,
            cancel: () => stopped = true,
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('۳۲٪'), findsOneWidget);
    await t.tap(find.textContaining('نور یکسان'));
    await t.pumpAndSettle();
    expect(find.textContaining('نم‌دار'), findsOneWidget);
    await t.tap(find.text('لغو و پاک کردن این بررسی'));
    expect(stopped, isTrue);
  });
}
