import 'care.dart' show fa, moment, panel, hint, lilac, Care;
import 'advice_page.dart';
import 'elements.dart' show motion;
import 'labels.dart';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'history.dart';
import 'regions.dart';

const _caution =
    'نور، فاصله و زاویه‌ی عکس‌ها را یکسان نگه دارید. تفاوت عکس‌ها یا نسخه‌ی برنامه می‌تواند بر نتیجه اثر بگذارد.';

String valueText(num? value) {
  if (value == null) return 'نامشخص';
  return value is int ? value.toString() : value.toStringAsFixed(2);
}

String changeText(num? before, num? after) {
  if (before == null || after == null) return 'نامشخص';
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
          label: Text(labelFa(area)),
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
  final resume = Care.shared.resume;
  @override
  void initState() {
    super.initState();
    final items = widget.entries.map((e) => e.analysis!);
    if (areasFor(items).contains(resume.chartArea)) area = resume.chartArea!;
    if (metricsFor(items, area).contains(resume.chartMetric))
      metric = resume.chartMetric;
  }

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
      appBar: AppBar(title: const Text('روند تغییرات')),
      body: SafeArea(
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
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
                      resume.chartArea = area;
                      resume.chartMetric = null;
                      resume.checkpoint();
                    });
                  }),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    key: ValueKey((area, key)),
                    value: key,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'انتخاب معیار',
                    ),
                    items: [
                      for (final name in metrics)
                        DropdownMenuItem(
                          value: name,
                          child: Text(labelFa(name)),
                        ),
                    ],
                    onChanged: (next) {
                      setState(() => metric = next);
                      resume.chartMetric = next;
                      resume.checkpoint();
                    },
                  ),
                  const SizedBox(height: 16),
                  panel([
                    Text(
                      'تغییر از اولین تا آخرین بررسی',
                      style: text.titleSmall,
                    ),
                    Text(
                      available.length < 2
                          ? 'دو بررسی لازم است'
                          : fa(changeText(available.first, available.last)),
                      style: text.headlineMedium,
                    ),
                    Text(
                      fa(
                        '${available.length} از ${entries.length} بررسی • از قدیم به جدید',
                      ),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  const Text(
                    'ستون‌ها از صفر شروع می‌شوند. تغییر درصدها برحسب واحد درصد است.',
                  ),
                  const Text(_caution, style: hint),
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
                    Text(fa(entry.name), style: text.titleSmall),
                  Wrap(
                    spacing: 12,
                    children: [
                      Text(moment(analysis.time)),
                      Text(fa(valueText(value)), style: text.titleMedium),
                    ],
                  ),
                  if (quality != null)
                    Text(labelFa(quality), style: text.bodySmall),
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
            height: 10,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const ColoredBox(color: Colors.white),
                  AnimatedPositionedDirectional(
                    duration: motion(context),
                    curve: Curves.easeOutCubic,
                    start: math.min(zero, end) * width,
                    width: (end - zero).abs() * width,
                    top: 2,
                    bottom: 2,
                    child: const ColoredBox(color: lilac),
                  ),
                  PositionedDirectional(
                    start: zero * (width - 1),
                    width: 1,
                    top: 0,
                    bottom: 0,
                    child: ColoredBox(color: colors.onSurface),
                  ),
                ],
              ),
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

  final resume = Care.shared.resume;
  @override
  void initState() {
    super.initState();
    if (areasFor(
      widget.entries.map((e) => e.analysis!),
    ).contains(resume.detailArea))
      area = resume.detailArea!;
  }

  Widget preview(File? file, String label) {
    if (file == null) {
      return const Center(child: Text('عکسی ذخیره نشده'));
    }
    return Image.file(
      file,
      cacheWidth:
          (MediaQuery.sizeOf(context).width *
                  MediaQuery.devicePixelRatioOf(context) *
                  2 /
                  widget.entries.length)
              .round()
              .clamp(480, 2048),
      semanticLabel: label,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => const Center(child: Text('عکس در دسترس نیست')),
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
      appBar: AppBar(title: Text(pair ? 'قبل و بعد' : 'بررسی قبلی')),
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
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: preview(entry.photo, entry.title),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            if (entries.any((e) => e.photo != null))
              const Text(
                'برای بزرگ‌نمایی از دو انگشت استفاده کنید و برای جابه‌جایی عکس را بکشید.',
              ),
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
                            entry == entries.first ? 'قبل' : 'بعد',
                            style: text.titleMedium,
                          ),
                        if (entry.name.isNotEmpty)
                          Text(fa(entry.name), style: text.titleSmall),
                        Text(moment(entry.analysis!.time)),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (!pair)
              FilledButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => AdvicePage(analysis: items.single),
                  ),
                ),
                icon: const Icon(Icons.auto_awesome_outlined),
                label: const Text('برنامه‌ی مراقبت این عکس'),
              ),
            const SizedBox(height: 12),
            const Text(_caution, style: hint),
            const SizedBox(height: 12),
            _Areas(areasFor(items), area, (next) {
              setState(() => area = next);
              resume.detailArea = next;
              resume.checkpoint();
            }),
            const SizedBox(height: 12),
            for (final a in items)
              Text(
                '${moment(a.time)} · ${labelFa(a.quality[area] ?? "ناحیه مشخص نیست")}',
              ),
            if (pair)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text('تغییر یعنی مقدار جدید منهای مقدار قبلی.'),
              ),
            for (final metric in metrics)
              measurement(metric, [
                for (final a in items) a.values[area]?[metric],
              ]),
            if (area == whole) ...[
              const Divider(height: 32),
              Text('الگوهای کلی عکس', style: text.titleMedium),
              for (final key in predictions) ...[
                const SizedBox(height: 12),
                Text(labelFa(key), style: text.titleSmall),
                for (final a in items)
                  Text(
                    '${moment(a.time)} · ${labelFa(a.predictions[key] ?? "Unavailable")}',
                  ),
              ],
              const SizedBox(height: 12),
              const Text('این مدل‌ها آزمایشی‌ان و برای تشخیص بیماری نیستن.'),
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
            Text(labelFa(label), style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 6),
            Wrap(
              spacing: 14,
              children: [
                if (pair) ...[
                  Text(fa('قبل ${valueText(values.first)}')),
                  Text(fa('بعد ${valueText(values.last)}')),
                  Text(fa('تغییر ${changeText(values.first, values.last)}')),
                ] else
                  Text(fa(valueText(values.single))),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
