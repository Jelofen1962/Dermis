import 'dart:typed_data';

import 'package:dermis/appearance.dart';
import 'package:dermis/grid.dart';
import 'package:dermis/patterns.dart';
import 'package:dermis/regions.dart';
import 'package:dermis/report.dart';
import 'package:flutter_test/flutter_test.dart';

import 'appearance_test.dart' show sample;

DetailInput detail({double span = 220}) {
  final parts = Uint8List(gridCells);
  for (var y = 40; y < 72; y++) {
    for (var x = 40; x < 72; x++) {
      final area = y < 44 ? Area.leftEye : Area.leftCheek;
      parts[y * grid + x] = area.index + 1;
    }
  }
  return (
    parts: parts,
    gray: Uint8List(2048 * 1536)..fillRange(0, 2048 * 1536, 128),
    width: 2048,
    height: 1536,
    eyeSpan: span,
  );
}

void main() {
  test('fine samples follow pixel centers on uneven grids', () {
    final gray = Uint8List(2048 * 1537)..fillRange(0, 2048 * 1537, 128);
    gray[76 * 2048 + 100] = 100;
    final result = measure(
      sample(),
      detail: (
        parts: detail().parts,
        gray: gray,
        width: 2048,
        height: 1537,
        eyeSpan: 220.0,
      ),
    );
    expect(result[Zone.left]!.marks.single.cell, 50 * grid + 50);
  });

  test('fine detail works at the full 3072 pixel limit', () {
    final input = detail();
    final gray = Uint8List(3072 * 2048)..fillRange(0, 3072 * 2048, 128);
    gray[100 * 3072 + 150] = 100;
    final result = measure(
      sample(),
      detail: (
        parts: input.parts,
        gray: gray,
        width: 3072,
        height: 2048,
        eyeSpan: 330.0,
      ),
    );
    final mark = result[Zone.left]!.marks.single;
    expect(mark.kind, PatternKind.pore);
    expect(mark.bounds.left, 147 / 3072);
    expect(mark.bounds.top, 97 / 2048);
  });

  test('fine patterns separate dots and pits on a rectangular image', () {
    final input = detail();
    final gray = input.gray;
    gray[75 * 2048 + 100] = 100;
    gray[60 * 2048 + 100] = 100; // Under-eye band.
    gray[75 * 2048 + 80] = 100; // Mask edge.
    final pit = 90 * 2048 + 120;
    for (var y = -2; y <= 2; y++) {
      for (var x = -2; x <= 2; x++) {
        gray[pit + y * 2048 + x] = 105;
      }
    }
    gray[pit] = 100;
    gray[pit + 6] = 150;
    final result = analyzePhoto((photo: sample(), detail: input));
    final r = result[Zone.left]!;
    expect(r.details.fine, isTrue);
    expect(r.marks, hasLength(2));
    final dot = r.marks.singleWhere((m) => m.kind == PatternKind.pore);
    expect(dot.bounds.left, 98 / 2048);
    expect(dot.bounds.top, 73 / 1536);
    expect(r.marks.last.kind, PatternKind.pit);
  });

  test('compares the eye band with its cheek and groups warm patches', () {
    final photo = sample();
    for (var y = 40; y < 44; y++) {
      for (var x = 40; x < 72; x++) {
        final i = 3 * (y * grid + x);
        photo.rgb.fillRange(i, i + 3, x.isEven ? 100 : 105);
      }
    }
    for (var y = 50; y < 54; y++) {
      for (var x = 50; x < 54; x++) {
        photo.rgb.setAll(3 * (y * grid + x), [120, 105, 85]);
      }
    }
    final values = measure(photo, detail: detail());
    final r = values[Zone.left]!;
    expect(r.details.eye!.fraction, 1);
    expect(r.details.eye!.darkness, greaterThan(6));
    expect(r.details.eye!.texture, greaterThan(0));
    expect(r.details.pigment, closeTo(16 / 896, .0001));
    expect(r.marks.map((m) => m.kind), contains(PatternKind.circle));
    final report = PhotoReport(DateTime(2026), values, '', {});
    expect(report.region(Zone.left)['Dark under-eye area'], '100.0%');
    expect(report.region(Zone.left)['Pigmentation-like area'], '1.8%');
  });

  test('broad warm patches and neutral shadows stay distinct', () {
    final photo = sample();
    final parts = Uint8List(gridCells);
    photo.areas[Zone.left.index] = 96 * 96;
    for (var y = 40; y < 136; y++) {
      for (var x = 40; x < 136; x++) {
        parts[y * grid + x] = Area.leftCheek.index + 1;
        photo.zones[y * grid + x] = Zone.left.index + 1;
      }
    }
    double area(List<int> rgb) {
      for (var y = 68; y < 108; y++) {
        for (var x = 68; x < 108; x++) {
          photo.rgb.setAll(3 * (y * grid + x), rgb);
        }
      }
      final values = measure(
        photo,
        detail: (
          parts: parts,
          width: grid,
          height: grid,
          gray: Uint8List(0),
          eyeSpan: 200.0,
        ),
      );
      return values[Zone.left]!.details.pigment!;
    }

    expect(area([105, 105, 105]), 0);
    expect(area([120, 105, 85]), greaterThan(.1));
  });

  test('a brighter eye band has a negative signed difference', () {
    final photo = sample();
    for (var y = 40; y < 44; y++) {
      final i = 3 * (y * grid + 40);
      photo.rgb.fillRange(i, i + 96, 142);
    }
    final r = measure(photo, detail: detail())[Zone.left]!;
    expect(r.details.eye!.darkness, lessThan(0));
    expect(r.details.eye!.fraction, 0);
  });

  test('distinguishes no matches from unavailable detail', () {
    final flat = measure(sample(), detail: detail())[Zone.left]!;
    expect(flat.marks, isEmpty);
    expect(flat.details.eye!.darkness, closeTo(0, .001));
    expect(flat.details.fine, isTrue);
    final small = measure(sample(), detail: detail(span: 90))[Zone.left]!;
    expect(small.details.fine, isFalse);
    expect(small.details.pigment, 0);
    final weak = measure(sample(focus: 70), detail: detail())[Zone.left]!;
    expect(weak.details.eye, isNull);
    expect(weak.details.fine, isFalse);
    expect(weak.details.pigment, isNull);
  });
}
