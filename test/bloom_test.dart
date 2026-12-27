import 'dart:io';
import 'dart:ui' as ui;

import 'package:dermis/advice.dart';
import 'package:dermis/care.dart';
import 'package:dermis/elements.dart';
import 'package:dermis/main.dart';
import 'package:dermis/history.dart';
import 'package:dermis/regions.dart';
import 'package:dermis/patterns.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'display dates leave storage keys intact and missing metrics stay unavailable',
    () {
      final date = DateTime(2025, 12, 9);
      expect(dayKey(date), '2025-12-09');
      expect(persianDate(date), '۱۸ آذر');
      final analysis = Analysis(
        date,
        {
          whole: {'Texture regularity (%)': 82, 'Low red contrast (%)': 88},
          Zone.left.label: {'Possible shine (%)': 63},
        },
        {},
        {},
      );
      expect(skinMetrics(analysis, null).map((m) => m.value), [
        '—',
        '۸۲٪',
        '۶۳٪',
        '۱۲٪',
        '—',
      ]);
    },
  );
  testWidgets(
    'reduced motion switches instantly and the profile keeps secondary actions accessible',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 700);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: studioTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: true,
              textScaler: TextScaler.linear(1.25),
            ),
            child: child!,
          ),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: PhotoPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('فضای من'));
      await tester.pumpAndSettle();
      expect(find.text('تنظیمات هوش مصنوعی'), findsOneWidget);
      expect(find.text('تاریخچه'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(BloomNav),
          matching: find.bySemanticsLabel('تقویم'),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.byType(Routine), findsOneWidget);
      expect(find.byType(Today), findsNothing);
    },
  );
  testWidgets('Bloom views render in RTL with the approved sample', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 806);
    addTearDown(tester.view.reset);
    final previous = debugDisableShadows;
    debugDisableShadows = false;
    try {
      final today = DateTime(2025, 12, 9);
      final care = Care.shared;
      await tester.runAsync(() async {
        for (final name in ['SFArabic', 'Sepahbod']) {
          await (FontLoader(name)..addFont(
                rootBundle.load(
                  name == 'SFArabic'
                      ? 'fonts/SFArabic.ttf'
                      : 'fonts/Sepahbod.otf',
                ),
              ))
              .load();
        }
        // The host test engine has no Android system fallback for Latin.
        final latin = File(
          '${Platform.environment["FLUTTER_ROOT"]}/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
        );
        final face = await latin.exists()
            ? latin
            : File('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
        await (FontLoader('Roboto')..addFont(
              face.readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
            ))
            .load();
        care.avatar = await File('art/portrait.png').readAsBytes();
      });
      care.name = 'باران';
      care.steps = const [
        StepItem(0, 'شوینده', 'شست‌وشوی ملایم', kind: 'cleanser', minute: 480),
        StepItem(0, 'مرطوب‌کننده', 'کرم سبک روز', kind: 'cream', minute: 485),
        StepItem(0, 'ضدآفتاب', 'محافظت روزانه', kind: 'spf', minute: 490),
        StepItem(
          1,
          'پاک‌کننده',
          'پاک کردن آرایش',
          kind: 'cleanser',
          minute: 1260,
        ),
        StepItem(1, 'سرم', 'سرم شب', kind: 'serum', minute: 1265),
      ];
      for (int i = 0; i <= 3; i++) {
        care.done[dayKey(today.subtract(Duration(days: i)))] = {0, 1};
      }
      final portrait = MemoryImage(care.avatar!);
      final key = GlobalKey();
      void tap() {}
      final pages = <Widget>[
        Today(
          date: today,
          calendar: tap,
          profile: tap,
          photo: tap,
          reminders: tap,
          portrait: Image(
            image: portrait,
            fit: BoxFit.cover,
            alignment: const Alignment(0, -.12),
          ),
          last: DateTime(2025, 12, 7),
        ),
        Routine(initial: 0, today: today),
        ListView(
          children: [
            BloomPhoto(
              image: portrait,
              date: DateTime(2025, 12, 7),
              points: const {
                Zone.forehead: Offset(.6, .24),
                Zone.left: Offset(.33, .46),
                Zone.nose: Offset(.63, .53),
                Zone.right: Offset(.81, .46),
                Zone.chin: Offset(.16, .63),
              },
              controls: LayerPicker(
                zones: Zone.values,
                selected: Zone.left,
                pattern: null,
                counts: {for (final k in PatternKind.values) k: 2},
                selectZone: (_) {},
                selectPattern: (_) {},
              ),
              selected: Zone.left,
              metrics: const [
                (label: 'یکنواختی', value: '۷۸٪', note: ''),
                (
                  label: 'بافت',
                  value: '۸۲٪',
                  note: 'روی گونه چند نقطه با بافت متفاوت دیده می‌شود.',
                ),
                (label: 'درخشندگی', value: '۶۳٪', note: ''),
                (label: 'سرخی', value: '۱۲٪', note: ''),
                (label: 'لکه‌ها', value: '۴ نقطه', note: ''),
              ],
              metric: 1,
              original: false,
              back: tap,
              toggle: tap,
              selectZone: (_) {},
              selectMetric: (_) {},
            ),
          ],
        ),
      ];
      pages.add(const BloomSplash());
      for (final size in [const Size(390, 806), const Size(320, 700)]) {
        tester.view.physicalSize = size;
        for (final (i, page) in pages.indexed) {
          await tester.pumpWidget(
            MaterialApp(
              theme: studioTheme(),
              home: Directionality(
                textDirection: TextDirection.rtl,
                child: RepaintBoundary(
                  key: key,
                  child: CanvasPage(
                    Scaffold(
                      body: Stack(
                        children: [
                          Positioned.fill(bottom: i == 3 ? 0 : 84, child: page),
                          if (i != 3)
                            PositionedDirectional(
                              bottom: size.height < 780 ? 10 : 18,
                              start: 0,
                              end: 0,
                              child: Center(child: BloomNav(i, (_) {})),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.runAsync(() async {
            final ctx = key.currentContext!;
            await precacheImage(portrait, ctx);
            if (ctx.mounted)
              await precacheImage(portraitForScreen(ctx, portrait), ctx);
            if (ctx.mounted)
              await precacheImage(
                ResizeImage(const AssetImage('icon.png'), width: 300),
                ctx,
              );
          });
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            find.text(i == 3 ? 'درمیس' : BloomNav.labels[i]),
            findsWidgets,
          );
          if (Platform.environment['BLOOM_PREVIEW'] == 'true') {
            await tester.runAsync(() async {
              final boundary =
                  key.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary;
              final image = await boundary.toImage();
              final data = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              await File(
                'bloom-${size.width.toInt()}-$i.png',
              ).writeAsBytes(data!.buffer.asUint8List());
              image.dispose();
            });
          }
        }
      }
    } finally {
      debugDisableShadows = previous;
    }
  });
  testWidgets('rapid RTL navigation keeps only the latest page interactive', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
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
    Finder nav(String label) => find.descendant(
      of: find.byType(BloomNav),
      matching: find.bySemanticsLabel(label),
    );
    await tester.tap(nav('تقویم'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    final routine = tester.state(find.byType(Routine));
    await tester.tap(nav('بررسی عکس'));
    await tester.pumpAndSettle();
    expect(find.byType(Routine), findsNothing);
    expect(find.text('گرفتن عکس'), findsOneWidget);
    await tester.tap(nav('خانه'));
    await tester.pumpAndSettle();
    expect(find.byType(Today), findsOneWidget);
    await tester.tap(nav('تقویم'));
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(Routine)), same(routine));
  });
}
