import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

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

  // Estimate the portrait's own luminance and chroma from inner cheek pixels.
  // Never apply an absolute skin color range across different people.
  Uint8List mask(Size size, Uint8List pixels) {
    final result = Uint8List(256 * 256);
    if (pixels.length != result.length * 3) return result;
    final samples = List.generate(3, (_) => <int>[]);
    for (final side in [-.48, .48]) {
      final center = origin + axis * side + Offset(-axis.dy, axis.dx) * .43;
      final cx = (center.dx * 256 / size.width).floor();
      final cy = (center.dy * 256 / size.height).floor();
      final rx = (axis.distance * 22 / size.width).ceil();
      final ry = (axis.distance * 22 / size.height).ceil();
      for (var y = cy - ry; y <= cy + ry; y++) {
        for (var x = cx - rx; x <= cx + rx; x++) {
          if (x < 0 || y < 0 || x >= 256 || y >= 256) continue;
          final offset = (y * 256 + x) * 3;
          for (var c = 0; c < 3; c++) {
            samples[c].add(pixels[offset + c]);
          }
        }
      }
    }
    if (samples.first.length < 12) return result;
    final median = samples.map((values) {
      values.sort();
      return values[values.length ~/ 2];
    }).toList();
    for (var i = 0; i < result.length; i++) {
      final y = pixels[i * 3];
      final cr = pixels[i * 3 + 1] - median[1];
      final cb = pixels[i * 3 + 2] - median[2];
      if (y > 8 &&
          y < 249 &&
          (y - median[0]).abs() < 65 &&
          cr * cr + cb * cb <= 324) {
        result[i] = 1;
      }
    }
    return result;
  }

  Zone? zone(double px, double py) {
    final dx = px - origin.dx;
    final dy = py - origin.dy;
    final x = (dx * axis.dx + dy * axis.dy) / axis.distanceSquared;
    final y = (dy * axis.dx - dx * axis.dy) / axis.distanceSquared;
    final width = x.abs();
    if (y < -.5 && y > -1.05 && width < .72) return Zone.forehead;
    if (y < .23 || width > .94) return null;
    if (y > mouth.dy + .32 && y < mouth.dy + .58) {
      return (x - mouth.dx).abs() < .38 ? Zone.chin : null;
    }
    if (y > mouth.dy - .27 && (x - mouth.dx).abs() < .66) return null;
    if (y < nose.dy + .12 && (x - nose.dx).abs() < .19) return Zone.nose;
    if (y > mouth.dy || (x - nose.dx).abs() < .31) return null;
    return x < 0 ? Zone.left : Zone.right;
  }
}

class SkinMap {
  SkinMap(this.size, this.paths);

  final Size size;
  final Map<Zone, Path> paths;

  static SkinMap? extract(Size size, List<double> points, Uint8List pixels) {
    final frame = FaceFrame.fromPoints(points);
    if (frame == null) return null;
    final mask = frame.mask(size, pixels);
    final paths = <Zone, Path>{};
    final dx = size.width / 256;
    final dy = size.height / 256;
    for (var y = 0; y < 256; y++) {
      Zone? previous;
      var start = 0;
      for (var x = 0; x <= 256; x++) {
        final next = x < 256 && mask[y * 256 + x] != 0
            ? frame.zone((x + .5) * dx, (y + .5) * dy)
            : null;
        if (next == previous) continue;
        if (previous != null) {
          final path = paths.putIfAbsent(previous, Path.new);
          path.addRect(Rect.fromLTWH(start * dx, y * dy, (x - start) * dx, dy));
        }
        start = x;
        previous = next;
      }
    }
    return paths.isEmpty ? null : SkinMap(size, paths);
  }
}

class SkinOverlay extends CustomPainter {
  SkinOverlay(this.map, this.selected);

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
    for (final entry in map.paths.entries) {
      if (selected != null && selected != entry.key) continue;
      final paint = Paint()..color = entry.key.color.withAlpha(145);
      canvas.drawPath(entry.value, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(SkinOverlay old) =>
      map != old.map || selected != old.selected;
}
