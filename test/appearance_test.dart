import 'dart:typed_data';

import 'package:dermis/appearance.dart';
import 'package:dermis/regions.dart';
import 'package:flutter_test/flutter_test.dart';

Photo sample({double focus = 140, double light = 128}) {
  final rgb = Uint8List(256 * 256 * 3);
  rgb.fillRange(0, rgb.length, 128);
  final zones = Uint8List(256 * 256);
  for (var y = 40; y < 72; y++) {
    for (var x = 40; x < 72; x++) {
      zones[y * 256 + x] = Zone.left.index + 1;
    }
  }
  return (
    rgb: rgb,
    zones: zones,
    areas: List.filled(5, 1024),
    focus: focus,
    light: light,
  );
}

void main() {
  test('D65 reference colors', () {
    expect(lab(255, 255, 255).l, closeTo(100, .001));
    expect(lab(0, 0, 0).l, 0);
    final red = lab(255, 0, 0);
    expect(red.l, closeTo(53.24, .01));
    expect(red.a, closeTo(80.09, .01));
    expect(red.b, closeTo(67.20, .01));
  });

  test('flat color is uniform and ignores pixels outside the region', () {
    final photo = sample();
    photo.rgb.fillRange(0, 256 * 20 * 3, 0);
    final r = measure(photo)[Zone.left]!;
    expect(r.strong, true);
    expect(r.coverage, 1);
    expect(r.texture, 0);
    expect(r.spread, closeTo(0, .001));
    expect(r.roughness, 0);
    expect(r.variation, closeTo(0, .001));
    expect(measure(photo)[Zone.left]!.color, r.color);
  });

  test('rejects blur, bad light and sparse coverage', () {
    expect(measure(sample(focus: 59)), isEmpty);
    expect(measure(sample(light: 220)), isEmpty);
    final photo = sample();
    photo.zones.fillRange(0, 256 * 60, 0);
    expect(measure(photo), isEmpty);
  });

  test('glare and shadow are counted but excluded from color', () {
    final photo = sample();
    for (var y = 40; y < 72; y++) {
      final i = (256 * y + 40) * 3;
      photo.rgb.fillRange(i, i + 12, 255);
      photo.rgb.fillRange(i + 12, i + 24, 0);
    }
    final r = measure(photo)[Zone.left]!;
    expect(r.shine, .125);
    expect(r.shadow, .125);
    expect(r.coverage, .75);
    expect(r.strong, false);
    expect(r.color.l, closeTo(lab(128, 128, 128).l, .001));
  });

  test('regional color, local contrast and texture stay distinct', () {
    final photo = sample();
    for (var y = 40; y < 72; y++) {
      for (var x = 40; x < 72; x++) {
        final i = y * 256 + x;
        photo.zones[i + 80] = Zone.right.index + 1;
        photo.rgb[(i + 80) * 3] = 170;
        if ((x + y).isEven) photo.rgb.fillRange(i * 3, i * 3 + 3, 90);
      }
    }
    final results = measure(photo);
    final left = results[Zone.left]!;
    final right = results[Zone.right]!;
    expect(left.texture, greaterThan(0));
    expect(left.roughness, greaterThan(0));
    expect(left.dark, greaterThan(0));
    expect(right.color.a, greaterThan(left.color.a));
    expect(distance(left.color, right.color), greaterThan(0));
  });
}
