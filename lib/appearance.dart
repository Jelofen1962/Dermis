import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'grid.dart';
import 'patterns.dart';
import 'regions.dart';

part 'details.dart';

typedef Sample = ({double l, double a, double b});

final _linear = List<double>.generate(256, (value) {
  final v = value / 255;
  if (v <= .04045) return v / 12.92;
  return math.pow((v + .055) / 1.055, 2.4).toDouble();
});

// sRGB to CIELAB with the D65 reference white.
Sample lab(int red, int green, int blue) {
  final r = _linear[red];
  final g = _linear[green];
  final b = _linear[blue];
  double f(double t) => t > 216 / 24389
      ? math.pow(t, 1 / 3).toDouble()
      : (24389 / 27 * t + 16) / 116;
  final x = f((.4124564 * r + .3575761 * g + .1804375 * b) / .95047);
  final y = f(.2126729 * r + .7151522 * g + .072175 * b);
  final z = f((.0193339 * r + .119192 * g + .9503041 * b) / 1.08883);
  return (l: 116 * y - 16, a: 500 * (x - y), b: 200 * (y - z));
}

typedef Pixel = ({
  int index,
  double? redness,
  double? tone,
  double? texture,
  double? shine,
  double support,
});

class Reading {
  const Reading({
    required this.details,
    required this.color,
    required this.pixels,
    required this.marks,
    required this.spread,
    required this.variation,
    required this.texture,
    required this.roughness,
    required this.shine,
    required this.shadow,
    required this.dark,
    required this.coverage,
    required this.strong,
  });

  final Details details;
  final Sample color;
  final List<Pixel> pixels;
  final List<Mark> marks;
  final double spread;
  final double variation;
  final double texture;
  final double roughness;
  final double shine;
  final double shadow;
  final double dark;
  final double coverage;
  final bool strong;
}

typedef Photo = ({
  Uint8List rgb,
  Uint8List zones,
  List<int> areas,
  double focus,
  double light,
});

double _square(double v) => v * v;

double distance(Sample a, Sample b) =>
    math.sqrt(_square(a.l - b.l) + _square(a.a - b.a) + _square(a.b - b.b));

Map<Zone, Reading> measure(Photo photo, {DetailInput? detail}) {
  const count = gridCells;
  if (photo.rgb.length != count * 3 ||
      photo.zones.length != count ||
      photo.areas.length != Zone.values.length ||
      photo.focus < 60 ||
      photo.light < 45 ||
      photo.light > 215) {
    return {};
  }
  final samples = List<Sample?>.filled(count, null);
  final indices = List.generate(Zone.values.length, (_) => <int>[]);
  for (var i = 0; i < count; i++) {
    final zone = photo.zones[i] - 1;
    if (zone < 0 || zone >= indices.length) continue;
    final j = 3 * i;
    samples[i] = lab(photo.rgb[j], photo.rgb[j + 1], photo.rgb[j + 2]);
    indices[zone].add(i);
  }
  final levels = [
    for (final s in samples)
      if (s != null) s.l,
  ]..sort();
  if (levels.length < 256) return {};
  final median = levels[levels.length ~/ 2];
  final result = <Zone, Reading>{};
  for (final zone in Zone.values) {
    final pixels = indices[zone.index];
    final area = photo.areas[zone.index];
    if (area <= 0 || pixels.length < 100) continue;
    final candidates = <int, PatternKind>{};
    var shine = 0;
    var shadow = 0;
    var l = 0.0;
    var a = 0.0;
    var b = 0.0;
    final valid = <int>[];
    final field = <Pixel>[];
    for (final i in pixels) {
      final s = samples[i]!;
      if (s.l < 8 || s.l < median - 22) {
        shadow++;
      } else if (s.l > 96 ||
          (s.l > median + 15 && s.a.abs() + s.b.abs() < 18)) {
        shine++;
        candidates[i] = PatternKind.shine;
      } else {
        valid.add(i);
        l += s.l;
        a += s.a;
        b += s.b;
        continue;
      }
      field.add((
        index: i,
        redness: null,
        tone: null,
        texture: null,
        shine: candidates.containsKey(i) ? math.max(0.0, s.l - median) : null,
        support: 0.0,
      ));
      samples[i] = null;
    }
    final n = valid.length;
    final coverage = n / area;
    if (n < 100 || coverage < .55) continue;
    final color = (l: l / n, a: a / n, b: b / n);
    var spread = 0.0;
    var residual = 0.0;
    var dark = 0;
    var texture = 0;
    var roughness = 0.0;
    var centers = 0;
    for (final i in valid) {
      final s = samples[i]!;
      // Subtract local illumination, never mixing regions or excluded pixels.
      var sum = 0.0;
      var redness = 0.0;
      var neighbors = 0;
      final x = i % grid;
      final y = i ~/ grid;
      final bottom = math.min(grid - 1, y + 5);
      final right = math.min(grid - 1, x + 5);
      for (var row = math.max(0, y - 5); row <= bottom; row++) {
        for (var col = math.max(0, x - 5); col <= right; col++) {
          final j = row * grid + col;
          if (photo.zones[j] != zone.index + 1 || samples[j] == null) continue;
          sum += samples[j]!.l;
          redness += samples[j]!.a;
          neighbors++;
        }
      }
      final delta = s.l - sum / neighbors;
      spread +=
          _square(delta) + _square(s.a - color.a) + _square(s.b - color.b);
      residual += _square(delta);
      if (delta < -6) dark++;
      final chroma = s.a - redness / neighbors;
      final interior = x > 0 && x < grid - 1 && y > 0 && y < grid - 1;
      // Count non-uniform local binary patterns, with a noise floor of 2 L*.
      const ring = [
        -grid - 1,
        -grid,
        -grid + 1,
        1,
        grid + 1,
        grid,
        grid - 1,
        -1,
      ];
      var bits = 0;
      var gradient = 0.0;
      var complete = interior;
      for (final offset in ring) {
        if (!interior) break;
        final j = i + offset;
        if (photo.zones[j] != zone.index + 1 || samples[j] == null) {
          complete = false;
          break;
        }
        final diff = samples[j]!.l - s.l;
        bits = (bits << 1) | (diff > 2 ? 1 : 0);
        gradient += diff.abs();
      }
      // Support describes sampling conditions, not diagnostic certainty.
      final lightFactor = math.min(photo.light, 260 - photo.light) / 65;
      field.add((
        index: i,
        redness: neighbors >= 20 ? chroma : null,
        tone: neighbors >= 20 ? delta.abs() : null,
        texture: complete ? gradient / 8 : null,
        shine: math.max(0.0, s.l - median),
        support:
            neighbors /
            121 *
            coverage *
            math.min(1.0, photo.focus / 100) *
            math.min(1.0, lightFactor),
      ));
      if (!complete) continue;
      var changes = (bits ^ ((bits << 1) | (bits >> 7))) & 255;
      changes &= changes - 1;
      changes &= changes - 1;
      if (changes != 0) texture++;
      if (chroma > 6) {
        candidates[i] = PatternKind.red;
      } else if (delta < -6) {
        candidates[i] = PatternKind.dark;
      } else if (changes != 0 && gradient / 8 > 3) {
        candidates[i] = PatternKind.texture;
      }
      roughness += gradient / 8;
      centers++;
    }
    if (centers < 40) continue;
    final strong =
        coverage >= .8 &&
        photo.focus >= 100 &&
        photo.light >= 65 &&
        photo.light <= 195 &&
        centers >= 100;
    final marks = groupMarks(candidates);
    final details = strong && detail != null
        ? _details(detail, zone, valid, samples, marks)
        : const Details();
    result[zone] = Reading(
      details: details,
      color: color,
      pixels: field,
      marks: marks,
      spread: math.sqrt(spread / n),
      variation: math.sqrt(residual / n),
      texture: texture / centers,
      roughness: roughness / centers,
      shine: shine / pixels.length,
      shadow: shadow / pixels.length,
      dark: dark / n,
      coverage: coverage,
      strong: strong,
    );
  }
  return result;
}
