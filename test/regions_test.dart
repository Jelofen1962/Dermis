import 'dart:typed_data';

import 'package:dermis/appearance.dart';
import 'package:dermis/grid.dart';
import 'package:dermis/regions.dart';
import 'package:flutter/foundation.dart' show compute, listEquals;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const size = Size(256, 256);
  const points = <double>[98, 100, 158, 100, 128, 131, 109, 157, 147, 157];

  test('maps skin pixels to the same five measured regions', () {
    final mask = Uint8List(gridCells)..fillRange(0, gridCells, 1);
    final rgb = Uint8List(gridCells * 3)..fillRange(0, gridCells * 3, 128);
    final map = SkinMap.extract(size, points, mask)!;
    final result = measure((
      rgb: rgb,
      zones: map.zones,
      areas: map.areas,
      focus: 130,
      light: 128,
    ));
    expect(result.keys, unorderedEquals(Zone.values));
    for (final reading in result.values) {
      expect(reading.coverage, 1);
      expect(reading.color.l, closeTo(53.59, .01));
    }
  });

  test(
    'worker keeps measurements and lazy overlay geometry identical',
    () async {
      final mask = Uint8List(gridCells)..fillRange(0, gridCells, 1);
      final expected = SkinMap.extract(size, points, mask)!;
      final actual = (await compute(extractSkin, (size, points, mask)))!;
      expect(listEquals(actual.zones, expected.zones), isTrue);
      expect(listEquals(actual.parts, expected.parts), isTrue);
      expect(actual.areas, expected.areas);
      for (final z in Zone.values) {
        expect(actual.paths[z]!.getBounds(), expected.paths[z]!.getBounds());
      }
    },
  );

  test('extracts five zones only where skin is present', () {
    final mask = Uint8List(gridCells);
    expect(SkinMap.extract(size, points, mask), isNull);
    mask.fillRange(0, mask.length, 1);
    mask[243 * grid + 515] = 0;
    final map = SkinMap.extract(size, points, mask)!;
    expect(map.paths.keys, unorderedEquals(Zone.values));
    final forehead = map.paths[Zone.forehead]!;
    expect(forehead.contains(const Offset(128.875, 60.875)), false);
    expect(map.paths[Zone.forehead]!.contains(const Offset(120, 60)), true);
    expect(map.paths[Zone.nose]!.contains(const Offset(128, 130)), true);
    expect(map.paths[Zone.left]!.contains(const Offset(90, 130)), true);
    expect(map.paths[Zone.right]!.contains(const Offset(166, 130)), true);
    expect(map.paths[Zone.chin]!.contains(const Offset(128, 183)), true);
  });

  test('both parser eyes must have area and stay outside skin', () {
    final mask = Uint8List(gridCells)..fillRange(0, gridCells, 1);
    void eye(int center, int id) {
      for (var y = 388; y < 412; y++) {
        mask.fillRange(y * grid + center - 30, y * grid + center + 30, id);
      }
    }

    eye(392, 4);
    expect(SkinMap.extract(size, points, mask)!.eyeSupport, isFalse);
    eye(632, 5);
    mask[240 * grid + 512] = 17;
    final map = SkinMap.extract(size, points, mask)!;
    expect(map.eyeSupport, isTrue);
    expect(map.partAt(240 * grid + 512), isNull);
  });

  test('omits eyes, brows and lips and rejects invalid geometry', () {
    final frame = FaceFrame.fromPoints(points)!;
    expect(frame.zone(98, 100), isNull);
    expect(frame.zone(158, 84), isNull);
    expect(frame.zone(128, 157), isNull);
    expect(FaceFrame.fromPoints([]), isNull);
    expect(FaceFrame.fromPoints(List.filled(10, 0)), isNull);
  });
}
