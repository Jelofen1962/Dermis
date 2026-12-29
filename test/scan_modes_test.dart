import 'package:dermis/advice_page.dart';
import 'package:dermis/mirror.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
