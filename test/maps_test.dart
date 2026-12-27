import 'dart:convert';
import 'dart:typed_data';

import 'package:dermis/appearance.dart';
import 'package:dermis/grid.dart';
import 'package:dermis/maps.dart';
import 'package:dermis/regions.dart';
import 'package:dermis/report.dart';
import 'package:dermis/trace.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const size = Size(256, 256);
  const points = <double>[98, 100, 158, 100, 128, 131, 109, 157, 147, 157];
  late SkinMap skin;
  late Map<Zone, Reading> readings;
  const hole = 243 * grid + 515;
  const glare = 243 * grid + 463;
  const spot = 243 * grid + 563;

  setUp(() {
    final mask = Uint8List(gridCells)..fillRange(0, gridCells, 1);
    mask[hole] = 0;
    skin = SkinMap.extract(size, points, mask)!;
    final rgb = Uint8List(gridCells * 3)..fillRange(0, gridCells * 3, 128);
    rgb.fillRange(glare * 3, glare * 3 + 3, 255);
    rgb[spot * 3] = 170;
    readings = measure((
      rgb: rgb,
      zones: skin.zones,
      areas: skin.areas,
      focus: 130,
      light: 128,
    ));
  });

  test('all layers respect holes and separate glare from local contrast', () {
    for (final layer in HeatLayer.values) {
      final field = HeatField(skin, readings, layer, Group.all);
      expect(field.values.containsKey(hole), false);
      expect(field.mean, isNotNull);
      expect(field.values.values.every((v) => v.isFinite), true);
    }
    HeatField view(HeatLayer layer) =>
        HeatField(skin, readings, layer, Group.t);
    expect(view(HeatLayer.red).values[spot], greaterThan(6));
    expect(view(HeatLayer.tone).values[spot], greaterThan(0));
    expect(view(HeatLayer.texture).values[spot], greaterThan(0));
    expect(view(HeatLayer.shine).values[glare], greaterThan(25));
    expect(view(HeatLayer.support).values[glare], 0);
    expect(view(HeatLayer.red).values[glare], isNull);
  });

  test('subregions partition the measured pixels', () {
    HeatField view(Enum region) =>
        HeatField(skin, readings, HeatLayer.support, region);
    final t = view(Group.t).values.keys.toSet();
    final u = view(Group.u).values.keys.toSet();
    expect(t.intersection(u), isEmpty);
    final all = view(Group.all).values;
    expect(t.length + u.length, all.length);
    expect(all.keys.every((i) => t.contains(i) || u.contains(i)), isTrue);
    for (final area in Area.values) {
      expect(view(area).mean, isNotNull, reason: area.label);
    }
    expect(HeatField(skin, {}, HeatLayer.tone, Group.all).mean, isNull);
  });

  test('worker RGBA and statistics match reference regions', () {
    final samples = HeatSamples(skin.parts, readings);
    for (final layer in HeatLayer.values) {
      for (final area in <Enum>[Group.all, Group.t, Area.upper]) {
        final field = HeatField(skin, readings, layer, area);
        final data = colorize(samples.request(layer, area));
        expect(data.total, field.total);
        expect(data.count, field.values.length);
        expect(data.mean, field.mean);
        expect(data.rgba[hole * 4 + 3], 0);
        if (field.values.isNotEmpty) {
          final first = field.values.entries.first;
          final color = layer.color(first.value).toARGB32();
          expect(data.rgba.sublist(first.key * 4, first.key * 4 + 4), [
            (color >> 16) & 255,
            (color >> 8) & 255,
            color & 255,
            255,
          ]);
        }
      }
    }
  });
  test('evidence layers encode PNGs for the live ZIP', () async {
    final report = PhotoReport(DateTime(2026), readings, '', {});
    for (final layer in Evidence.values) {
      final png = await evidenceLayer(skin, report, layer);
      expect(png.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
      expect(png.buffer.asByteData().getUint32(16), grid);
      expect(png.buffer.asByteData().getUint32(20), grid);
    }
  });

  testWidgets('compare and reset zoom', (tester) async {
    final png = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
    );
    await tester.pumpWidget(MaterialApp(home: MapViewer(png, skin, readings)));
    await tester.pumpAndSettle();
    final viewer = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer),
    );
    final controller = viewer.transformationController!;
    controller.value = Matrix4.diagonal3Values(2, 2, 1);
    await tester.tap(find.byTooltip('نمایش عکس اصلی'));
    await tester.pumpAndSettle();
    expect(find.text('عکس اصلی'), findsOneWidget);
    expect(controller.value.getMaxScaleOnAxis(), 2);
    await tester.tap(find.byTooltip('نمایش بررسی'));
    await tester.tap(find.byTooltip('بازنشانی بزرگ‌نمایی'));
    await tester.pumpAndSettle();
    expect(controller.value.getMaxScaleOnAxis(), 1);
    expect(find.text('عکس اصلی'), findsNothing);
  });
}
