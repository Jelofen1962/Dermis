import 'package:flutter/material.dart';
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
  });

  test('checks lighting before focus on a centered face', () {
    const face = [.3, .2, .4, .6];
    expect(guidance(face), contains('another photo'));
    expect(guidance(face, [44, 0]), contains('dark'));
    expect(guidance(face, [216, 0]), contains('bright'));
    expect(guidance(face, [120, 59]), contains('soft'));
    expect(guidance(face, [120, 60]), contains('Focus may limit'));
  });

  testWidgets('picker cancellation allows retry after errors', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    const channel = MethodChannel('dermis/photo');
    final messenger = tester.binding.defaultBinaryMessenger;
    var calls = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'modelStatus') {
        return {'installed': true, 'enabled': true};
      }
      if (call.method != 'choose') return null;
      if (++calls == 1) throw PlatformException(code: 'decode');
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(const MaterialApp(home: PhotoPage()));
    final button = find.text('انتخاب از گالری');
    await tester.tap(button.hitTestable());
    await tester.pumpAndSettle();
    expect(find.textContaining('عکس باز نشد'), findsOneWidget);
    await tester.tap(button.hitTestable());
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(button, findsOneWidget);
  });
}
