import 'package:dermis/advice.dart';
import 'package:dermis/care.dart';
import 'package:dermis/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the two scan modes exclude answers-only plans', () {
    expect(ScanMode.values, [ScanMode.online, ScanMode.smart]);
    expect(() => prompt(null, {}), throwsArgumentError);
    expect(
      prompt(null, {0: 'خشک'}, onlinePhoto: true),
      isNot(contains('"answers"')),
    );
  });

  testWidgets('download is opt-in and disabling keeps the files', (t) async {
    final messenger = t.binding.defaultBinaryMessenger;
    var downloads = 0;
    var enabled = false;
    messenger.setMockMethodCallHandler(bridge, (call) async {
      if (call.method == 'downloadModels') {
        downloads++;
        enabled = true;
        return 'ok';
      }
      if (call.method == 'enableModels') enabled = call.arguments as bool;
      return {
        'installed': downloads > 0,
        'enabled': enabled,
        'bytes': 479000000,
        'space': 512000000,
        'progress': -1,
      };
    });
    addTearDown(() => messenger.setMockMethodCallHandler(bridge, null));
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: ModelControl())));
    await t.pumpAndSettle();
    expect(downloads, 0);
    expect(find.textContaining('۴۷۹'), findsOneWidget);
    await t.tap(find.text('دانلود مدل‌ها'));
    await t.pumpAndSettle();
    expect(downloads, 1);
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: ScanSelector())));
    await t.pumpAndSettle();
    await t.tap(find.text('آنلاین'));
    await t.pumpAndSettle();
    expect(enabled, isFalse);
    expect(Care.shared.mode, ScanMode.online);
    await t.tap(find.text('هوشمند'));
    await t.pumpAndSettle();
    expect(enabled, isTrue);
    expect(Care.shared.mode, ScanMode.smart);
    expect(downloads, 1);
  });
}
