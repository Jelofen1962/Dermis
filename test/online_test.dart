import 'dart:convert';
import 'dart:typed_data';

import 'package:dermis/advice.dart';
import 'package:dermis/aimony.dart';
import 'package:dermis/care.dart';
import 'package:dermis/main.dart';
import 'package:dermis/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'advice_test.dart' show sample;

void main() {
  test('direct Aimony multipart request and structured response', () async {
    var count = 0;
    final client = MockClient((request) async {
      expect(request.url, Uri.parse('https://genai.aimony.ir/v1/ask'));
      expect(request.headers['authorization'], 'Bearer unit-test-token');
      expect(request.followRedirects, isFalse);
      final body = utf8.decode(request.bodyBytes);
      expect(body, contains('gemini-4-hydrogen-medium'));
      expect(body, contains('name="prompt"'));
      expect(body.contains('name="image"'), count++ == 0);
      return http.Response.bytes(
        utf8.encode(jsonEncode({'text': sample})),
        200,
      );
    });
    final service = GuideService(client);
    final text = prompt(null, {0: 'خشک'}, onlinePhoto: true);
    expect(text, contains('بررسی آنلاین تصویر'));
    expect(text, contains('"routine"'));
    expect(text, isNot(contains('"measurements"')));
    final guide = await service.generate(
      text,
      photo: Uint8List.fromList([1, 2, 3]),
      token: 'unit-test-token',
    );
    expect(guide.products.length, 2);
    expect(guide.steps.last.minute, 1260);
    await service.generate('نمونه', token: 'unit-test-token');
    expect(count, 2);
  });

  testWidgets(
    'Not now and both Online pickers work with battery saver enabled',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);
      final messenger = t.binding.defaultBinaryMessenger;
      final care = Care.shared;
      final calls = <String>[];
      messenger.setMockMethodCallHandler(bridge, (call) async {
        calls.add(call.method);
        if (call.method == 'powerSaver') return true;
        if (call.method == 'modelStatus') {
          return {
            'installed': false,
            'enabled': false,
            'bytes': 479000000,
            'space': 512000000,
            'progress': -1,
          };
        }
        return null;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(bridge, null);
        care.mode = ScanMode.smart;
        care.skipOffer = false;
        care.dark.value = false;
      });
      care.dark.value = true;
      expect(studioTheme().brightness, Brightness.dark);
      await t.pumpWidget(
        MaterialApp(theme: studioTheme(), home: const PhotoPage()),
      );
      await t.pumpAndSettle();
      final button = find.text('انتخاب از گالری');
      await t.ensureVisible(button);
      await t.tap(button);
      await t.pumpAndSettle();
      expect(
        t.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
        isTrue,
      );
      expect(calls, isNot(contains('downloadModels')));
      await t.tap(find.text('فعلاً نه'));
      await t.pumpAndSettle();
      expect(calls, contains('onlineGallery'));
      expect(care.skipOffer, isTrue);
      calls.clear();
      await t.tap(button);
      await t.pumpAndSettle();
      expect(calls, contains('onlineGallery'));
      expect(find.byType(ModelControl), findsNothing);
      await t.tap(find.text('گرفتن عکس').hitTestable());
      await t.pumpAndSettle();
      expect(calls, contains('onlineCamera'));
      expect(calls, isNot(contains('powerSaver')));
      expect(find.text(powerNote), findsNothing);
    },
  );
}
