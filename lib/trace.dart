import 'dart:typed_data';
import 'dart:ui';

import 'appearance.dart';
import 'grid.dart';
import 'maps.dart';
import 'patterns.dart';
import 'regions.dart';
import 'report.dart';

// Live inspection data is separate from the compact, persistent history entry.
Map<String, Object?> scanTrace(
  PhotoReport report,
  SkinMap map,
  Map manifest,
  Iterable<String> files, {
  required bool spatial,
}) {
  final counts = List.filled(Area.values.length + 1, 0);
  for (final part in map.parts) {
    counts[part]++;
  }
  final quality = report.scan['qualityMetrics'] as Map?;
  final focus = quality?['laplacianVariance160'] as num?;
  final light = quality?['meanGray160'] as num?;
  Map<String, Object?> region(Zone zone) {
    final r = report.readings[zone];
    final area = map.areas[zone.index];
    final expected = map.expected[zone.index];
    final reasons = <String>[
      if (area < 100) 'insufficient segmented skin',
      if (expected == 0 || area < .35 * expected) 'limited facial coverage',
      if (r == null && area >= 100)
        'insufficient usable skin or complete neighborhoods',
      if (r != null && r.coverage < .8) 'limited usable skin',
      if (r != null && r.shadow >= .35) 'extensive shadow',
      if (focus != null && focus < 100) 'low sharpness',
      if (light != null && (light < 65 || light > 195)) 'uneven exposure',
    ];
    if (r != null && !r.strong && reasons.isEmpty)
      reasons.add('limited neighborhoods');
    final samples = <int, Pixel>{};
    if (spatial && r != null) {
      final keys = r.marks.map((m) => m.cell).toSet();
      for (final pixel in r.pixels) {
        if (keys.contains(pixel.index)) samples[pixel.index] = pixel;
      }
    }
    Map<String, Object?> detection(int index, Mark mark) {
      final b = mark.bounds;
      final center = map.frame.local(
        b.center.dx * map.size.width,
        b.center.dy * map.size.height,
      );
      final pixel = samples[mark.cell];
      return {
        'id': '${zone.name}_${index + 1}',
        'type': mark.kind.name,
        'subregion': mark.cell == null ? null : map.partAt(mark.cell!)?.name,
        'bboxNormalized': [b.left, b.top, b.width, b.height],
        'centerEyeDistances': [center.dx, center.dy],
        'confidence': mark.confidence,
        'view': mark.view,
        'areaGridPx': mark.pixels,
        'sampleCell': mark.cell,
        'localDeltaA': pixel?.redness,
        'localAbsDeltaL': pixel?.tone,
        'support': pixel?.support,
      };
    }

    return {
      'id': zone.name,
      'label': zone.label,
      'parsedSkinPx': area,
      'geometricWindowPx': expected,
      'usableSkinRatio': r?.coverage,
      'eligibleForDetailedAnalysis': r?.strong ?? false,
      'rejectionReasons': reasons,
      'unavailable': [
        for (final k in PatternKind.values)
          if (r?.available(k) != true) k.name,
      ],
      'subregionsPx': {
        for (final a in Area.values)
          if (a.zone == zone) a.name: counts[a.index + 1],
      },
      if (spatial)
        'detections': r == null
            ? null
            : [for (final item in r.marks.indexed) detection(item.$1, item.$2)],
    };
  }

  return {
    ...report.scan,
    'grid': [grid, grid],
    'models': {
      'bundle': manifest['version'],
      'faceLocator': {'model': 'YuNet', 'revision': manifest['revision']},
      'segmentation': manifest['segmentation'],
      'detector': manifest['detector'],
      'classifiers': manifest['classifiers'],
    },
    'thresholds': {
      'modelMinimum': spotThreshold,
      'nmsIoU': overlapLimit,
      'redDeltaAAbove': redThreshold,
      'darkDeltaLBelow': darkThreshold,
      'backgroundRadiiPx': backgroundRadii,
      'shadowBelowMedianL': shadowLimit,
      'minComponentPx': {
        'red': 4,
        'dark': 4,
        'texture': 6,
        'pigment': 12,
        'circle': 12,
      },
      'pigment': {'maxDeltaL': -5, 'minDeltaB': 2, 'maxDeltaA': 6},
      'minimumUsableFraction': .55,
    },
    'regions': [for (final z in Zone.values) region(z)],
    'maps': [
      for (final layer in HeatLayer.values)
        if (files.contains('maps/${layer.name}.png'))
          {
            'file': 'maps/${layer.name}.png',
            'meaning': layer.title,
            'min': layer.low,
            'max': layer.high,
            'unit': layer.unit,
          },
    ],
    if (files.contains('maps/regions.png'))
      'regionMask': {
        'file': 'maps/regions.png',
        'rgb': {
          for (final z in Zone.values)
            z.name: (z.color.toARGB32() & 0xffffff)
                .toRadixString(16)
                .padLeft(6, '0'),
        },
      },
    'limitations': [
      'Experimental visual candidates. Scores are uncalibrated. Null means unavailable.',
      'Counts overlap across methods. Missing skin and low input resolution can hide marks.',
      if (spatial)
        'Boxes are x,y,width,height fractions of the upright image. Samples use one representative grid cell. Eye coordinates are 2D offsets from the eye midpoint.',
      if (spatial)
        'View 0 is the face. Views 1-4 are upper left, lower left, upper right, lower right.',
      'Repeatability requires repeated controlled captures.',
    ],
  };
}

Future<Uint8List> evidenceLayer(
  SkinMap map,
  PhotoReport report,
  bool boxes,
) async {
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  final paint = Paint()..isAntiAlias = false;
  if (boxes) {
    paint.style = PaintingStyle.stroke;
    paint.strokeWidth = 2;
    for (final r in report.readings.values) {
      for (final mark in r.marks) {
        if (mark.kind != PatternKind.spot) continue;
        final b = mark.bounds;
        canvas.drawRect(
          Rect.fromLTRB(
            b.left * grid,
            b.top * grid,
            b.right * grid,
            b.bottom * grid,
          ),
          paint..color = mark.kind.color,
        );
      }
    }
  } else {
    canvas.scale(grid / map.size.width, grid / map.size.height);
    for (final e in map.paths.entries) {
      canvas.drawPath(e.value, paint..color = e.key.color);
    }
  }
  final picture = recorder.endRecording();
  final image = picture.toImageSync(grid, grid);
  picture.dispose();
  try {
    final png = await image.toByteData(format: ImageByteFormat.png);
    return png!.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}
