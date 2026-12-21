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
  Reading({
    required this.details,
    required this.detectorAvailable,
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
    required this.windowRatio,
    required this.coreRatio,
    required this.minimumArea,
    required this.strong,
  });

  Details details;
  final bool detectorAvailable;
  bool available(PatternKind kind) =>
      kind == PatternKind.spot ? detectorAvailable : details.available(kind);
  double get density =>
      10000 *
      marks
          .where((m) => m.kind == PatternKind.red || m.kind == PatternKind.dark)
          .length /
      pixels.where((p) => p.support > 0).length;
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
  final double? windowRatio;
  final double? coreRatio;
  final int minimumArea;
  final rejected = <Mark>[];
  Iterable<Mark> get combined =>
      marks.where((m) => m.kind == PatternKind.fused);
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

const redThreshold = 3.5;
const darkThreshold = -4.5;
const shadowLimit = 22;
const backgroundRadii = [3, 7, 13];
const minimumCore = .7;
const lightGapLimit = 10.0;
const shadowGapLimit = .2;

bool unevenLight(Map<Zone, Reading> readings) {
  final left = readings[Zone.left];
  final right = readings[Zone.right];
  if (left == null || right == null) return false;
  return (left.color.l - right.color.l).abs() >= lightGapLimit ||
      (left.shadow - right.shadow).abs() >= shadowGapLimit;
}

List<String> eyeLimitations(SkinMap map, Map<Zone, Reading> readings) {
  final reasons = <String>[
    if (!map.frontal) 'pose',
    if (!map.eyeSupport) 'eye visibility',
    if (unevenLight(readings)) 'uneven lighting',
    for (final side in [Zone.left, Zone.right])
      if (readings[side]?.strong != true) 'limited ${side.label} sample',
  ];
  if (reasons.isEmpty && readings[Zone.left]?.details.eye == null) {
    reasons.add('insufficient or unbalanced under-eye samples');
  }
  return reasons;
}

Map<Zone, Reading> measure(
  Photo photo, {
  DetailInput? detail,
  List<double>? detections,
  bool bilateral = false,
  bool frontFacing = true,
  List<int>? expected,
  List<int>? windowSkin,
  List<double>? coreCoverage,
  bool eyeSupport = true,
}) {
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
  bool eyeBand(int i) {
    if (detail == null || detail.parts.length != count) return false;
    final id = detail.parts[i];
    return id == Area.leftEye.index + 1 || id == Area.rightEye.index + 1;
  }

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
  final pigmentMask = Uint8List(count);
  final measurable = Uint8List(count);
  final source =
      detail != null &&
          detail.width > 0 &&
          detail.height > 0 &&
          detail.eyeSpan.isFinite &&
          detail.eyeSpan > 0
      ? detail
      : null;
  final minimum = source == null
      ? 4
      : minimumGroupArea(source.width, source.height, source.eyeSpan);
  final bands = [0, 0];
  if (bilateral && detail != null && detail.parts.length == count) {
    for (var i = 0; i < count; i++) {
      final id = detail.parts[i];
      if (id == Area.leftEye.index + 1) bands[0]++;
      if (id == Area.rightEye.index + 1) bands[1]++;
    }
  }
  final balanced =
      !bilateral ||
      (frontFacing &&
          eyeSupport &&
          bands.first >= 100 &&
          bands.last >= 100 &&
          math.min(bands.first, bands.last) >=
              .5 * math.max(bands.first, bands.last));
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
      if (s.l < 8) {
        shadow++;
      } else if (s.l > 96 ||
          (s.l > median + 15 && s.a.abs() + s.b.abs() < 18)) {
        shine++;
        candidates[i] = PatternKind.shine;
      } else {
        if (s.l < median - shadowLimit) shadow++;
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
    final geometry = expected == null
        ? 1.0
        : (windowSkin?[zone.index] ?? pixels.length) /
              math.max(1, expected[zone.index]);
    final core = coreCoverage?[zone.index];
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
      // Compare three surrounding rings without averaging the target into
      // its own baseline. Downweight abrupt light steps at shadow boundaries.
      var sum = 0.0;
      var redness = 0.0;
      var yellow = 0.0;
      var weight = 0.0;
      var neighbors = 0;
      final underEye = eyeBand(i);
      final x = i % grid;
      final y = i ~/ grid;
      for (final radius in backgroundRadii) {
        for (var dy = -1; dy <= 1; dy++) {
          final row = y + dy * radius;
          if (row < 0 || row >= grid) continue;
          for (var dx = -1; dx <= 1; dx++) {
            final col = x + dx * radius;
            if (col < 0 || col >= grid || (dx == 0 && dy == 0)) continue;
            final j = row * grid + col;
            final other = samples[j];
            if (photo.zones[j] != zone.index + 1 || other == null) continue;
            // A darker under-eye band must not bias the cheek baseline.
            if (!underEye && eyeBand(j)) continue;
            final w = 1 / (1 + _square((s.l - other.l) / 14));
            sum += w * other.l;
            redness += w * other.a;
            yellow += w * other.b;
            weight += w;
            neighbors++;
          }
        }
      }
      final delta = neighbors == 0 ? 0.0 : s.l - sum / weight;
      final chroma = neighbors == 0 ? 0.0 : s.a - redness / weight;
      spread +=
          _square(delta) + _square(s.a - color.a) + _square(s.b - color.b);
      residual += _square(delta);
      if (delta < darkThreshold) dark++;
      if (neighbors >= 8 && !underEye && chroma <= 6) {
        final warm = delta <= -5 && s.b - yellow / weight >= 2;
        if (warm ||
            (source != null &&
                _broadPatch(i, s, source, samples, photo.zones, eyeBand))) {
          pigmentMask[i] = 1;
        }
      }
      final shaded = s.l < median - shadowLimit;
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
      var wide = 0.0;
      var wideCount = 0;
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
        if (x >= 3 && y >= 3 && x + 3 < grid && y + 3 < grid) {
          final k = i + 3 * offset;
          if (photo.zones[k] == zone.index + 1 && samples[k] != null) {
            wide += (samples[k]!.l - s.l).abs();
            wideCount++;
          }
        }
      }
      final contrast = wideCount == 8 ? (gradient + wide) / 16 : gradient / 8;
      if (neighbors >= 8) measurable[i] = 1;
      // Support describes sampling conditions, not diagnostic certainty.
      final lightFactor = math.min(photo.light, 260 - photo.light) / 65;
      field.add((
        index: i,
        redness: neighbors >= 8 ? chroma : null,
        tone: neighbors >= 8 ? delta.abs() : null,
        texture: complete ? contrast : null,
        shine: math.max(0.0, s.l - median),
        support:
            neighbors /
            24 *
            (shaded ? .5 : 1.0) *
            coverage *
            math.min(1.0, photo.focus / 100) *
            math.min(1.0, lightFactor),
      ));
      if (!complete || neighbors < 8) continue;
      var changes = (bits ^ ((bits << 1) | (bits >> 7))) & 255;
      changes &= changes - 1;
      changes &= changes - 1;
      if (changes != 0) texture++;
      if (chroma > redThreshold) {
        candidates[i] = PatternKind.red;
      } else if (delta < darkThreshold) {
        candidates[i] = PatternKind.dark;
      } else if (changes != 0 && contrast > 2.5) {
        candidates[i] = PatternKind.texture;
      }
      roughness += contrast;
      centers++;
    }
    if (centers < 40) continue;
    final strong =
        geometry >= .35 &&
        (core == null || core >= minimumCore) &&
        coverage >= .8 &&
        shadow / pixels.length < .35 &&
        photo.focus >= 100 &&
        photo.light >= 65 &&
        photo.light <= 195 &&
        centers >= 100;
    final marks = groupMarks(candidates);
    final details = strong && detail != null
        ? _details(detail, zone, valid, samples, marks, pigmentMask, balanced)
        : const Details();
    result[zone] = Reading(
      details: details,
      detectorAvailable: detections != null,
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
      windowRatio: expected == null ? null : geometry,
      coreRatio: core,
      minimumArea: minimum,
      strong: strong,
    );
  }
  if (bilateral &&
      (unevenLight(result) ||
          result[Zone.left]?.details.eye == null ||
          result[Zone.right]?.details.eye == null)) {
    for (final side in [Zone.left, Zone.right]) {
      final reading = result[side];
      if (reading == null || reading.details.eye == null) continue;
      reading.details = Details(
        fine: reading.details.fine,
        pigment: reading.details.pigment,
      );
      reading.marks.removeWhere((m) => m.kind == PatternKind.circle);
    }
  }
  if (detections != null) {
    for (final mark in mergeSpots(
      detections,
      (i) =>
          measurable[i] == 1 &&
          result.containsKey(Zone.values[photo.zones[i] - 1]),
    )) {
      result[Zone.values[photo.zones[mark.cell!] - 1]]!.marks.add(mark);
    }
  }
  final rejected = <Mark>[];
  final fused = fuseCandidates(
    [for (final r in result.values) ...r.marks],
    minimum,
    rejected,
  );
  Reading owner(Mark m) => result[Zone.values[photo.zones[m.cell!] - 1]]!;
  for (final m in rejected) {
    owner(m).rejected.add(m);
  }
  for (final r in result.values) {
    final excluded = r.rejected.toSet();
    r.marks.removeWhere(excluded.contains);
  }
  for (final m in fused) {
    owner(m).marks.add(m);
  }
  return result;
}
