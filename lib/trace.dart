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
  final ids = {
    if (spatial)
      for (final entry in report.readings.entries)
        for (final (i, mark) in entry.value.marks.indexed)
          mark: '${entry.key.name}_${i + 1}',
  };
  final left = report.readings[Zone.left];
  final right = report.readings[Zone.right];
  Map<String, Object?> region(Zone zone) {
    final r = report.readings[zone];
    final area = map.areas[zone.index];
    final expected = map.expected[zone.index];
    final window = map.windowSkin?[zone.index] ?? area;
    final core = map.coreCoverage?[zone.index];
    final reasons = <String>[
      if (area < 100) 'insufficient segmented skin',
      if (expected == 0 || window < .35 * expected) 'limited facial coverage',
      if (core != null && core < minimumCore) 'limited landmark core coverage',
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
      final keys = {for (final m in r.marks.followedBy(r.rejected)) m.cell};
      for (final pixel in r.pixels) {
        if (keys.contains(pixel.index)) samples[pixel.index] = pixel;
      }
    }
    Map<String, Object?> detection(Mark mark) {
      final b = mark.bounds;
      final center = map.frame.local(
        b.center.dx * map.size.width,
        b.center.dy * map.size.height,
      );
      final pixel = samples[mark.cell];
      return {
        if (ids.containsKey(mark)) 'id': ids[mark],
        if (mark.sources.isNotEmpty)
          'sourceIds': [for (final source in mark.sources) ids[source]],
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
      'skinInWindowPx': window,
      'skinToWindowRatio': expected == 0 ? null : window / expected,
      'landmarkCoreCoverage': core,
      'usableSkinRatio': r?.coverage,
      'excludedSmallGroups': r?.rejected.length,
      if (spatial && r != null)
        'belowSizeFloor': r.rejected.map(detection).toList(),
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
      if (spatial) 'detections': r?.marks.map(detection).toList(),
    };
  }

  return {
    ...report.scan,
    'schemaVersion': 3,
    'grid': [grid, grid],
    'qualityMetrics': {
      ...?quality?.cast<String, Object?>(),
      'eyeMaskSupport': map.eyeSupport,
      'underEyeLimitations': eyeLimitations(map, report.readings),
      'asymmetricLighting': left == null || right == null
          ? null
          : report.colorLimited,
      if (left != null && right != null)
        'cheekShadowGap': (left.shadow - right.shadow).abs(),
    },
    'models': {
      'bundle': manifest['version'],
      'faceLocator': {'model': 'YuNet', 'revision': manifest['revision']},
      'segmentation': manifest['segmentation'],
      'detector': manifest['detector'],
      'classifiers': manifest['classifiers'],
    },
    'thresholds': {
      'minimumCoreCoverage': minimumCore,
      'cheekLightnessGap': lightGapLimit,
      'cheekShadowGap': shadowGapLimit,
      'minimumEyeAreaInEyeDistancesSquared': .012,
      'unmatchedColorMinGridPx':
          report.readings.values.firstOrNull?.minimumArea,
      'fusionMinColorBoxFraction': fusionOverlap,
      'modelMinimum': spotThreshold,
      'nmsIoU': overlapLimit,
      'crossViewMinContainment': nestedCoverage,
      'crossViewMaxCenterOffsetFraction': nestedOffset,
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
      'broadPigment': {
        'offsetEyeDistances': .14,
        'minOpposingPairs': 2,
        'maxDeltaL': -3,
        'minDeltaB': 2,
        'maxAbsDeltaA': 6,
      },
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
    'visualFiles': files.toList(),
    if (files.contains('maps/segmentation.png'))
      'segmentationMask': 'Grayscale intensity = 12 times parser class ID',
    if (files.contains('maps/detections.png'))
      'boxColors': {
        for (final k in overlayKinds)
          k.name: (k.color.toARGB32() & 0xffffff).toRadixString(16),
      },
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
      'Use fused counts only for combined candidates. Source layers overlap. Missing skin and low resolution can hide marks.',
      'Under-eye darkness is cheek median L* minus band mean L*. Eye mask area cannot establish that eyes are open.',
      'Landmark cores are approximate expected skin areas. Their coverage is not segmentation accuracy.',
      if (spatial)
        'Boxes are x,y,width,height fractions of the upright image. Samples use one representative grid cell. Eye coordinates are 2D offsets from the eye midpoint.',
      if (spatial)
        'View 0 is the face. Views 1-4 are upper left, lower left, upper right, lower right.',
      'Repeatability requires repeated controlled captures.',
    ],
  };
}

const overlayKinds = {
  PatternKind.red,
  PatternKind.dark,
  PatternKind.spot,
  PatternKind.pigment,
  PatternKind.circle,
};

enum Evidence { regions, segmentation, model, detections, fused, excluded }

Future<Uint8List> evidenceLayer(
  SkinMap map,
  PhotoReport report,
  Evidence layer,
) async {
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  final paint = Paint()..isAntiAlias = false;
  if (layer == Evidence.segmentation) {
    final labels = map.labels!;
    for (var y = 0; y < grid; y++) {
      var x = 0;
      while (x < grid) {
        final start = x;
        final id = labels[y * grid + x++];
        while (x < grid && labels[y * grid + x] == id) {
          x++;
        }
        final v = id * 12;
        canvas.drawRect(
          Rect.fromLTWH(start.toDouble(), y.toDouble(), (x - start) * 1.0, 1),
          paint..color = Color.fromARGB(255, v, v, v),
        );
      }
    }
  } else if (layer != Evidence.regions) {
    paint.style = PaintingStyle.stroke;
    paint.strokeWidth = 1;
    for (final r in report.readings.values) {
      final marks = layer == Evidence.excluded ? r.rejected : r.marks;
      for (final mark in marks) {
        if (layer == Evidence.model && mark.kind != PatternKind.spot) continue;
        if (layer == Evidence.fused && mark.kind != PatternKind.fused) continue;
        if (layer == Evidence.detections && !overlayKinds.contains(mark.kind)) {
          continue;
        }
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
