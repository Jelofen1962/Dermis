import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'grid.dart';
import 'patterns.dart';

enum Zone {
  forehead('Forehead', Color(0xffffb000)),
  left('Left cheek', Color(0xff00e5df)),
  right('Right cheek', Color(0xffff488f)),
  nose('Nose', Color(0xff58e35e)),
  chin('Chin', Color(0xff8571ff));

  const Zone(this.label, this.color);
  final String label;
  final Color color;
}

enum Area {
  upper('Upper forehead', Zone.forehead),
  central('Central forehead', Zone.forehead),
  leftTemple('Left temple', Zone.forehead),
  rightTemple('Right temple', Zone.forehead),
  leftEye('Below left eye', Zone.left),
  rightEye('Below right eye', Zone.right),
  leftCheek('Left cheek', Zone.left),
  rightCheek('Right cheek', Zone.right),
  bridge('Nose bridge', Zone.nose),
  tip('Nose tip', Zone.nose),
  noseSide('Sides of nose', Zone.nose),
  mouth('Around mouth', Zone.chin),
  chin('Chin', Zone.chin),
  jaw('Jawline', Zone.chin);

  const Area(this.label, this.zone);
  final String label;
  final Zone zone;
}

// Coordinates are measured in eye distances, relative to the eye midpoint.
class FaceFrame {
  FaceFrame(this.origin, this.axis, this.nose, this.mouth);

  final Offset origin;
  final Offset axis;
  final Offset nose;
  final Offset mouth;

  static FaceFrame? fromPoints(List<double> points) {
    if (points.length != 10 || points.any((v) => !v.isFinite)) return null;
    Offset point(int i) => Offset(points[i], points[i + 1]);
    final a = point(0);
    final b = point(2);
    final axis = a.dx < b.dx ? b - a : a - b;
    if (axis.distance < 24 || axis.dx < axis.distance * .8) return null;
    final origin = (a + b) / 2;
    Offset local(Offset p) {
      final d = p - origin;
      return Offset(
            d.dx * axis.dx + d.dy * axis.dy,
            d.dy * axis.dx - d.dx * axis.dy,
          ) /
          axis.distanceSquared;
    }

    final nose = local(point(4));
    final mouth = local((point(6) + point(8)) / 2);
    if (nose.dx.abs() > .27 ||
        nose.dy < .18 ||
        nose.dy > .95 ||
        mouth.dy < nose.dy + .13 ||
        mouth.dy > 1.55 ||
        mouth.dx.abs() > .3) {
      return null;
    }
    return FaceFrame(origin, axis, nose, mouth);
  }

  Zone? zone(double px, double py) => area(px, py)?.zone;

  Offset local(double px, double py) {
    final dx = px - origin.dx;
    final dy = py - origin.dy;
    final x = (dx * axis.dx + dy * axis.dy) / axis.distanceSquared;
    final y = (dy * axis.dx - dx * axis.dy) / axis.distanceSquared;
    return Offset(x, y);
  }

  Area? area(double px, double py) {
    final point = local(px, py);
    final x = point.dx;
    final y = point.dy;
    final width = x.abs();
    if (width > 1.28 || y < -1.55 || y > mouth.dy + .89) return null;
    // The parser supplies the contour and feature exclusions. Guard only
    // landmark cores where a false skin label would dominate local contrast.
    if (y < -.35) {
      if (width > .78) return x < 0 ? Area.leftTemple : Area.rightTemple;
      return y < -.78 ? Area.upper : Area.central;
    }
    final relative = (x - nose.dx).abs();
    if (y < .12) {
      if (width > .8) return x < 0 ? Area.leftTemple : Area.rightTemple;
      if (width < .22) return Area.bridge;
      if ((width - .5).abs() < .21 && (y.abs() < .08 || (y + .27).abs() < .04))
        return null;
      return x < 0 ? Area.leftCheek : Area.rightCheek;
    }
    if (y < nose.dy + .15 && relative < .2) {
      return y < nose.dy - .12 ? Area.bridge : Area.tip;
    }
    if (y > nose.dy - .23 && y < nose.dy + .16 && relative < .34) {
      return Area.noseSide;
    }
    if (y < .38 && width > .25 && width < .82) {
      return x < 0 ? Area.leftEye : Area.rightEye;
    }
    final lip = y - mouth.dy;
    final side = (x - mouth.dx).abs();
    if (lip.abs() < .07 && side < .31) return null;
    if (lip > -.34 && lip < .26 && side < .59) return Area.mouth;
    if (lip >= .26 && side < .47) return Area.chin;
    if (lip > -.06) return Area.jaw;
    return x < 0 ? Area.leftCheek : Area.rightCheek;
  }
}

class SkinMap {
  SkinMap(
    this.size,
    Map<Zone, Path>? paths,
    this.zones,
    this.areas,
    this.parts,
    this.eyeSpan,
    this.expected,
    this.frame, {
    Map<Zone, List<Rect>> runs = const {},
    this.labels,
    this.windowSkin,
    this.coreCoverage,
    this.eyeSupport = false,
  }) : _paths = paths,
       _runs = runs;

  final Uint8List? labels;
  final List<int>? windowSkin;
  final List<double>? coreCoverage;
  final bool eyeSupport;
  bool get frontal => frame.nose.dx.abs() <= .15 && frame.mouth.dx.abs() <= .16;

  final double eyeSpan;
  final List<int> expected;
  final FaceFrame frame;

  final Uint8List zones;
  final Uint8List parts;

  Area? partAt(int index) {
    final id = parts[index];
    return id == 0 ? null : Area.values[id - 1];
  }

  final List<int> areas;

  final Size size;
  final Map<Zone, List<Rect>> _runs;
  Map<Zone, Path>? _paths;
  // Path is engine-owned. Only materialize it on the receiving UI isolate.
  Map<Zone, Path> get paths => _paths ??= _runs.map((zone, runs) {
    final path = Path();
    for (final rect in runs) path.addRect(rect);
    return MapEntry(zone, path);
  });

  static SkinMap? extract(Size size, List<double> points, Uint8List mask) {
    final frame = FaceFrame.fromPoints(points);
    if (frame == null || mask.length != gridCells) return null;
    final parts = Uint8List(mask.length);
    final zones = Uint8List(mask.length);
    final areas = List.filled(Zone.values.length, 0);
    final expected = List.filled(Zone.values.length, 0);
    final runs = <Zone, List<Rect>>{};
    final windowSkin = List.filled(Zone.values.length, 0);
    final core = List.filled(Zone.values.length, 0);
    final covered = List.filled(Zone.values.length, 0);
    final eyes = [0, 0];
    final dx = size.width / grid;
    final dy = size.height / grid;
    for (var y = 0; y < grid; y++) {
      Zone? previous;
      var start = 0;
      for (var x = 0; x <= grid; x++) {
        Zone? next;
        if (x < grid) {
          final i = y * grid + x;
          final px = (x + .5) * dx;
          final py = (y + .5) * dy;
          var part = frame.area(px, py);
          final p = frame.local(px, py);
          final u = p.dx.abs();
          final v = p.dy;
          final label = mask[i];
          final skin = label == 1 || label == 2;
          // Count parser eye labels close to each landmark. Very narrow
          // or missing eyes cannot support a bilateral comparison.
          if ((label == 4 || label == 5) &&
              (u - .5).abs() < .24 &&
              v.abs() < .12) {
            eyes[p.dx < 0 ? 0 : 1]++;
          }
          // Independent landmark windows, before semantic nose reassignment.
          if (part != null) {
            final z = part.zone;
            expected[z.index]++;
            if (skin) windowSkin[z.index]++;
            final central = switch (z) {
              Zone.forehead => u < .58 && v > -.92 && v < -.45,
              Zone.left ||
              Zone.right => u > .4 && u < .78 && v > .39 && v < .68,
              Zone.nose => (p.dx - frame.nose.dx).abs() < .12 && v > .12,
              Zone.chin =>
                (p.dx - frame.mouth.dx).abs() < .32 &&
                    v > frame.mouth.dy + .27 &&
                    v < frame.mouth.dy + .48,
            };
            if (central) {
              core[z.index]++;
              if (skin && (z == Zone.nose || label != 2)) covered[z.index]++;
            }
          }
          if (mask[i] == 2 && part != null && part.zone != Zone.nose) {
            part = Area.noseSide;
          }
          if (part != null) {
            final zone = part.zone;
            if (skin) {
              areas[zone.index]++;
              parts[i] = part.index + 1;
              zones[i] = zone.index + 1;
              next = zone;
            }
          }
        }
        if (next == previous) continue;
        if (previous != null) {
          final path = runs.putIfAbsent(previous, () => []);
          path.add(Rect.fromLTWH(start * dx, y * dy, (x - start) * dx, dy));
        }
        start = x;
        previous = next;
      }
    }
    return runs.isEmpty
        ? null
        : SkinMap(
            size,
            null,
            zones,
            areas,
            parts,
            frame.axis.distance,
            expected,
            frame,
            runs: runs,
            labels: mask,
            windowSkin: windowSkin,
            coreCoverage: [
              for (final (i, n) in core.indexed) n == 0 ? 0.0 : covered[i] / n,
            ],
            eyeSupport: eyes.every(
              (n) => n * dx * dy >= .012 * frame.axis.distanceSquared,
            ),
          );
  }
}

SkinMap? extractSkin((Size, List<double>, Uint8List) input) =>
    SkinMap.extract(input.$1, input.$2, input.$3);

class SkinOverlay extends CustomPainter {
  SkinOverlay(this.map, this.selected, this.marks);

  final List<Mark>? marks;

  final SkinMap map;
  final Zone? selected;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(
      size.width / map.size.width,
      size.height / map.size.height,
    );
    canvas.save();
    canvas.translate(
      (size.width - map.size.width * scale) / 2,
      (size.height - map.size.height * scale) / 2,
    );
    canvas.scale(scale);
    if (marks != null) {
      final pen = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 / scale;
      for (final mark in marks!) {
        final box = mark.bounds;
        final rect = Rect.fromLTRB(
          box.left * map.size.width,
          box.top * map.size.height,
          box.right * map.size.width,
          box.bottom * map.size.height,
        ).inflate(3 / scale);
        canvas.drawOval(rect.inflate(1 / scale), pen..color = Colors.black38);
        canvas.drawOval(rect, pen..color = mark.kind.color);
      }
      canvas.restore();
      return;
    }
    for (final entry in map.paths.entries) {
      final paint = Paint()
        ..color = entry.key.color.withAlpha(
          selected == null
              ? 145
              : selected == entry.key
              ? 182
              : 52,
        );
      canvas.drawPath(entry.value, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(SkinOverlay old) =>
      map != old.map || selected != old.selected || marks != old.marks;
}
