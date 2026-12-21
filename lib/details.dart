part of 'appearance.dart';

typedef DetailInput = ({
  Uint8List parts,
  Uint8List gray,
  int width,
  int height,
  double eyeSpan,
});

Map<Zone, Reading> analyzePhoto(({Photo photo, DetailInput detail}) input) =>
    measure(input.photo, detail: input.detail);

typedef Scan = ({
  Photo photo,
  DetailInput detail,
  Float32List? boxes,
  List<int> expected,
  List<int> windowSkin,
  List<double> coreCoverage,
  bool eyeSupport,
  bool frontFacing,
});

Map<Zone, Reading> measureScan(Scan scan) => measure(
  scan.photo,
  detail: scan.detail,
  detections: scan.boxes,
  expected: scan.expected,
  windowSkin: scan.windowSkin,
  coreCoverage: scan.coreCoverage,
  eyeSupport: scan.eyeSupport,
  bilateral: true,
  frontFacing: scan.frontFacing,
);

class Details {
  const Details({this.fine = false, this.pigment, this.eye});

  final bool fine;
  final double? pigment;
  final ({double darkness, double fraction, double texture})? eye;

  bool available(PatternKind kind) => switch (kind) {
    PatternKind.pit || PatternKind.pore => fine,
    PatternKind.circle => eye != null,
    PatternKind.pigment => pigment != null,
    _ => true,
  };
}

// A broad patch can fill every local ring. Require warmer, darker skin
// relative to both ends of at least two axes to resist one-sided shadows.
bool _broadPatch(
  int i,
  List<Sample?> samples,
  Set<int> skin,
  List<(int, int)> axes,
) {
  final s = samples[i]!;
  bool warmer(int j) {
    if (!skin.contains(j)) return false;
    final ref = samples[j]!;
    return ref.l - s.l >= 3 && s.b - ref.b >= 2 && (s.a - ref.a).abs() <= 6;
  }

  var votes = 0;
  final x = i % grid;
  final y = i ~/ grid;
  for (final (u, v) in axes) {
    if (x < u || x + u >= grid || y < v.abs() || y + v.abs() >= grid) {
      continue;
    }
    final offset = v * grid + u;
    if (warmer(i + offset) && warmer(i - offset) && ++votes == 2) return true;
  }
  return false;
}

Details _details(
  DetailInput input,
  Zone zone,
  List<int> valid,
  List<Sample?> samples,
  List<Mark> marks,
  Uint8List pigmentMask,
  bool balanced,
) {
  if (input.parts.length != gridCells) return const Details();
  final skin = <int>[];
  final band = <int>[];
  for (final i in valid) {
    final id = input.parts[i];
    if (id < 1 || id > Area.values.length) continue;
    final area = Area.values[id - 1];
    if (area.zone != zone) continue;
    if (area == Area.leftEye || area == Area.rightEye) {
      band.add(i);
    } else {
      skin.add(i);
    }
  }
  if (skin.length < 100) return const Details();
  double median(double Function(Sample) channel) {
    final values = [for (final i in skin) channel(samples[i]!)]..sort();
    return values[values.length ~/ 2];
  }

  final light = median((s) => s.l);
  final radius = .14 * input.eyeSpan;
  final axes = <(int, int)>[];
  if (radius.isFinite && radius > 0 && input.width > 0 && input.height > 0) {
    final dx = (radius * grid / input.width).round();
    final dy = (radius * grid / input.height).round();
    if (dx > 0 && dy > 0) axes.addAll([(dx, 0), (0, dy), (dx, dy), (dx, -dy)]);
  }
  final reference = skin.toSet();
  final patches = <int, PatternKind>{};
  for (final i in skin) {
    if (pigmentMask[i] == 1 ||
        (pigmentMask[i] == 2 && _broadPatch(i, samples, reference, axes))) {
      patches[i] = PatternKind.pigment;
    }
  }
  final groups = groupMarks(patches);
  marks.addAll(groups);
  final pigment = groups.fold<int>(0, (n, m) => n + m.pixels!) / skin.length;

  ({double darkness, double fraction, double texture})? eye;
  if (balanced && band.length >= 20) {
    final dark = <int, PatternKind>{};
    var sum = 0.0;
    var difference = 0.0;
    var pairs = 0;
    final indices = band.toSet();
    for (final i in band) {
      final l = samples[i]!.l;
      sum += l;
      if (light - l >= 6) dark[i] = PatternKind.circle;
      for (final j in [if (i % grid < grid - 1) i + 1, i + grid]) {
        if (!indices.contains(j)) continue;
        difference += (l - samples[j]!.l).abs();
        pairs++;
      }
    }
    if (pairs >= 16) {
      eye = (
        darkness: light - sum / band.length,
        fraction: dark.length / band.length,
        texture: difference / pairs,
      );
      marks.addAll(groupMarks(dark));
    }
  }
  return Details(
    eye: eye,
    pigment: pigment,
    fine: _finePatterns(input, skin, marks),
  );
}

// Search at two scales relative to eye spacing. Only use neighborhoods
// entirely inside usable skin. A bright rim distinguishes pits from flat dots.
bool _finePatterns(DetailInput input, List<int> skin, List<Mark> marks) {
  final w = input.width;
  final h = input.height;
  final gray = input.gray;
  if (w < grid ||
      h < grid ||
      w > 8192 ||
      h > 8192 ||
      w * h > 24000000 ||
      gray.length != w * h ||
      !input.eyeSpan.isFinite ||
      input.eyeSpan < 200 ||
      input.eyeSpan > w) {
    return false;
  }
  final mask = Uint8List(gridCells);
  for (final i in skin) {
    mask[i] = 1;
  }
  final small = math.max(2, (input.eyeSpan / 110).round());
  final large = small * 3;
  final dx = (large * grid / w).ceil();
  final dy = (large * grid / h).ceil();
  final found = <Mark>[];
  var tested = 0;
  // First pixel whose center is in or beyond this half-open grid cell.
  int start(int edge, int size) => (edge * size + (grid - 1) ~/ 2) ~/ grid;

  for (final cell in skin) {
    final col = cell % grid;
    final row = cell ~/ grid;
    if (col < dx || row < dy || col + dx >= grid || row + dy >= grid) {
      continue;
    }
    var inside = true;
    for (var y = row - dy; y <= row + dy && inside; y++) {
      for (var x = col - dx; x <= col + dx; x++) {
        if (mask[y * grid + x] == 0) {
          inside = false;
          break;
        }
      }
    }
    if (!inside) continue;
    final endX = start(col + 1, w);
    final endY = start(row + 1, h);
    for (var y = start(row, h); y < endY; y++) {
      for (var x = start(col, w); x < endX; x++) {
        final i = y * w + x;
        final center = gray[i];
        tested++;
        if (center < 16 || center > 230) continue;
        // Break ties in scan order to count a flat minimum once.
        if (gray[i - 1] <= center ||
            gray[i - w] <= center ||
            gray[i + 1] < center ||
            gray[i + w] < center) {
          continue;
        }
        final inner = _ring(gray, i, w, small, center);
        if (inner == null) continue;
        final dot = inner.bright >= 7 && inner.mean >= 14;
        if (!dot && inner.bright > 3) continue;
        final outer = _ring(gray, i, w, large, center);
        if (outer == null || outer.bright < 6) continue;
        if (!dot && (outer.mean < 18 || outer.range < 12)) continue;
        final r = dot ? small : large;
        found.add(
          Mark(
            dot ? PatternKind.pore : PatternKind.pit,
            Rect.fromLTRB(
              (x - r) / w,
              (y - r) / h,
              (x + r + 1) / w,
              (y + r + 1) / h,
            ),
            cell: cell,
          ),
        );
      }
    }
  }
  if (tested < 400) return false;
  marks.addAll(found);
  return true;
}

({int bright, double mean, int range})? _ring(
  Uint8List gray,
  int i,
  int width,
  int radius,
  int center,
) {
  final d = radius * width;
  var bright = 0;
  var total = 0;
  var low = 255;
  var high = 0;
  for (final offset in [
    -d - radius,
    -d,
    -d + radius,
    -radius,
    radius,
    d - radius,
    d,
    d + radius,
  ]) {
    final v = gray[i + offset];
    if (v < center || v > 245) return null;
    if (v >= center + 10) bright++;
    low = math.min(low, v);
    high = math.max(high, v);
    total += v - center;
  }
  return (bright: bright, mean: total / 8, range: high - low);
}
