import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:dermis/appearance.dart';
import 'package:dermis/main.dart' show retake;
import 'package:dermis/patterns.dart';
import 'package:dermis/regions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'evaluate runner portraits with app sampling rules',
    () {
      final root = Directory(Platform.environment['PORTRAITS']!);
      for (final folder in root.listSync().whereType<Directory>()) {
        File file(String name) => File('${folder.path}/$name');
        final data = jsonDecode(file('input').readAsStringSync());
        List<double> values(String key) => (data[key] as List).cast<double>();
        final quality = values('quality');
        final issue = retake(values('bounds'), quality);
        if (issue != null) continue;
        final size = Size(
          data['size'][0].toDouble(),
          data['size'][1].toDouble(),
        );
        final map = SkinMap.extract(
          size,
          values('points'),
          file('mask').readAsBytesSync(),
        );
        if (map == null) continue;
        final width = data['source'][0] as int;
        final readings = measureScan((
          boxes: file('boxes').readAsBytesSync().buffer.asFloat32List(),
          frontFacing: map.frontal,
          expected: map.expected,
          windowSkin: map.windowSkin!,
          coreCoverage: map.coreCoverage!,
          eyeSupport: map.eyeSupport,
          photo: (
            rgb: file('rgb').readAsBytesSync(),
            zones: map.zones,
            areas: map.areas,
            light: quality.first,
            focus: quality.last,
          ),
          detail: (
            parts: map.parts,
            width: width,
            height: data['source'][1] as int,
            gray: file('gray').readAsBytesSync(),
            eyeSpan: map.eyeSpan * width / size.width,
          ),
        ));
        final patterns = <String, int>{};
        for (final kind in const [
          PatternKind.spot,
          PatternKind.pore,
          PatternKind.pit,
          PatternKind.pigment,
          PatternKind.circle,
        ]) {
          final eligible = readings.values.where(
            (r) => r.available(kind),
          );
          if (eligible.isEmpty) continue;
          final found = eligible.any((r) => r.marks.any((m) => m.kind == kind));
          patterns[kind.name] = found ? 1 : 0;
        }
        file('output').writeAsStringSync(
          jsonEncode({
            'regions': readings.length,
            if (Platform.environment['RETEST'] == '1')
              'audit': {
                for (final entry in readings.entries)
                  entry.key.name: {
                    'strong': entry.value.strong,
                    'coverage': entry.value.coverage,
                    'spot': [
                      for (final m in entry.value.marks)
                        if (m.kind == PatternKind.spot)
                          [
                            m.bounds.left,
                            m.bounds.top,
                            m.bounds.width,
                            m.bounds.height,
                          ],
                    ],
                  },
              },
            'patterns': patterns,
            'eye_limits': eyeLimitations(map, readings),
            'boxes': [
              for (final r in readings.values)
                for (final m in r.combined)
                  [
                    m.bounds.left,
                    m.bounds.top,
                    m.bounds.width,
                    m.bounds.height,
                  ],
            ],
          }),
        );
      }
    },
    timeout: const Timeout(Duration(minutes: 10)),
  );
}
