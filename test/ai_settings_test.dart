import 'dart:convert';
import 'package:dermis/ai_settings.dart';
import 'package:dermis/gap_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test(
    'session tokens do not persist and providers have isolated keys',
    () async {
      final prefs = AiPreferences();
      await prefs.apply(AssistantMode.gap, key: 'mock-one', remember: true);
      await prefs.apply(AssistantMode.gemini, key: 'mock-two');
      expect(prefs.keyFor(prefs.mode), 'mock-two');
      expect(prefs.keyFor(AssistantMode.gap), 'mock-one');
      final restarted = AiPreferences();
      await restarted.restore();
      expect(restarted.mode, AssistantMode.gemini);
      expect(restarted.ready, isFalse);
      expect(restarted.keyFor(AssistantMode.gap), 'mock-one');
      await restarted.apply(
        AssistantMode.gap,
        key: 'mock-replacement',
        remember: true,
      );
      await prefs.restore();
      expect(prefs.keyFor(prefs.mode), 'mock-replacement');
      await prefs.apply(AssistantMode.offline);
      expect(prefs.ready, isFalse);
      await prefs.apply(AssistantMode.gap);
      await restarted.restore();
      expect(restarted.mode, AssistantMode.offline);
      expect(restarted.keyFor(AssistantMode.gap), isNull);
    },
  );
  test(
    'removing the active token goes offline without deleting other keys',
    () async {
      final prefs = AiPreferences();
      await prefs.apply(AssistantMode.gemini, key: 'mock-two', remember: true);
      await prefs.apply(AssistantMode.gap, key: 'mock-one', remember: true);
      await prefs.apply(AssistantMode.gap);
      final restarted = AiPreferences();
      await restarted.restore();
      expect(restarted.mode, AssistantMode.offline);
      expect(restarted.ready, isFalse);
      expect(restarted.keyFor(AssistantMode.gap), isNull);
      expect(restarted.keyFor(AssistantMode.gemini), 'mock-two');
    },
  );
  test(
    'replacing a remembered key with a session key forgets both on restart',
    () async {
      final prefs = AiPreferences();
      await prefs.apply(AssistantMode.gap, key: 'mock-one', remember: true);
      await prefs.apply(AssistantMode.gap, key: 'mock-two');
      expect(prefs.keyFor(prefs.mode), 'mock-two');
      await prefs.restore();
      expect(prefs.ready, isFalse);
    },
  );
  test(
    'older saved keys migrate to DeepSeek and custom model survives restart',
    () async {
      FlutterSecureStorage.setMockInitialValues({
        'dermis.ai.v1': '{"provider":"gap","gap":"test-key"}',
      });
      final prefs = AiPreferences();
      await prefs.restore();
      expect(prefs.model, 'gapgpt/deepseek-v4.1-flash');
      expect(prefs.keyFor(AssistantMode.gap), 'test-key');
      await prefs.apply(
        AssistantMode.gap,
        key: 'test-key',
        remember: true,
        model: 'vendor/model-2.0',
      );
      await prefs.apply(AssistantMode.offline);
      final fresh = AiPreferences();
      await fresh.restore();
      expect(fresh.model, 'vendor/model-2.0');
      expect(fresh.keyFor(AssistantMode.gap), 'test-key');
      await expectLater(
        fresh.apply(AssistantMode.gap, model: 'invalid model'),
        throwsFormatException,
      );
      final client = MockClient((request) async {
        expect(jsonDecode(request.body)['model'], fresh.model);
        return http.Response('{"choices":[{"message":{"content":"OK"}}]}', 200);
      });
      await GuideApi(client, model: fresh.model).testConnection('test-key');
    },
  );
  test('GapGPT probe only sends a short check', () async {
    final client = MockClient((request) async {
      final body = jsonDecode(request.body);
      expect(body['stream'], false);
      expect(body['model'], gapModel);
      expect(body['messages'].single['content'], 'Reply only OK');
      expect(request.body, isNot(contains('synthetic')));
      return http.Response('{"choices":[{"message":{"content":"OK"}}]}', 200);
    });
    await GuideApi(client).testConnection('synthetic');
  });
  testWidgets('GapGPT can save an encrypted key and model without a request', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1500);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const AiSettings()),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gemma'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey(AssistantMode.gap)),
      'example-token',
    );
    await tester.tap(find.text('ذخیره‌ی کلید روی این گوشی'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ذخیره بدون آزمایش اتصال'));
    await tester.pumpAndSettle();
    expect(find.byType(AiSettings), findsNothing);
    final restored = AiPreferences();
    await restored.restore();
    expect(restored.model, gemmaModel);
    expect(restored.keyFor(AssistantMode.gap), 'example-token');
  });

  testWidgets('switching providers discards a pending edit', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 740);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: AiSettings()));
    final token = find.byKey(const ValueKey(AssistantMode.gap));
    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(token, 150, scrollable: list);
    await tester.enterText(token, 'mock-edit');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text(AssistantMode.gemini.title),
      -150,
      scrollable: list,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(AssistantMode.gemini.title));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    final offline = find.text(AssistantMode.offline.title);
    await tester.ensureVisible(offline);
    await tester.pumpAndSettle();
    await tester.tap(offline);
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
  });
}
