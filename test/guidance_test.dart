import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:dermis/ai_settings.dart';
import 'package:dermis/catalog.dart';
import 'package:dermis/gap_api.dart';
import 'package:dermis/skin_profile.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  test('catalog HTML responses fail without inventing listings', () async {
    final client = MockClient((request) async {
      expect(request.headers['Accept'], 'application/json');
      return http.Response(
        '<html/>',
        200,
        headers: {'content-type': 'text/html'},
      );
    });
    await expectLater(searchCatalog(client, 'کرم', 1), throwsFormatException);
  });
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
  test(
    'custom models are reusable and removable independently of keys',
    () async {
      final p = AiPreferences();
      await p.apply(
        AssistantMode.gap,
        model: 'custom/a',
        key: 'fake-one',
        remember: true,
      );
      await p.apply(
        AssistantMode.gap,
        model: 'custom/b',
        key: 'fake-one',
        remember: true,
      );
      final r = AiPreferences();
      await r.restore();
      expect(r.customModels, {'custom/a', 'custom/b'});
      await r.apply(
        AssistantMode.gap,
        model: 'custom/b',
        models: {'custom/b'},
        key: 'fake-one',
        remember: true,
      );
      await p.restore();
      expect(p.customModels, {'custom/b'});
      expect(p.keyFor(AssistantMode.gap), 'fake-one');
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
  test(
    'original photo is only sent inside a gzip multimodal request',
    () async {
      final photo = Uint8List.fromList([255, 216, 255, ...List.filled(18, 20)]);
      var sent = 0;
      final client = MockClient((req) async {
        sent++;
        expect(req.headers['Content-Encoding'], 'gzip');
        final payload = jsonDecode(utf8.decode(gzip.decode(req.bodyBytes)));
        final content = payload['messages'][0]['content'];
        expect(content[0]['text'], 'test');
        expect(
          base64Decode(content[1]['image_url']['url'].split(',').last),
          photo,
        );
        return http.Response('', 415);
      });
      await expectLater(
        GuideApi(client).generate('fake-key', 'test', (_) {}, photo: photo),
        throwsA(isA<ProviderError>()),
      );
      expect(sent, 1);
      expect(
        () => encodePhotoRequest((<String, dynamic>{}, false, Uint8List(32))),
        throwsFormatException,
      );
    },
  );
  test(
    'catalog searches use generic keywords and only validated listings',
    () async {
      final query = productSearch('serum', 'سرم صورت هیالورونیک private-name');
      expect(query, 'سرم صورت هیالورونیک');
      final client = MockClient((req) async {
        expect(req.url.host, 'api.digikala.com');
        expect(req.url.queryParameters, {'q': query, 'page': '1'});
        expect(req.headers.containsKey('Authorization'), isFalse);
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'data': {
                'products': [
                  {'id': 42, 'title_fa': 'سرم', 'url': 'https://example.org'},
                  {'id': 42, 'title_fa': 'سرم'},
                  {'id': -1, 'title_fa': 'نامعتبر'},
                ],
                'pager': {'total_pages': 2},
              },
            }),
          ),
          200,
        );
      });
      final results = await searchCatalog(client, query, 1);
      expect(results.items.single, (id: 42, title: 'سرم'));
      expect(results.more, isTrue);
    },
  );
}
