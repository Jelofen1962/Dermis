import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:dermis/comparison_page.dart';
import 'package:flutter/material.dart';
import 'dart:typed_data';
import 'package:dermis/advice.dart';
import 'package:dermis/aimony.dart';
import 'package:dermis/history.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'advice_test.dart' show sample;
import 'history_test.dart' show example;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('combined image places the first scan on the right', () async {
    final root = await Directory.systemTemp.createTemp('dermis-pair');
    addTearDown(() => root.delete(recursive: true));
    Future<HistoryEntry> photo(int day, Color color) async {
      final r = ui.PictureRecorder();
      Canvas(r).drawColor(color, BlendMode.src);
      final picture = r.endRecording();
      final image = await picture.toImage(8, 10);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = await File(
        '${root.path}/$day.png',
      ).writeAsBytes(png!.buffer.asUint8List());
      image.dispose();
      picture.dispose();
      return HistoryEntry(root, example(day, 50).analysis, '', file);
    }

    final bytes = await comparisonImage([
      await photo(1, Colors.white),
      await photo(2, Colors.black),
    ]);
    final codec = await ui.instantiateImageCodec(bytes!);
    final image = (await codec.getNextFrame()).image;
    expect(image.width, 1280);
    final pixels = await image.toByteData();
    expect(pixels!.getUint8((400 * 1280 + 320) * 4), 0);
    expect(pixels.getUint8((400 * 1280 + 960) * 4), 255);
    image.dispose();
    codec.dispose();
  });

  testWidgets('review a pair and dismiss without uploading', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: ComparisonPage([example(1, 51), example(2, 53)])),
    );
    await tester.tap(find.text('مقایسه با هوش مصنوعی'));
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'ارسال و بررسی'),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('انصراف'));
    await tester.pumpAndSettle();
    expect(find.text('مقایسه با هوش مصنوعی'), findsOneWidget);
  });
  Json response() => {
    'summary': 'تغییرات پوست',
    'changes': {
      for (final (i, key) in Comparison.labels.keys.indexed)
        key: {'trend': Trend.values[i].name, 'note': 'توضیح کوتاه'},
    },
  };
  test('comparison requires all four indicators and a known direction', () {
    expect(
      () => Comparison(response()..remove('changes')),
      throwsFormatException,
    );
    final bad = response();
    bad['changes']['tone']['trend'] = 'great';
    expect(() => Comparison(bad), throwsFormatException);
    expect(Comparison(response()).rows['spots']!.trend, Trend.uncertain);
  });
  test(
    'send only the selected pair, follow up with observations alone',
    () async {
      final early = example(1, 51);
      final late = HistoryEntry(
        Directory('saved/${DateTime(2026, 2).microsecondsSinceEpoch}'),
        null,
        'personal',
        File('private.jpg'),
        Guide(jsonDecode(sample)),
      );
      expect(() => comparisonPrompt([late, early]), throwsArgumentError);
      expect(() => comparisonPrompt([early]), throwsArgumentError);
      final prompt = comparisonPrompt([early, late]);
      expect(prompt, contains('measurements'));
      expect(prompt, contains('observations'));
      expect(prompt, isNot(contains('private.jpg')));
      expect(prompt, isNot(contains('personal')));
      final service = GuideService(
        MockClient((r) async {
          final body = latin1.decode(r.bodyBytes);
          expect(body, contains('pair.png'));
          expect(body, contains('image/png'));
          return http.Response.bytes(utf8.encode(jsonEncode(response())), 200);
        }),
      );
      final result = await service.compare(
        prompt,
        token: 'test-token',
        photo: Uint8List(3),
      );
      expect(result.planPrompt, contains('توضیح کوتاه'));
      expect(result.planPrompt, isNot(contains('measurements')));
    },
  );
}
