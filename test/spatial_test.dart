import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:dermis/advice.dart';
import 'package:dermis/appearance.dart';
import 'package:dermis/grid.dart';
import 'package:dermis/history.dart';
import 'package:dermis/patterns.dart';
import 'package:dermis/regions.dart';
import 'package:dermis/report.dart';
import 'package:dermis/trace.dart';
import 'package:flutter_test/flutter_test.dart';

import 'appearance_test.dart' show sample;
import 'details_test.dart' show detail;

void main() {
  test(
    'duplicate crops, padding, low scores and masked centers are removed',
    () {
      final marks = mergeSpots([
        .51,
        .5,
        .04,
        .04,
        .55,
        0,
        .512,
        .5,
        .04,
        .04,
        .87,
        2,
        .8,
        .5,
        .04,
        .04,
        .65,
        1,
        .1,
        .1,
        .02,
        .02,
        .18,
        4,
        1.1,
        .5,
        .02,
        .02,
        .8,
        4,
        double.nan,
        .5,
        .02,
        .02,
        .8,
        4,
        .5,
        .8,
        .02,
        .02,
        .6,
        3,
      ], (i) => i % grid < .7 * grid);
      expect(marks, hasLength(2));
      expect(marks.first.confidence, .87);
      expect(marks.first.view, 2);
      expect(marks.first.bounds.left, closeTo(.492, .0001));
      expect(marks.last.bounds.top, closeTo(.79, .0001));
    },
  );

  test('moderate shade retains support and local red groups', () {
    final photo = sample();
    for (var y = 40; y < 72; y++) {
      for (var x = 40; x < 54; x++) {
        photo.rgb.setAll((y * grid + x) * 3, [66, 66, 66]);
      }
    }
    for (var y = 50; y < 53; y++) {
      for (var x = 46; x < 49; x++) {
        photo.rgb.setAll((y * grid + x) * 3, [85, 66, 66]);
      }
    }
    final r = measure(photo)[Zone.left]!;
    expect(r.shadow, greaterThan(.35));
    expect(r.strong, isFalse);
    expect(r.coverage, 1);
    expect(r.marks.any((m) => m.kind == PatternKind.red), isTrue);
    final support = r.pixels
        .singleWhere((p) => p.index == 50 * grid + 45)
        .support;
    expect(support, inExclusiveRange(0, .51));
  });

  test('bilateral comparison rejects a missing side', () {
    final r = measure(sample(), detail: detail(), bilateral: true)[Zone.left]!;
    expect(r.details.eye, isNull);
    expect(r.details.pigment, 0);
  });

  test(
    'export traces local and model evidence without retaining it in history',
    () {
      final photo = sample();
      final frame = FaceFrame(
        const Offset(50, 40),
        const Offset(40, 0),
        const Offset(0, .5),
        const Offset(0, 1),
      );
      final parts = Uint8List(gridCells);
      for (var i = 0; i < gridCells; i++) {
        if (photo.zones[i] > 0) parts[i] = Area.leftCheek.index + 1;
      }
      final map = SkinMap(
        const Size(1024, 1024),
        {},
        photo.zones,
        photo.areas,
        parts,
        40,
        photo.areas,
        frame,
      );
      for (var y = 50; y < 54; y++) {
        for (var x = 50; x < 54; x++) {
          photo.rgb[(grid * y + x) * 3] = 164;
        }
      }
      final r = measure(
        photo,
        detections: [52 / grid, 52 / grid, .01, .01, .83, 4],
      );
      final report = PhotoReport(
        DateTime(2026),
        r,
        '',
        {},
        scan: {'detectorAvailable': true},
      );
      final trace = scanTrace(report, map, {}, ['maps/red.png'], spatial: true);
      final analysis = Analysis.capture(report);
      final input = AdviceInput(analysis, [], {}, {}, trace: trace);
      final data = jsonDecode(input.documents['analysis.json']!);
      expect(data['schemaVersion'], 2);
      expect(data['grid'], [1024, 1024]);
      final region = data['regions'][Zone.left.index];
      final marks = region['detections'] as List;
      expect(marks.length, r[Zone.left]!.marks.length);
      expect(marks.singleWhere((m) => m['type'] == 'spot')['confidence'], .83);
      expect(marks.singleWhere((m) => m['type'] == 'red')['areaGridPx'], 16);
      expect(data['regions'][Zone.nose.index]['detections'], isNull);
      expect(data['maps'][0]['min'], -8);
      expect(jsonEncode(analysis), isNot(contains('bboxNormalized')));
      expect(
        jsonEncode(scanTrace(report, map, {}, [], spatial: false)),
        isNot(contains('bboxNormalized')),
      );
    },
  );
}
