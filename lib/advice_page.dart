import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Uint8List;
import 'package:http/http.dart' as http;

import 'advice.dart';
import 'aimony.dart';
import 'care.dart';
import 'elements.dart';
import 'history.dart';
import 'models.dart';
import 'main.dart' show showStepDetails;

class AdvicePage extends StatefulWidget {
  const AdvicePage({
    this.analysis,
    this.livePhoto = false,
    this.preview,
    this.answers,
    super.key,
  });
  final Analysis? analysis;
  final bool livePhoto;
  final Uint8List? preview;
  final Map<int, String>? answers;

  @override
  State<AdvicePage> createState() => _AdvicePageState();
}

class _AdvicePageState extends State<AdvicePage> {
  final care = Care.shared;
  final entries = <Analysis>[];
  final photos = <String, ImageProvider>{};
  Analysis? analysis;
  final basicAnswers = <int, String>{};
  String? basicId;
  bool loading = true;
  bool saving = false;
  bool includePhoto = false;
  bool editing = false;
  String? error;
  http.Client? request;
  Guide? get stored => care.guides[analysis?.id ?? basicId];
  bool get busy => request != null;
  bool get canSendPhoto => widget.livePhoto && analysis == widget.analysis;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (widget.analysis case final scan?) {
      entries.add(scan);
      if (widget.preview case final preview?)
        photos[scan.id] = MemoryImage(preview);
    }
    try {
      final history = await (await HistoryStore.open()).load();
      if (!mounted) return;
      for (final entry in history) {
        final scan = entry.analysis;
        if (scan == null) continue;
        if (scan.id != widget.analysis?.id) entries.add(scan);
        if (entry.photo case final file?)
          photos.putIfAbsent(scan.id, () => FileImage(file));
      }
    } catch (_) {
      if (entries.isEmpty) error = 'تاریخچه باز نشد.';
    }
    if (!mounted) return;
    setState(() {
      analysis =
          widget.analysis ??
          entries.where((scan) => scan.id == care.resume.guideId).firstOrNull ??
          entries.where((scan) => scan.id == care.active).firstOrNull ??
          entries.firstOrNull;
      loading = false;
    });
  }

  @override
  void dispose() {
    request?.close();
    super.dispose();
  }

  void select(int index) {
    setState(() {
      analysis = entries[index];
      includePhoto = false;
      error = null;
      editing = false;
    });
    care.resume.guideId = analysis!.id;
    care.resume.checkpoint();
  }

  void cancel() {
    request?.close();
    setState(() => request = null);
  }

  Widget archives() {
    final other = care.guides.keys.where(
      (id) => id != basicId && !entries.any((a) => a.id == id),
    );
    if (other.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        for (final id in other)
          ExpansionTile(
            key: ValueKey(id),
            initiallyExpanded: id == care.active && widget.analysis == null,
            title: Text(
              'برنامه‌ی ${moment(DateTime.fromMicrosecondsSinceEpoch(int.parse(id)))}',
            ),
            subtitle: Text(
              id == care.active ? 'برنامه‌ی فعلی تقویم' : 'بدون ذخیره‌ی عکس',
            ),
            children: [
              _GuideCards(guide: care.guides[id]!),
              TextButton(
                onPressed: () async {
                  final yes = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('این برنامه حذف شود؟'),
                      content: const Text(
                        'با حذف برنامه‌ی فعال، تقویم به روتین اولیه بازمی‌گردد.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('برگشت'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('حذف'),
                        ),
                      ],
                    ),
                  );
                  if (yes != true || !mounted) return;
                  try {
                    await care.removeGuide(id);
                  } catch (_) {
                    error = 'ذخیره نشد.';
                  }
                  if (mounted) setState(() {});
                },
                child: const Text('حذف برنامه'),
              ),
            ],
          ),
      ],
    );
  }

  Future<void> run() async {
    final target = analysis;
    if (busy || (target == null && basicAnswers.isEmpty)) return;
    final id = target?.id ?? DateTime.now().microsecondsSinceEpoch.toString();
    final sendPhoto = includePhoto && canSendPhoto;
    final client = http.Client();
    setState(() {
      request = client;
      error = null;
    });
    bool current() => mounted && request == client;
    try {
      Uint8List? photo;
      if (sendPhoto) {
        photo = await bridge.invokeMethod<Uint8List>('originalPhoto');
        if (photo == null)
          throw const ProviderError('عکس در دسترس نیست. بدون عکس ادامه دهید.');
      }
      if (!current()) return;
      final answers = target == null
          ? basicAnswers
          : target == widget.analysis && widget.answers != null
          ? widget.answers!
          : care.resume.answers(target.id);
      final guide = await GuideService(client)
          .generate(prompt(target, answers), photo: photo)
          .timeout(const Duration(seconds: 90));
      if (!current()) return;
      setState(() => saving = true);
      await care.install(id, guide);
      if (target == null) basicId = id;
      if (current()) editing = false;
    } catch (e) {
      if (current()) {
        error = switch (e) {
          ProviderError() => e.message,
          TimeoutException() => 'زمان انتظار پایان یافت.',
          FormatException() ||
          TypeError() => 'پاسخ کامل نبود. دوباره امتحان کنید.',
          _ => saving ? 'برنامه ذخیره نشد.' : 'درخواست کامل نشد.',
        };
      }
    } finally {
      client.close();
      if (current())
        setState(() {
          request = null;
          saving = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final index = entries.indexWhere((scan) => scan == analysis);
    final guide = stored;
    final photo = photos[analysis?.id];
    final available = GuideService.supported(GuideService.deployedEndpoint);
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('راهنمای مراقبت'),
          automaticallyImplyLeading: !busy,
        ),
        body: SafeArea(
          child: loading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 26),
                  children: [
                    if (index >= 0 && !busy) ...[
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(CupertinoIcons.chevron_right),
                            tooltip: 'عکس قبلی',
                            onPressed: index > 0
                                ? () => select(index - 1)
                                : null,
                          ),
                          Expanded(
                            child: Text(
                              moment(analysis!.time),
                              textAlign: TextAlign.center,
                              style: hint,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(CupertinoIcons.chevron_left),
                            tooltip: 'عکس بعدی',
                            onPressed: index + 1 < entries.length
                                ? () => select(index + 1)
                                : null,
                          ),
                        ],
                      ),
                      if (photo != null)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(22),
                          child: Image(
                            image: ResizeImage(photo, width: 740),
                            height: 152,
                            fit: BoxFit.cover,
                            alignment: const Alignment(0, -.25),
                            errorBuilder: (_, _, _) => const SizedBox.shrink(),
                          ),
                        ),
                      gap,
                    ],
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(error!, style: hint),
                        ),
                      ),
                    if (busy)
                      panel([
                        Text(
                          saving ? 'در حال ذخیره' : 'در حال آماده‌سازی راهنما',
                          style: sub,
                        ),
                        gap,
                        const LinearProgressIndicator(),
                        if (!saving)
                          TextButton(
                            onPressed: cancel,
                            child: const Text('لغو'),
                          ),
                      ])
                    else if (guide != null && !editing) ...[
                      _GuideCards(
                        key: ValueKey(analysis?.id ?? basicId),
                        guide: guide,
                      ),
                      if (available)
                        TextButton(
                          onPressed: () => setState(() => editing = true),
                          child: const Text('ساخت برنامه‌ی تازه'),
                        ),
                    ] else if (index >= 0)
                      panel([
                        if (available) ...[
                          const Text(
                            'با تأیید شما نتیجه‌ی بررسی و پاسخ‌های انتخابی برای ساخت برنامه ارسال می‌شوند.',
                            style: hint,
                          ),
                          if (canSendPhoto)
                            SwitchListTile.adaptive(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('ارسال اصل عکس'),
                              subtitle: const Text(
                                'ممکن است اطلاعات مکان عکس هم ارسال شود.',
                                style: hint,
                              ),
                              value: includePhoto,
                              onChanged: (value) =>
                                  setState(() => includePhoto = value),
                            ),
                          gap,
                          FilledButton(
                            onPressed: run,
                            child: const Text('ساخت برنامه'),
                          ),
                        ] else
                          const Text(
                            'راهنمای آنلاین هنوز در دسترس نیست.',
                            style: hint,
                          ),
                        if (guide != null)
                          TextButton(
                            onPressed: () => setState(() => editing = false),
                            child: const Text('برنامه‌ی ذخیره‌شده'),
                          ),
                      ])
                    else ...[
                      panel([const ModelControl(guide: true)]),
                      gap,
                      if (available)
                        panel([
                          const Text('برنامه‌ی پایه بدون عکس', style: sub),
                          Questions(
                            basicAnswers,
                            onChange: () => setState(() {}),
                          ),
                          const Text(
                            'فقط پاسخ‌های انتخابی برای ساخت برنامه ارسال می‌شوند.',
                            style: hint,
                          ),
                          FilledButton(
                            onPressed: basicAnswers.isEmpty ? null : run,
                            child: const Text('ساخت برنامه‌ی پایه'),
                          ),
                        ])
                      else
                        const Text(
                          'برنامه‌ی روزانه در تقویم در دسترس است. ساخت برنامه‌ی آنلاین فعلاً فعال نیست.',
                          style: hint,
                        ),
                    ],
                    if (!busy) archives(),
                  ],
                ),
        ),
      ),
    );
  }
}

class _GuideCards extends StatefulWidget {
  const _GuideCards({required this.guide, super.key});
  final Guide guide;
  @override
  State<_GuideCards> createState() => _GuideCardsState();
}

class _GuideCardsState extends State<_GuideCards> {
  final controller = PageController();
  int index = 0;
  static const titles = ['خلاصه', 'محصولات', 'برنامه'];
  void show(int page) {
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.jumpToPage(page);
    } else {
      controller.animateToPage(
        page,
        duration: motion(context, 270),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final guide = widget.guide;
    return Column(
      children: [
        Wrap(
          spacing: 4,
          children: [
            for (final (page, title) in titles.indexed)
              ChoiceChip(
                label: Text(title),
                selected: page == index,
                onSelected: (_) => show(page),
              ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 320,
          child: PageView(
            controller: controller,
            onPageChanged: (value) => setState(() => index = value),
            children:
                [
                      panel([
                        Text(fa(guide.summary), style: sub),
                        gap,
                        Text(fa(guide.why), style: hint),
                        const SizedBox(height: 8),
                        Text(fa(guide.caution), style: hint),
                      ]),
                      panel([
                        for (final product in guide.products.values)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(fa(product.name), style: sub),
                            subtitle: Text(fa(product.reason), style: hint),
                          ),
                      ]),
                      panel([
                        for (final step in guide.steps)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(fa(step.product), style: sub),
                            subtitle: Text(
                              '${times[step.period]} · ${clock(step.minute)}',
                              style: hint,
                            ),
                            trailing: const Icon(
                              CupertinoIcons.chevron_left,
                              size: 16,
                            ),
                            onTap: () => showStepDetails(context, step),
                          ),
                      ]),
                    ]
                    .map(
                      (card) =>
                          SingleChildScrollView(primary: false, child: card),
                    )
                    .toList(),
          ),
        ),
        Text('${fa(index + 1)} از ${fa(titles.length)}', style: hint),
      ],
    );
  }
}
