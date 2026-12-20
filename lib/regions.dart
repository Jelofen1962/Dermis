import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'grid.dart';
import 'patterns.dart';

enum Zone {
  forehead('Forehead', Color(0xff139e95)),
  left('Left cheek', Color(0xffde6453)),
  right('Right cheek', Color(0xff9967d9)),
  nose('Nose', Color(0xffdf9822)),
  chin('Chin', Color(0xff317bc6));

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
    this.paths,
    this.zones,
    this.areas,
    this.parts,
    this.eyeSpan,
    this.expected,
    this.frame,
  );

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
  final Map<Zone, Path> paths;

  static SkinMap? extract(Size size, List<double> points, Uint8List mask) {
    final frame = FaceFrame.fromPoints(points);
    if (frame == null || mask.length != gridCells) return null;
    final parts = Uint8List(mask.length);
    final zones = Uint8List(mask.length);
    final areas = List.filled(Zone.values.length, 0);
    final expected = List.filled(Zone.values.length, 0);
    final paths = <Zone, Path>{};
    final dx = size.width / grid;
    final dy = size.height / grid;
    for (var y = 0; y < grid; y++) {
      Zone? previous;
      var start = 0;
      for (var x = 0; x <= grid; x++) {
        Zone? next;
        if (x < grid) {
          final i = y * grid + x;
          var part = frame.area((x + .5) * dx, (y + .5) * dy);
          if (mask[i] == 2 && part != null && part.zone != Zone.nose) {
            part = Area.noseSide;
          }
          if (part != null) {
            final zone = part.zone;
            expected[zone.index]++;
            if (mask[i] != 0) {
              areas[zone.index]++;
              parts[i] = part.index + 1;
              zones[i] = zone.index + 1;
              next = zone;
            }
          }
        }
        if (next == previous) continue;
        if (previous != null) {
          final path = paths.putIfAbsent(previous, Path.new);
          path.addRect(Rect.fromLTWH(start * dx, y * dy, (x - start) * dx, dy));
        }
        start = x;
        previous = next;
      }
    }
    return paths.isEmpty
        ? null
        : SkinMap(
            size,
            paths,
            zones,
            areas,
            parts,
            frame.axis.distance,
            expected,
            frame,
          );
  }
}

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
        canvas.drawOval(rect.inflate(1 / scale), pen..color = Colors.black87);
        canvas.drawOval(rect, pen..color = mark.kind.color);
      }
      canvas.restore();
      return;
    }
    for (final entry in map.paths.entries) {
      if (selected != null && selected != entry.key) continue;
      final paint = Paint()..color = entry.key.color.withAlpha(145);
      canvas.drawPath(entry.value, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(SkinOverlay old) =>
      map != old.map || selected != old.selected || marks != old.marks;
}
