import 'dart:math' as math;

import 'package:flutter/material.dart';

enum PatternKind {
  red('Red areas', Color(0xffff677a)),
  dark('Dark spots', Color(0xffffbf48)),
  line('Line-like marks', Color(0xff74e3ff)),
  texture('Textured areas', Color(0xffbf94ff)),
  shine('Highlights', Color(0xff80ffd7)),
  pore('Pore-like dots', Color(0xff32dbff)),
  pit('Pitted texture', Color(0xffff81cb)),
  pigment('Pigmentation-like patches', Color(0xffffad45)),
  circle('Dark circle patterns', Color(0xff929cff));

  const PatternKind(this.label, this.color);
  final String label;
  final Color color;
}

typedef Mark = ({PatternKind kind, Rect bounds, int pixels});

// Group only adjacent pixels of the same kind within one measured region.
List<Mark> groupMarks(Map<int, PatternKind> candidates) {
  final marks = <Mark>[];
  while (candidates.isNotEmpty) {
    final seed = candidates.keys.first;
    var kind = candidates.remove(seed)!;
    final cells = [seed];
    var left = 255;
    var top = 255;
    var right = 0;
    var bottom = 0;
    var sx = 0;
    var sy = 0;
    var xx = 0;
    var yy = 0;
    var xy = 0;
    for (var k = 0; k < cells.length; k++) {
      final x = cells[k] % 256;
      final y = cells[k] ~/ 256;
      left = math.min(left, x);
      right = math.max(right, x);
      top = math.min(top, y);
      bottom = math.max(bottom, y);
      sx += x;
      sy += y;
      xx += x * x;
      yy += y * y;
      xy += x * y;
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          if (x + dx < 0 || x + dx > 255) continue;
          final next = cells[k] + dy * 256 + dx;
          if (candidates[next] == kind) {
            candidates.remove(next);
            cells.add(next);
          }
        }
      }
    }
    final n = cells.length;
    if (n < (kind == PatternKind.texture ? 9 : 4)) continue;
    if ((kind == PatternKind.pigment || kind == PatternKind.circle) &&
        n < 12) {
      continue;
    }
    if (kind == PatternKind.dark && n >= 7) {
      // Principal-axis ratio distinguishes elongated runs at any rotation.
      final a = n * xx - sx * sx;
      final b = n * yy - sy * sy;
      final c = n * xy - sx * sy;
      final gap = math.sqrt((a - b) * (a - b) + 4 * c * c);
      if (gap > .85 * (a + b)) kind = PatternKind.line;
    }
    final bounds = Rect.fromLTRB(
      left / 256,
      top / 256,
      (right + 1) / 256,
      (bottom + 1) / 256,
    );
    marks.add((kind: kind, bounds: bounds, pixels: n));
  }
  return marks;
}
