import 'package:dermis/advice_page.dart';
import 'package:dermis/mirror.dart';
import 'package:dermis/main.dart';
import 'package:dermis/elements.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('offscreen guide waits for visibility', (t) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            controller: scroll,
            cacheExtent: 900,
            children: [
              const SizedBox(height: 900),
              GuideDeck(
                index: 0,
                count: 3,
                onChange: (_) {},
                tint: Colors.white,
                child: const Text('Preview'),
              ),
            ],
          ),
        ),
      ),
    );
    await t.pump(const Duration(seconds: 6));
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await t.pumpAndSettle();
    final card = find.text('Preview');
    final start = t.getCenter(card);
    await t.pump(const Duration(seconds: 5));
    await t.pump(const Duration(milliseconds: 130));
    expect(t.getCenter(card).dx, greaterThan(start.dx));
    await t.pumpAndSettle();
    expect(t.getCenter(card), start);
  });

  testWidgets('Persian month switches at Nowruz', (t) async {
    await t.pumpWidget(
      MaterialApp(home: Scaffold(body: PersianMonth(DateTime(2025, 3, 20)))),
    );
    expect(find.text('اسفند ۱۴۰۳'), findsOneWidget);
    expect(find.text('۳۰'), findsOneWidget);
    await t.tap(find.byTooltip('ماه بعد'));
    await t.pumpAndSettle();
    expect(find.text('فروردین ۱۴۰۴'), findsOneWidget);
    expect(find.text('۳۱'), findsOneWidget);
  });
  testWidgets('three optional questions resume for the same scan', (t) async {
    final answers = <int, String>{};
    Widget page(int id) => MaterialApp(
      home: Scaffold(body: Questions(answers, key: ValueKey(id))),
    );
    await t.pumpWidget(page(1));
    await t.tap(find.text('خشک'));
    await t.pumpAndSettle();
    await t.pumpWidget(page(2));
    expect(find.text('۲ از ۳'), findsOneWidget);
    await t.tap(find.text('اغلب'));
    await t.pumpAndSettle();
    await t.tap(find.text('رطوبت'));
    await t.pumpAndSettle();
    expect(answers.length, 3);
    expect(find.text('پاسخ‌های این بررسی'), findsOneWidget);
  });

  testWidgets('Each upload requires a new explicit agreement', (t) async {
    bool? accepted;
    bool online = true;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                accepted = await confirmUpload(context, online);
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    for (final mode in [true, false]) {
      online = mode;
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(find.textContaining('هوش مصنوعی درمیس'), findsOneWidget);
      expect(find.textContaining('سرور'), findsNothing);
      expect(
        find.textContaining('اندازه‌گیری‌های پوست'),
        mode ? findsNothing : findsOneWidget,
      );
      expect(
        t.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      if (mode) {
        await t.tap(find.byType(CheckboxListTile));
        await t.pumpAndSettle();
        await t.tap(find.text('ارسال و بررسی'));
      } else {
        await t.tap(find.text('انصراف'));
      }
      await t.pumpAndSettle();
      expect(accepted, mode);
    }
  });

  testWidgets(
    'The five second hint returns to the same card and RTL swipe advances',
    (t) async {
      int index = 0;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (_, update) => GuideDeck(
                index: index,
                count: 3,
                onChange: (i) => update(() => index = i),
                tint: Colors.white,
                child: Center(child: Text('Card $index')),
              ),
            ),
          ),
        ),
      );
      final page = find.text('Card 0');
      await t.pumpAndSettle();
      final origin = t.getCenter(page);
      await t.pump(const Duration(seconds: 5));
      await t.pump(const Duration(milliseconds: 130));
      expect(t.getCenter(page).dx, greaterThan(origin.dx));
      await t.pumpAndSettle();
      expect(t.getCenter(page), origin);
      await t.drag(page, const Offset(260, 0));
      await t.pumpAndSettle();
      expect(index, 1);
      await t.tap(find.byTooltip('کارت قبلی'));
      await t.pumpAndSettle();
      expect(index, 0);
    },
  );
}
