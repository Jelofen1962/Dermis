import 'dart:convert';
import 'dart:io';
import 'package:dermis/skin_profile.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  testWidgets(
    'profile saves Persian age and selected concerns separately from private blood type',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 1700);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => Navigator.push(
                ctx,
                MaterialPageRoute<void>(
                  builder: (_) => const SkinProfilePage(),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, '۲۹');
      await tester.tap(find.text('خشکی'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('O+'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('ذخیره و ادامه'));
      await tester.tap(find.text('ذخیره و ادامه'));
      await tester.pumpAndSettle();
      final data = await SkinProfile.read();
      expect(data[SkinProfile.blood], 'O+');
      expect(SkinProfile.forGuide(data), {
        SkinProfile.age: '29',
        SkinProfile.concerns: 'خشکی',
      });
    },
  );
  test('health context is allowlisted and blood type stays private', () async {
    await SkinProfile.vault.write(
      key: SkinProfile.slot,
      value: jsonEncode({
        SkinProfile.blood: 'B+',
        SkinProfile.allergies: 'عطر',
        'name': 'private',
      }),
    );
    expect(SkinProfile.forGuide(await SkinProfile.read()), {
      SkinProfile.allergies: 'عطر',
    });
  });
}
