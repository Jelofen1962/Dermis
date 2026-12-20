import 'dart:math' as math;

import 'package:flutter/material.dart';

String patternResult(List<double> logits, List<String> labels) {
  if (logits.length != labels.length ||
      logits.isEmpty ||
      logits.any((v) => !v.isFinite)) {
    return 'Unavailable';
  }
  final best = logits.reduce(math.max);
  final total = logits.fold<double>(0, (v, x) => v + math.exp(x - best));
  final score = 1 / total;
  if (score < .6) return 'Inconclusive';
  return '${labels[logits.indexOf(best)]} · ${(score * 100).round()}%';
}

Map<String, String> patternSummary(Map<String, List<double>> outputs) => {
  'Blemish pattern': patternResult(outputs['acne'] ?? [], const [
    'Fewest visible spots',
    'Occasional spots',
    'Some spots',
    'More spots',
    'Most visible spots',
  ]),
  'Wrinkle pattern': patternResult(outputs['wrinkles'] ?? [], const [
    'Less like the wrinkle class',
    'More like the wrinkle class',
  ]),
};

class ClassifierPanel extends StatelessWidget {
  const ClassifierPanel(this.outputs, {super.key});

  final Map<String, List<double>> outputs;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Divider(height: 32),
      Text(
        'Whole photo · Experimental',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 8),
      const Text(
        'These model scores describe patterns in the whole photo. They do not diagnose acne, measure severity or explain the circles.',
      ),
      for (final entry in patternSummary(outputs).entries)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(entry.key),
          subtitle: Text(entry.value),
        ),
      const Text(
        'A percentage is the top model score, not a probability of a condition. Scores below 60% are inconclusive. Lighting, makeup and camera settings can change results.',
      ),
    ],
  );
}
