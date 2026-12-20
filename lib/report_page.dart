import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'regions.dart';
import 'report.dart';
import 'report_pdf.dart';

class ReportPage extends StatefulWidget {
  const ReportPage(this.report, {super.key});

  final PhotoReport report;

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  bool saving = false;

  Future<void> save() async {
    if (saving) return;
    setState(() => saving = true);
    String? message;
    try {
      final manifest = await rootBundle.loadString('assets/manifest.json');
      final bytes = await createPdf(widget.report, manifest);
      if (!mounted) return;
      const channel = MethodChannel('dermis/photo');
      final saved = await channel.invokeMethod<bool>('saveReport', bytes);
      if (saved == true) message = 'Report saved.';
    } catch (error) {
      message = 'Could not save the report. Try another location.';
    } finally {
      if (mounted) setState(() => saving = false);
    }
    if (mounted && message != null) {
      final bar = SnackBar(content: Text(message));
      ScaffoldMessenger.of(context).showSnackBar(bar);
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = widget.report;
    final score = report.overall;
    final theme = Theme.of(context);
    final text = theme.textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Appearance report')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('Analyzed ${report.date} · Local time'),
            const SizedBox(height: 12),
            Card(
              color: theme.colorScheme.primaryContainer,
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Experimental photo consistency',
                      style: text.titleMedium,
                    ),
                    Text(report.scoreText(score), style: text.headlineLarge),
                    Text(report.coverage),
                    if (score != null)
                      for (final item in score.components.entries) ...[
                        const SizedBox(height: 14),
                        Text('${item.key}  ${percent(item.value)}'),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(
                          value: item.value,
                          semanticsLabel: item.key,
                        ),
                      ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'This index describes image uniformity. It is uncalibrated and cannot grade skin health.',
            ),
            const SizedBox(height: 16),
            Text(report.guidance),
            for (final note in report.observations) Text(note),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: saving ? null : save,
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: Text(saving ? 'Saving…' : 'Save PDF'),
            ),
            const Text(
              'Includes measurements and model results. Your photo stays out of the PDF. Choose a private location.',
            ),
            const SizedBox(height: 24),
            Text('Regional results', style: text.titleLarge),
            const Text('Left and right follow the photo.'),
            for (final zone in Zone.values)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(zone.label),
                leading: CircleAvatar(radius: 7, backgroundColor: zone.color),
                subtitle: Text(report.scoreText(report.scores[zone])),
                children: [
                  for (final item in report.region(zone).entries)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(item.key),
                      subtitle: Text(item.value),
                    ),
                ],
              ),
            const SizedBox(height: 16),
            Text('Whole-photo patterns', style: text.titleLarge),
            for (final item in report.predictions.entries)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(item.key),
                subtitle: Text(item.value),
              ),
            const Text(
              'Experimental model scores below 60% are inconclusive. The models do not contribute to the index. Pixel groups are visual markers only.',
            ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('How the index works'),
              children: [
                for (final note in methodNotes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(note),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
