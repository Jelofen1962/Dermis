import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'advice.dart';
import 'advice_page.dart';
import 'aimony.dart';
import 'care.dart';
import 'elements.dart' show motion;
import 'history.dart';
import 'mirror.dart';
import 'progress_page.dart';

Widget scanPhoto(HistoryEntry entry, int width) {
  final fallback = Center(
    child: Icon(Icons.document_scanner_outlined, color: quiet, size: 30),
  );
  return entry.photo == null
      ? fallback
      : Image.file(
          entry.photo!,
          cacheWidth: width,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => fallback,
        );
}

// Aimony accepts one image. Keep the original aspect ratios and RTL order.
Future<Uint8List?> comparisonImage(List<HistoryEntry> pair) async {
  if (pair.every((e) => e.photo == null)) return null;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawColor(const Color(0xff353437), BlendMode.src);
  ui.Picture? picture;
  try {
    for (final (index, e) in pair.indexed) {
      final file = e.photo;
      if (file == null) continue;
      final codec = await ui.instantiateImageCodecWithSize(
        await ui.ImmutableBuffer.fromUint8List(await file.readAsBytes()),
        getTargetSize: (w, h) => w * 800 >= h * 640
            ? ui.TargetImageSize(width: 640)
            : ui.TargetImageSize(height: 800),
      );
      try {
        final image = (await codec.getNextFrame()).image;
        try {
          canvas.drawImage(
            image,
            Offset(
              (1 - index) * 640 + (640 - image.width) / 2,
              (800 - image.height) / 2,
            ),
            Paint(),
          );
        } finally {
          image.dispose();
        }
      } finally {
        codec.dispose();
      }
    }
    picture = recorder.endRecording();
    final output = await picture.toImage(1280, 800);
    try {
      final data = (await output.toByteData(format: ui.ImageByteFormat.png))!;
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      output.dispose();
    }
  } finally {
    (picture ?? recorder.endRecording()).dispose();
  }
}

class ComparisonPage extends StatefulWidget {
  const ComparisonPage(this.pair, {super.key});
  final List<HistoryEntry> pair;
  @override
  State<ComparisonPage> createState() => _ComparisonPageState();
}

class _ComparisonPageState extends State<ComparisonPage> {
  http.Client? client;
  Comparison? result;
  String? error, expanded, planId;

  @override
  void dispose() {
    client?.close();
    super.dispose();
  }

  void showPlan() {
    final id = planId!;
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('برنامه‌ی تازه')),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                MirrorResult(guide: Care.shared.guides[id]!, guideId: id),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> request() async {
    if (client != null) return;
    if (planId != null) {
      showPlan();
      return;
    }
    final previous = result;
    final data = previous != null
        ? 'جمع‌بندی و تغییرات این مقایسه'
        : widget.pair.any((e) => e.photo != null)
        ? 'دو نتیجه‌ی انتخابی و عکس‌های موجود'
        : 'دو نتیجه‌ی انتخابی';
    if (!await confirmUpload(
          context,
          false,
          message:
              'با پذیرش این شرایط، $data را برای هوش مصنوعی درمیس می‌فرستم.',
        ) ||
        !mounted)
      return;
    final current = http.Client();
    setState(() {
      client = current;
      error = null;
    });
    final service = GuideService(current);
    const limit = Duration(seconds: 100);
    bool active() => mounted && identical(client, current);
    try {
      if (previous == null) {
        final prompt = comparisonPrompt(widget.pair);
        final photo = await comparisonImage(widget.pair);
        if (!active()) return;
        final comparison = await service
            .compare(prompt, photo: photo)
            .timeout(limit);
        if (active()) setState(() => result = comparison);
      } else {
        final plan = await service.generate(previous.planPrompt).timeout(limit);
        if (!active()) return;
        final id = DateTime.now().microsecondsSinceEpoch.toString();
        await Care.shared.previewGuide(id, plan);
        if (!active()) return;
        planId = id;
        showPlan();
      }
    } catch (e) {
      if (active())
        setState(
          () => error = e is ProviderError
              ? e.message
              : 'نتیجه آماده نشد. دوباره تلاش کنید.',
        );
    } finally {
      current.close();
      if (active()) setState(() => client = null);
    }
  }

  Widget portrait(HistoryEntry entry, String label) => Expanded(
    child: Column(
      children: [
        AspectRatio(
          aspectRatio: .87,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: lilac, child: scanPhoto(entry, 540)),
                PositionedDirectional(
                  start: 10,
                  bottom: 10,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: glass,
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      child: Text(label, style: hint),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          moment(entry.time),
          textAlign: TextAlign.center,
          style: hint.copyWith(fontSize: 12),
        ),
      ],
    ),
  );

  Widget metric(String key, Comparison comparison) {
    final item = comparison.rows[key]!;
    final (label, color) = switch (item.trend) {
      Trend.improved => ('بهبود', Color(night ? 0xff85dfbd : 0xff126547)),
      Trend.worse => ('افت', Color(night ? 0xffffaaa9 : 0xffab3143)),
      Trend.unchanged => ('ثابت', heading),
      Trend.uncertain => ('نامشخص', quiet),
    };
    final open = expanded == key;
    return InkWell(
      onTap: () => setState(() => expanded = open ? null : key),
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  flex: 4,
                  child: Text(Comparison.labels[key]!, style: hint),
                ),
                Expanded(
                  flex: 3,
                  child: CustomPaint(
                    size: const Size.fromHeight(28),
                    painter: _Slope(item.trend, color),
                  ),
                ),
                Expanded(
                  flex: 4,
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Container(
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: .09),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      child: Text(
                        label,
                        style: hint.copyWith(color: color, fontSize: 13),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            AnimatedSize(
              duration: motion(context),
              child: open
                  ? Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        fa(item.note),
                        style: hint.copyWith(color: quiet),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pair = widget.pair;
    final comparison = result;
    return Scaffold(
      appBar: AppBar(title: const Text('قبل و بعد')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                portrait(pair.first, 'قبل'),
                const SizedBox(width: 10),
                portrait(pair.last, 'بعد'),
              ],
            ),
            gap,
            if (comparison != null) ...[
              panel([
                Text(fa(comparison.summary), style: sub),
                gap,
                for (final key in Comparison.labels.keys)
                  metric(key, comparison),
                const SizedBox(height: 8),
                Text(
                  'برای دیدن توضیح، روی هر ردیف بزنید.',
                  style: hint.copyWith(color: quiet, fontSize: 12),
                ),
              ]),
              gap,
            ] else if (client == null) ...[
              Text(
                'رنگ، بافت، سرخی و لکه‌ها را کنار هم ببینید. تفاوت نور و زاویه می‌تواند روی نتیجه اثر بگذارد.',
                style: hint.copyWith(color: quiet),
              ),
              gap,
            ],
            if (error != null) Text(error!, style: hint),
            if (client != null) ...[
              Text(
                comparison == null
                    ? 'در حال بررسی تغییرات…'
                    : 'در حال تنظیم برنامه…',
                style: sub,
              ),
              gap,
              LinearProgressIndicator(
                borderRadius: BorderRadius.circular(8),
                color: violet,
                backgroundColor: card,
              ),
              TextButton(
                onPressed: () {
                  client?.close();
                  setState(() => client = null);
                },
                child: const Text('لغو'),
              ),
            ] else
              FilledButton.icon(
                onPressed: request,
                icon: Icon(
                  comparison == null
                      ? Icons.auto_awesome_outlined
                      : Icons.calendar_today_outlined,
                  size: 19,
                ),
                label: Text(
                  comparison == null
                      ? 'مقایسه با هوش مصنوعی'
                      : planId == null
                      ? 'دریافت برنامه‌ی تازه'
                      : 'مشاهده‌ی برنامه‌ی تازه',
                ),
              ),
            if (pair.every((e) => e.analysis != null))
              TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => AnalysisPage(pair)),
                ),
                child: const Text('جزئیات اندازه‌گیری‌ها'),
              ),
          ],
        ),
      ),
    );
  }
}

class _Slope extends CustomPainter {
  const _Slope(this.trend, this.color);
  final Trend trend;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final y = size.height / 2;
    if (trend == Trend.uncertain) {
      for (int i = -1; i <= 1; i++) {
        canvas.drawCircle(Offset(size.width / 2 + i * 8, y), 1.6, paint);
      }
      return;
    }
    final delta = trend == Trend.improved
        ? 8
        : trend == Trend.worse
        ? -8
        : 0;
    final before = Offset(size.width - 6, y + delta);
    final after = Offset(6, y - delta);
    canvas.drawLine(before, after, paint);
    canvas.drawCircle(after, 4, paint);
    canvas.drawCircle(before, 3, paint..style = PaintingStyle.stroke);
  }

  @override
  bool shouldRepaint(_Slope old) => trend != old.trend || color != old.color;
}
