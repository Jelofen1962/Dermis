import 'appearance.dart';
import 'classifiers.dart';
import 'patterns.dart';
import 'regions.dart';

const detailNote =
    'Experimental patterns only. Dots and pits cannot confirm pores or acne scars. Shadows and makeup can mimic pigmentation and dark circles.';

const methodNotes = [
  detailNote,
  'Tone consistency is the share of samples within 6 L* of nearby skin. Low red contrast counts samples at most 6 a* above nearby skin. Texture regularity counts uniform local binary patterns.',
  'Combined candidates count each model box once plus unmatched red and dark groups above the size floor. Do not add the source counts. Positive under-eye darkness means darker than the cheek.',
  'Strong samples need 35% window coverage, 70% coverage of the landmark core, under 35% shadow, at least 80% usable parsed skin, 100 complete neighborhoods and local comparisons, focus of 100 or more and brightness from 65 to 195. Sample quality is a heuristic, not a probability.',
  'Lighting, focus, makeup, compression and camera processing affect these uncalibrated results. Compare areas within this photo only. No diagnosis or pore measurement is provided.',
];

String number(double v) => v.toStringAsFixed(1);
String percent(double v) => '${number(v * 100)}%';

class Consistency {
  const Consistency(this.tone, this.red, this.texture);

  final double tone;
  final double red;
  final double texture;

  double get index => (tone + red + texture) / 3;

  Map<String, double> get components => {
    'Tone consistency': tone,
    'Low red contrast': red,
    'Texture regularity': texture,
  };

  static Consistency? forRegion(Reading r) {
    if (!r.strong || !r.texture.isFinite || r.texture < 0 || r.texture > 1) {
      return null;
    }
    var n = 0;
    var even = 0;
    var lowRed = 0;
    for (final p in r.pixels) {
      final tone = p.tone;
      final red = p.redness;
      if (tone == null || red == null || !tone.isFinite || !red.isFinite) {
        continue;
      }
      n++;
      if (tone <= 6) even++;
      if (red <= 6) lowRed++;
    }
    if (n < 100) return null;
    return Consistency(even / n, lowRed / n, 1 - r.texture);
  }

  static Consistency? overall(Iterable<Consistency> regions) {
    if (regions.length < 3) return null;
    double average(double Function(Consistency) select) =>
        regions.fold<double>(0, (v, r) => v + select(r)) / regions.length;
    return Consistency(
      average((s) => s.tone),
      average((s) => s.red),
      average((s) => s.texture),
    );
  }
}

class PhotoReport {
  PhotoReport(
    this.time,
    this.readings,
    this.guidance,
    this.outputs, {
    this.scan = const {},
  }) {
    for (final entry in readings.entries) {
      final score = Consistency.forRegion(entry.value);
      if (score != null) scores[entry.key] = score;
    }
    overall = Consistency.overall(scores.values);
  }

  final Map<String, Object?> scan;
  final DateTime time;
  final Map<Zone, Reading> readings;
  final String guidance;
  final Map<String, List<double>> outputs;
  final scores = <Zone, Consistency>{};
  late final Consistency? overall;

  String get date => time.toLocal().toString().substring(0, 16);

  bool get colorLimited => unevenLight(readings);

  String get coverage =>
      '${readings.length} of 5 measured  /  ${scores.length} with strong samples';

  Map<String, String> get summary {
    final values = readings.values;
    String mean(double Function(Reading) value) =>
        number(values.map(value).reduce((a, b) => a + b) / values.length);
    final pigment = values
        .map((r) => r.details.pigment)
        .whereType<double>()
        .toList();
    return {
      'Combined candidates': values.expand((r) => r.combined).length.toString(),
      'Color comparison': colorLimited
          ? 'Limited by uneven lighting'
          : readings[Zone.left] == null || readings[Zone.right] == null
          ? 'Missing cheek reference'
          : 'Within this photo only',
      'Model spot candidates': values.any((r) => r.detectorAvailable)
          ? values
                .expand((r) => r.marks)
                .where((m) => m.kind == PatternKind.spot)
                .length
                .toString()
          : 'Unavailable',
      'Red and dark groups per 10k usable pixels': mean((r) => r.density),
      'Local tone variation (L*)': mean((r) => r.variation),
      'Pigmentation-like area': pigment.isEmpty
          ? 'Withheld'
          : percent(pigment.reduce((a, b) => a + b) / pigment.length),
      'Surface contrast (L*)': mean((r) => r.roughness),
      'Usable parsed skin': '${mean((r) => 100 * r.coverage)}%',
    };
  }

  Map<String, String> get predictions => readings.length < 3
      ? {'Whole-photo patterns': 'Requires three measured regions'}
      : patternSummary(outputs);

  List<String> get observations {
    final lines = <String>[];
    if (overall == null) {
      lines.add('Retake in even light and hold the camera steady.');
    }
    final left = readings[Zone.left];
    final right = readings[Zone.right];
    if (left != null && right != null) {
      final difference = number(distance(left.color, right.color));
      lines.add('Cheek color difference is $difference CIE76 units.');
    }
    return lines;
  }

  Map<String, String> region(Zone zone) {
    final r = readings[zone];
    if (r == null) return {'Status': 'Insufficient usable skin'};
    final score = scores[zone];
    final c = r.color;
    final eye = r.details.eye;
    final pigment = r.details.pigment;
    final marks = [
      for (final kind in PatternKind.values)
        if (r.available(kind))
          '${kind.label} ${r.marks.where((mark) => mark.kind == kind).length}',
    ];
    return {
      'Usable / parsed skin': percent(r.coverage),
      if (r.windowRatio != null) 'Skin / window': percent(r.windowRatio!),
      if (r.coreRatio != null) 'Skin / landmark core': percent(r.coreRatio!),
      'Sampling quality': r.strong ? 'Strong' : 'Limited',
      if (score != null)
        'Tone / low red / texture':
            '${percent(score.tone)} / ${percent(score.red)} / ${percent(score.texture)}',
      'Red and dark groups per 10k': number(r.density),
      'Color L* / a* / b*': '${number(c.l)} / ${number(c.a)} / ${number(c.b)}',
      'Spread / tone variation':
          '${number(r.spread)} / ${number(r.variation)} L*',
      'Dark / shine / shadow':
          '${percent(r.dark)} / ${percent(r.shine)} / ${percent(r.shadow)}',
      'Irregularity / roughness':
          '${percent(r.texture)} / ${number(r.roughness)} L*',
      'Candidate layers': marks.join(', '),
      'Small groups excluded': r.rejected.length.toString(),
      if (!r.details.fine) 'Pore-like dots / pits': 'Unavailable',
      'Pigmentation-like area': pigment == null
          ? 'Unavailable'
          : percent(pigment),
      if (zone == Zone.left || zone == Zone.right) ...{
        'Under-eye darkness': eye == null
            ? 'Unavailable'
            : '${number(eye.darkness)} L* (cheek minus under-eye)',
        if (eye != null) ...{
          'Dark under-eye area': percent(eye.fraction),
          'Under-eye roughness': '${number(eye.texture)} L*',
        },
      },
    };
  }
}
