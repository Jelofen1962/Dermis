import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'history.dart';
import 'regions.dart';

const _caution =
    'Check exposure, eye distance and pose before comparing. Older scans used different models and sampling rules. These changes describe photos and can reflect different sample quality or regions. They cannot establish changes in skin health.';

String valueText(num? value) {
  if (value == null) return 'Unavailable';
  return value is int ? value.toString() : value.toStringAsFixed(2);
}

String changeText(num? before, num? after) {
  if (before == null || after == null) return 'Unavailable';
  final delta = after - before;
  if (delta.abs() < .005) return '0';
  return '${delta > 0 ? "+" : ""}${valueText(delta)}';
}

List<String> areasFor(Iterable<Analysis> items) => [
  whole,
  for (final zone in Zone.values)
    if (items.any((a) => a.values.containsKey(zone.label))) zone.label,
];

List<String> metricsFor(Iterable<Analysis> items, String area) =>
    {for (final analysis in items) ...?analysis.values[area]?.keys}.toList();

class _Areas extends StatelessWidget {
  const _Areas(this.areas, this.selected, this.onSelect);

  final List<String> areas;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    children: [
      for (final area in areas)
        ChoiceChip(
          label: Text(area),
          selected: area == selected,
          onSelected: (_) => onSelect(area),
        ),
    ],
  );
}

class ProgressPage extends StatefulWidget {
  const ProgressPage(this.entries, {super.key});

  final List<HistoryEntry> entries;

  @override
  State<ProgressPage> createState() => _ProgressPageState();
}

class _ProgressPageState extends State<ProgressPage> {
  String area = whole;
  String? metric;

  @override
  Widget build(BuildContext context) {
    final entries = widget.entries.reversed.toList();
    final items = entries.map((e) => e.analysis!);
    final metrics = metricsFor(items, area);
    final initial = metrics.contains('Model spot candidates')
        ? 'Model spot candidates'
        : metrics.first;
    final key = metric ?? initial;
    final values = [for (final a in items) a.values[area]?[key]];
    final available = values.whereType<num>().toList();
    final low = available.fold<num>(0, math.min);
    final high = available.fold<num>(0, math.max);
    final range = math.max(1.0, high - low);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Progress')),
      body: SafeArea(
        child: ListView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: entries.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Areas(areasFor(items), area, (next) {
                    setState(() {
                      area = next;
                      metric = null;
                    });
                  }),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    key: ValueKey((area, key)),
                    value: key,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Measurement',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final name in metrics)
                        DropdownMenuItem(value: name, child: Text(name)),
                    ],
                    onChanged: (next) => setState(() => metric = next),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Change from first to last available measurement',
                    style: text.titleSmall,
                  ),
                  Text(
                    available.length < 2
                        ? 'Needs two measurements'
                        : changeText(available.first, available.last),
                    style: text.headlineMedium,
                  ),
                  Text(
                    '${available.length} of ${entries.length} analyses · Oldest first',
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Percentage changes are in percentage points. Bars share a zero baseline.',
                  ),
                  const Text(_caution),
                  const Divider(height: 32),
                ],
              );
            }
            final entry = entries[index - 1];
            final analysis = entry.analysis!;
            final value = values[index - 1];
            final quality = analysis.quality[area];
            return Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (entry.name.isNotEmpty)
                    Text(entry.name, style: text.titleSmall),
                  Wrap(
                    spacing: 12,
                    children: [
                      Text(analysis.date),
                      Text(valueText(value), style: text.titleMedium),
                    ],
                  ),
                  if (quality != null) Text(quality, style: text.bodySmall),
                  if (value != null)
                    _Bar((0 - low) / range, (value - low) / range),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar(this.zero, this.end);

  final double zero;
  final double end;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: LayoutBuilder(
        builder: (_, box) {
          final width = box.maxWidth;
          return SizedBox(
            height: 14,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: colors.surfaceContainerHighest),
                Positioned(
                  left: math.min(zero, end) * width,
                  width: (end - zero).abs() * width,
                  top: 2,
                  bottom: 2,
                  child: ColoredBox(color: colors.primary),
                ),
                Positioned(
                  left: zero * (width - 1),
                  width: 1,
                  top: 0,
                  bottom: 0,
                  child: ColoredBox(color: colors.onSurface),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class AnalysisPage extends StatefulWidget {
  const AnalysisPage(this.entries, {super.key});

  final List<HistoryEntry> entries;

  @override
  State<AnalysisPage> createState() => _AnalysisPageState();
}

class _AnalysisPageState extends State<AnalysisPage> {
  String area = whole;

  Widget preview(File? file, String label) {
    if (file == null) {
      return const Center(child: Text('No saved photo'));
    }
    return Image.file(
      file,
      semanticLabel: label,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => const Center(child: Text('Photo unavailable')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final entries = widget.entries;
    final items = entries.map((e) => e.analysis!).toList();
    final pair = items.length == 2;
    final text = Theme.of(context).textTheme;
    final metrics = metricsFor(items, area);
    final predictions = {for (final a in items) ...a.predictions.keys};
    return Scaffold(
      appBar: AppBar(title: Text(pair ? 'Before and after' : 'Saved analysis')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (entries.any((e) => e.photo != null))
              InteractiveViewer(
                maxScale: 5,
                child: AspectRatio(
                  aspectRatio: pair ? 1.4 : 1,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final entry in entries)
                        Expanded(child: preview(entry.photo, entry.title)),
                    ],
                  ),
                ),
              ),
            if (entries.any((e) => e.photo != null))
              const Text('Pinch to zoom. Drag to pan.'),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final entry in entries)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (pair)
                          Text(
                            entry == entries.first ? 'Before' : 'After',
                            style: text.titleMedium,
                          ),
                        if (entry.name.isNotEmpty)
                          Text(entry.name, style: text.titleSmall),
                        Text(entry.analysis!.date),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(_caution),
            const SizedBox(height: 12),
            _Areas(
              areasFor(items),
              area,
              (next) => setState(() => area = next),
            ),
            const SizedBox(height: 12),
            for (final a in items)
              Text('${a.date} · ${a.quality[area] ?? "Region unavailable"}'),
            if (pair)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text(
                  'Change is after minus before. Percentages change in percentage points.',
                ),
              ),
            for (final metric in metrics)
              measurement(metric, [
                for (final a in items) a.values[area]?[metric],
              ]),
            if (area == whole) ...[
              const Divider(height: 32),
              Text('Whole-photo patterns', style: text.titleMedium),
              for (final key in predictions) ...[
                const SizedBox(height: 12),
                Text(key, style: text.titleSmall),
                for (final a in items)
                  Text('${a.date} · ${a.predictions[key] ?? "Unavailable"}'),
              ],
              const SizedBox(height: 12),
              const Text(
                'Experimental model scores describe image patterns. They are uncalibrated and cannot diagnose a condition.',
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget measurement(String label, List<num?> values) {
    final pair = values.length == 2;
    return Card(
      margin: const EdgeInsets.only(top: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 6),
            Wrap(
              spacing: 14,
              children: [
                if (pair) ...[
                  Text('Before ${valueText(values.first)}'),
                  Text('After ${valueText(values.last)}'),
                  Text('Change ${changeText(values.first, values.last)}'),
                ] else
                  Text(valueText(values.single)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
