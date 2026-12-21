import 'care.dart' show moment, glass;
import 'labels.dart';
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
      if (saved == true) message = 'گزارش ذخیره شد.';
    } catch (error) {
      message = 'گزارش ذخیره نشد. محل دیگری برای ذخیره انتخاب کنید.';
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
    final theme = Theme.of(context);
    final text = theme.textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('نتیجه‌ی بررسی')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('بررسی ${moment(report.time)}'),
            const SizedBox(height: 12),
            Card(
              color: glass,
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('خلاصه‌ی عکس', style: text.titleLarge),
                    Text(labelFa(report.coverage)),
                    for (final item in report.summary.entries)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          '${labelFa(item.key)}   ${labelFa(item.value)}',
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'سهم ناحیه‌ها برابر است. نشانه‌ها ممکن است همپوشانی داشته باشند و معیاری برای سلامت نیستند.',
            ),
            const SizedBox(height: 16),

            FilledButton.icon(
              onPressed: saving ? null : save,
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: Text(saving ? 'در حال ذخیره' : 'ذخیره‌ی PDF'),
            ),
            const Text('گزارش فنی به انگلیسی و بدون عکس ذخیره می‌شود.'),
            const SizedBox(height: 24),
            Text('بررسی ناحیه‌ها', style: text.titleLarge),
            const Text('چپ و راست مطابق عکسه.'),
            for (final zone in Zone.values)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(labelFa(zone.label)),
                leading: CircleAvatar(radius: 7, backgroundColor: zone.color),
                subtitle: Text(
                  report.readings[zone]?.strong == true
                      ? 'وضوح خوب'
                      : 'وضوح محدود',
                ),
                children: [
                  for (final item in report.region(zone).entries)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(labelFa(item.key)),
                      subtitle: Text(labelFa(item.value)),
                    ),
                ],
              ),
            const SizedBox(height: 16),
            Text('الگوهای کلی عکس', style: text.titleLarge),
            for (final item in report.predictions.entries)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(labelFa(item.key)),
                subtitle: Text(labelFa(item.value)),
              ),
            const Text(
              'این اعداد میزان شباهت به الگوهای مدل را نشان می‌دهند و تشخیص پزشکی نیستند.',
            ),
          ],
        ),
      ),
    );
  }
}
