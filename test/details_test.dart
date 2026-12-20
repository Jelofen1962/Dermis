import 'dart:typed_data';

import 'package:dermis/appearance.dart';
import 'package:dermis/patterns.dart';
import 'package:dermis/regions.dart';
import 'package:dermis/report.dart';
import 'package:flutter_test/flutter_test.dart';

import 'appearance_test.dart' show sample;

DetailInput detail({double span = 220}) {
  final parts = Uint8List(65536);
  for (var y = 40; y < 72; y++) {
    for (var x = 40; x < 72; x++) {
      final area = y < 44 ? Area.leftEye : Area.leftCheek;
      parts[y * 256 + x] = area.index + 1;
    }
  }
  return (
    parts: parts,
    gray: Uint8List(1024 * 768)..fillRange(0, 1024 * 768, 128),
    width: 1024,
    height: 768,
    eyeSpan: span,
  );
}

void main() {
  test('fine patterns separate dots and pits on a rectangular image', () {
    final input = detail();
    final gray = input.gray;
    gray[150 * 1024 + 200] = 100;
    gray[120 * 1024 + 200] = 100; // Under-eye band.
    gray[150 * 1024 + 160] = 100; // Mask edge.
    final pit = 180 * 1024 + 240;
    for (var y = -2; y <= 2; y++) {
      for (var x = -2; x <= 2; x++) {
        gray[pit + y * 1024 + x] = 105;
      }
    }
    gray[pit] = 100;
    gray[pit + 6] = 150;
    final result = analyzePhoto((photo: sample(), detail: input));
    final r = result[Zone.left]!;
    expect(r.details.fine, isTrue);
    expect(r.marks, hasLength(2));
    final dot = r.marks.singleWhere((m) => m.kind == PatternKind.pore);
    expect(dot.bounds.left, 198 / 1024);
    expect(dot.bounds.top, 148 / 768);
    expect(r.marks.last.kind, PatternKind.pit);
  });

  test('compares the eye band with its cheek and groups warm patches', () {
    final photo = sample();
    for (var y = 40; y < 44; y++) {
      for (var x = 40; x < 72; x++) {
        final i = 3 * (y * 256 + x);
        photo.rgb.fillRange(i, i + 3, x.isEven ? 100 : 105);
      }
    }
    for (var y = 50; y < 54; y++) {
      for (var x = 50; x < 54; x++) {
        photo.rgb.setAll(3 * (y * 256 + x), [120, 105, 85]);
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
