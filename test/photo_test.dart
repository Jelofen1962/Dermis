import 'dart:ui' show Size;

import 'package:dermis/main.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('checks number, margins and scale', () {
    expect(guidance([]), startsWith('No face'));
    expect(guidance(List.filled(8, .2)), contains('one person'));
    expect(guidance([0, .2, .4, .5]), contains('center'));
    expect(guidance([.4, .4, .2, .2]), contains('closer'));
    expect(guidance([0, 0, 1, 1]), contains('back'));
    expect(guidance([.3, .2, .4, .6]), contains('well framed'));
  });

  testWidgets('picker cancellation allows retry after errors', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    const channel = MethodChannel('dermis/photo');
    final messenger = tester.binding.defaultBinaryMessenger;
    var calls = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (++calls == 1) throw PlatformException(code: 'decode');
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(const Dermis());
    final button = find.text('Choose photo');
    await tester.tap(button.hitTestable());
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not'), findsOneWidget);
    await tester.tap(button.hitTestable());
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(button, findsOneWidget);
  });
}
