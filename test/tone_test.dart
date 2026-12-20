import 'package:dermis/appearance.dart';
import 'package:dermis/patterns.dart';
import 'package:dermis/regions.dart';
import 'package:flutter_test/flutter_test.dart';

import 'appearance_test.dart' show sample;
import 'details_test.dart' show detail;

void main() {
  test('controlled color sweep preserves flat skin and eye contrast', () {
    for (var step = 0; step < 10; step++) {
      final photo = sample();
      final input = detail();
      final base = 54 + step * 19;
      input.gray.fillRange(0, input.gray.length, base);
      final color = [base + 12, base, base - 8];
      for (var i = 0; i < photo.zones.length; i++) {
        if (photo.zones[i] != 0) photo.rgb.setAll(3 * i, color);
      }
      final flat = measure(photo, detail: input)[Zone.left]!;
      expect(flat.strong, isTrue);
      expect(flat.marks, isEmpty);
      expect(flat.details.pigment, 0);
      expect(flat.details.eye!.fraction, 0);
      for (var i = 0; i < input.parts.length; i++) {
        if (input.parts[i] == Area.leftEye.index + 1) {
          photo.rgb.setAll(i * 3, color.map((v) => v - 21));
        }
      }
      input.gray[150 * 2048 + 200] = base - 25;
      final pit = 180 * 2048 + 240;
      for (var y = -2; y <= 2; y++) {
        for (var x = -2; x <= 2; x++) {
          input.gray[pit + y * 2048 + x] = base - 20;
        }
      }
      input.gray[pit] = base - 25;
      input.gray[pit + 6] = base + 14;
      final changed = measure(photo, detail: input)[Zone.left]!;
      expect(changed.details.eye!.fraction, 1);
      final kinds = changed.marks.map((m) => m.kind);
      expect(kinds, contains(PatternKind.circle));
      expect(kinds, contains(PatternKind.pit));
      expect(kinds, contains(PatternKind.pore));
      expect(changed.details.pigment, 0);
    }
  });
}
