import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'grid.dart';

enum PatternKind {
  fused('Combined candidates', Color(0xff47efcf)),
  spot('Model spot candidates', Color(0xfffc319b)),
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

class Mark {
  const Mark(
    this.kind,
    this.bounds, {
    this.pixels,
    this.confidence,
    this.view,
    this.cell,
    this.sources = const [],
  });
  final PatternKind kind;
  final Rect bounds;
  final int? pixels;
  final double? confidence;
  final int? view;
  final int? cell;
  final List<Mark> sources;

  bool get colorGroup => kind == PatternKind.red || kind == PatternKind.dark;
}

const spotThreshold = .20;
const overlapLimit = .4;
const nestedCoverage = .9;
const nestedOffset = .25;

// Detector boxes are normalized center x, y, width, height, model score and view.
// Suppress duplicates across all views before assigning to a facial region.
List<Mark> mergeSpots(List<double> raw, bool Function(int) usable) {
  final candidates = <Mark>[];
  if (raw.length % 6 != 0) throw const FormatException();
  for (var i = 0; i < raw.length; i += 6) {
    final x = raw[i];
    final y = raw[i + 1];
    final w = raw[i + 2];
    final h = raw[i + 3];
    final score = raw[i + 4];
    final view = raw[i + 5];
    if (!(x >= 0 &&
        x < 1 &&
        y >= 0 &&
        y < 1 &&
        w > 0 &&
        w <= 1 &&
        h > 0 &&
        h <= 1 &&
        score >= spotThreshold &&
        score <= 1 &&
        view >= 0 &&
        view <= 4 &&
        view == view.truncate()))
      continue;
    final cell = (y * grid).floor() * grid + (x * grid).floor();
    if (!usable(cell)) continue;
    final box = Rect.fromCenter(
      center: Offset(x, y),
      width: w,
      height: h,
    ).intersect(const Rect.fromLTWH(0, 0, 1, 1));
    candidates.add(
      Mark(
        PatternKind.spot,
        box,
        confidence: score,
        view: view.toInt(),
        cell: cell,
      ),
    );
  }
  candidates.sort((a, b) {
    final score = b.confidence!.compareTo(a.confidence!);
    if (score != 0) return score;
    final view = a.view!.compareTo(b.view!);
    if (view != 0) return view;
    return a.cell!.compareTo(b.cell!);
  });
  final kept = <Mark>[];
  double area(Rect box) => box.width * box.height;
  for (final m in candidates) {
    if (kept.any((k) {
      final overlap = m.bounds.intersect(k.bounds);
      if (overlap.isEmpty) return false;
      final shared = area(overlap);
      final a = m.bounds;
      final b = k.bounds;
      if (shared / (area(a) + area(b) - shared) >= overlapLimit) return true;
      // A tighter crop can localize the same mark with a smaller box.
      if (m.view == k.view) return false;
      final delta = a.center - b.center;
      return shared >= nestedCoverage * math.min(area(a), area(b)) &&
          delta.dx.abs() <= nestedOffset * math.min(a.width, b.width) &&
          delta.dy.abs() <= nestedOffset * math.min(a.height, b.height);
    }))
      continue;
    kept.add(m);
  }
  return kept;
}

// Require three decoded pixels or the area of a disk about 1% of eye
// spacing in diameter. Upscaling a tiny input cannot create extra evidence.
int minimumGroupArea(int width, int height, double eyeSpan) {
  if (width <= 0 || height <= 0 || !eyeSpan.isFinite || eyeSpan <= 0) return 4;
  final native = math.max(3.0, math.pi * math.pow(eyeSpan / 200, 2));
  return math.max(4, (native * gridCells / (width * height)).ceil());
}

const fusionOverlap = .5;

// A color component can support only one detector box. Multiple fragments
// inside the same box count once. Preserve the detector's original extent.
List<Mark> fuseCandidates(List<Mark> marks, int minimum, List<Mark> rejected) {
  final spots = {
    for (final m in marks)
      if (m.kind == PatternKind.spot) m: [m],
  };
  final combined = <Mark>[];
  double area(Rect box) => box.width * box.height;
  for (final group in marks.where((m) => m.colorGroup)) {
    Mark? best;
    var bestOverlap = 0.0;
    for (final spot in spots.keys) {
      final box = spot.bounds;
      final overlap = box.intersect(group.bounds);
      if (overlap.isEmpty || !box.contains(group.bounds.center)) continue;
      final shared = area(overlap);
      if (shared < fusionOverlap * area(group.bounds)) continue;
      final iou = shared / (area(box) + area(group.bounds) - shared);
      if (iou > bestOverlap) {
        bestOverlap = iou;
        best = spot;
      }
    }
    if (best != null) {
      spots[best]!.add(group);
    } else if (group.pixels! < minimum) {
      rejected.add(group);
    } else {
      combined.add(
        Mark(
          PatternKind.fused,
          group.bounds,
          cell: group.cell,
          sources: [group],
        ),
      );
    }
  }
  for (final entry in spots.entries) {
    combined.add(
      Mark(
        PatternKind.fused,
        entry.key.bounds,
        cell: entry.key.cell,
        sources: entry.value,
      ),
    );
  }
  return combined;
}

// Group only adjacent pixels of the same kind within one measured region.
List<Mark> groupMarks(Map<int, PatternKind> candidates) {
  final marks = <Mark>[];
  for (final seed in candidates.keys.toList()) {
    if (!candidates.containsKey(seed)) continue;
    var kind = candidates.remove(seed)!;
    final cells = [seed];
    var left = grid - 1;
    var top = grid - 1;
    var right = 0;
    var bottom = 0;
    var sx = 0;
    var sy = 0;
    var xx = 0;
    var yy = 0;
    var xy = 0;
    for (var k = 0; k < cells.length; k++) {
      final x = cells[k] % grid;
      final y = cells[k] ~/ grid;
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
          if (x + dx < 0 || x + dx > grid - 1) continue;
          final next = cells[k] + dy * grid + dx;
          if (candidates[next] == kind) {
            candidates.remove(next);
            cells.add(next);
          }
        }
      }
    }
    final n = cells.length;
    if (n < (kind == PatternKind.texture ? 6 : 4)) continue;
    if ((kind == PatternKind.pigment || kind == PatternKind.circle) && n < 12) {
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
      left / grid,
      top / grid,
      (right + 1) / grid,
      (bottom + 1) / grid,
    );
    marks.add(Mark(kind, bounds, pixels: n, cell: cells[n ~/ 2]));
  }
  return marks;
}
