import 'package:dermis/labels.dart';
import 'dart:io';
import 'dart:typed_data';

import 'package:dermis/appearance.dart';
import 'package:dermis/grid.dart';
import 'package:dermis/regions.dart';
import 'package:dermis/report.dart';
import 'package:dermis/report_page.dart';
import 'package:dermis/report_pdf.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<Zone, Reading> portrait({double focus = 130}) {
  final rgb = Uint8List(gridCells * 3)..fillRange(0, gridCells * 3, 128);
  final zones = Uint8List(gridCells);
  for (final zone in Zone.values) {
    final start = 10 + zone.index * 40;
    for (var y = 10; y < 42; y++) {
      for (var x = start; x < start + 32; x++) {
        final i = y * grid + x;
        zones[i] = zone.index + 1;
        if (zone == Zone.left && (x + y).isEven) {
          rgb.fillRange(i * 3, i * 3 + 3, 90);
        }
      }
    }
  }
  return measure((
    rgb: rgb,
    zones: zones,
    areas: List.filled(5, 1024),
    focus: focus,
    light: 128,
  ));
}

PhotoReport demo(Map<Zone, Reading> values) => PhotoReport(
  DateTime(2026, 1, 1, 12),
  values,
  'Synthetic sample - no personal data.',
  {
    'acne': [0, 0, 0, 0, 0],
    'wrinkles': [0, 3],
  },
);

void main() {
  test('equal region weighting and classifier independence', () {
    final values = portrait();
    final report = demo(values);
    expect(report.scores[Zone.right]!.index, 1);
    expect(report.scores[Zone.left]!.index, lessThan(1));
    expect(report.overall!.index, inInclusiveRange(0, 1));
    final expected = (4 + report.scores[Zone.left]!.index) / 5;
    expect(report.overall!.index, closeTo(expected, .0001));
    expect(report.predictions['Blemish pattern'], 'Inconclusive');
    expect(report.predictions['Wrinkle pattern'], contains('95%'));
    final missing = PhotoReport(report.time, values, 'Test', {});
    expect(missing.overall!.index, report.overall!.index);
    expect(missing.predictions['Wrinkle pattern'], 'Unavailable');
  });

  test('requires three qualifying regions and preserves partial results', () {
    final values = portrait()
      ..remove(Zone.left)
      ..remove(Zone.right);
    expect(demo(values).overall, isNotNull);
    values.remove(Zone.nose);
    final partial = demo(values);
    expect(partial.overall, isNull);
    expect(partial.scores.length, 2);
    expect(partial.region(Zone.left)['Status'], contains('Insufficient'));
    expect(partial.predictions.length, 1);
    final limited = demo(portrait(focus: 80));
    expect(limited.overall, isNull);
    expect(limited.scores, isEmpty);
    expect(limited.readings.length, 5);
  });

  test('exports synthetic measurements with the verified manifest', () async {
    final manifest = await File('assets/manifest.json').readAsString();
    final bytes = await createPdf(demo(portrait()), manifest);
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    await File('dermis-sample.pdf').writeAsBytes(bytes);
    final partial = await createPdf(demo(portrait(focus: 80)), manifest);
    expect(String.fromCharCodes(partial.take(5)), '%PDF-');
  });

  testWidgets('dashboard shows exclusions and keeps export available', (
    tester,
  ) async {
    final report = demo(portrait(focus: 80));
    await tester.pumpWidget(MaterialApp(home: ReportPage(report)));
    expect(find.textContaining('داده‌ی کافی نداریم'), findsWidgets);
    expect(find.text(labelFa(report.coverage)), findsOneWidget);
    expect(find.text('ذخیره‌ی PDF'), findsOneWidget);
  });
}
