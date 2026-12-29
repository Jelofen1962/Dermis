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
import 'mirror.dart';

class AdvicePage extends StatefulWidget {
  const AdvicePage({
    this.analysis,
    this.onlinePhoto,
    this.anchors = const {},
    this.preview,
    this.answers,
    super.key,
  });
  final Analysis? analysis;
  final Uint8List? onlinePhoto;
  final Map<String, Offset> anchors;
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
  bool archived = false;
  Future<void> archive(String id, Guide guide) async {
    try {
      final store = await HistoryStore.open();
      await store.saveOnline(id, guide, widget.onlinePhoto!);
      archived = true;
    } catch (_) {
      error = 'برنامه آماده است. ذخیره در تاریخچه انجام نشد.';
    }
  }

  bool loading = true;
  bool saving = false;

  bool editing = false;
  String? error;
  http.Client? request;
  Guide? get stored => care.guides[analysis?.id ?? basicId];
  bool get busy => request != null;
  bool get online => widget.onlinePhoto != null;

  @override
  void initState() {
    super.initState();
    if (online) {
      loading = false;
    } else {
      load();
    }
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
              MirrorResult(guide: care.guides[id]!),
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
    if (busy || (target == null && !online && basicAnswers.isEmpty)) return;
    final id = target?.id ?? DateTime.now().microsecondsSinceEpoch.toString();
    final client = http.Client();
    setState(() {
      request = client;
      error = null;
    });
    bool current() => mounted && request == client;
    try {
      final answers = target == null
          ? basicAnswers
          : target == widget.analysis && widget.answers != null
          ? widget.answers!
          : care.resume.answers(target.id);
      final guide = await GuideService(client)
          .generate(
            prompt(target, answers, onlinePhoto: online),
            photo: widget.onlinePhoto,
          )
          .timeout(const Duration(seconds: 90));
      if (!current()) return;
      setState(() => saving = true);
      await care.install(id, guide);
      if (target == null) basicId = id;
      if (online) {
        archived = false;
        if (care.autoSave) await archive(id, guide);
      }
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
    final photo = online
        ? MemoryImage(widget.onlinePhoto!)
        : photos[analysis?.id];
    final result = guide != null && !editing;
    if (busy) {
      return PopScope(
        canPop: false,
        child: Scaffold(
          backgroundColor: paper,
          appBar: AppBar(
            title: const Text('بررسی پوست'),
            automaticallyImplyLeading: false,
          ),
          body: SafeArea(
            child: ScanWait(
              photo: photo,
              stage: saving
                  ? 'در حال ذخیره‌ی برنامه'
                  : online
                  ? 'در حال بررسی عکس و تنظیم روتین'
                  : 'در حال آماده‌سازی برنامه‌ی مراقبت',
              progress: saving ? 1 : null,
              cancel: saving ? null : cancel,
            ),
          ),
        ),
      );
    }

    return PopScope(
      canPop: !busy,
      child: Scaffold(
        backgroundColor: result ? paper : null,
        appBar: AppBar(
          title: Text(result ? 'نتیجه‌ی بررسی' : 'راهنمای مراقبت'),
          automaticallyImplyLeading: !busy,
        ),
        body: SafeArea(
          child: loading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  key: ValueKey((analysis?.id, basicId, result)),
                  padding: result
                      ? const EdgeInsets.only(bottom: 22)
                      : const EdgeInsets.fromLTRB(16, 10, 16, 26),
                  children: [
                    if (index >= 0 && (!result || entries.length > 1)) ...[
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
                      if (photo != null && !result)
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
                    if (result) ...[
                      MirrorResult(
                        key: ValueKey(analysis?.id ?? basicId),
                        guide: guide,
                        photo: photo,
                        online: online,
                        anchors: analysis == widget.analysis
                            ? widget.anchors
                            : const {},
                      ),
                      if (online && !archived)
                        TextButton(
                          onPressed: () async {
                            if (saving) return;
                            saving = true;
                            error = null;
                            await archive(basicId!, guide);
                            if (mounted) setState(() => saving = false);
                          },
                          child: const Text('ذخیره‌ی عکس و نتیجه در تاریخچه'),
                        ),
                      TextButton(
                        onPressed: () => setState(() => editing = true),
                        child: const Text('ساخت برنامه‌ی تازه'),
                      ),
                    ] else if (index >= 0)
                      panel([
                        const Text('بررسی نیمه‌آنلاین', style: sub),
                        const Text(
                          'فقط نتیجه‌ی اندازه‌گیری روی گوشی و پاسخ‌های انتخابی برای ساخت برنامه ارسال می‌شوند.',
                          style: hint,
                        ),
                        gap,
                        FilledButton(
                          onPressed: run,
                          child: const Text('ساخت برنامه'),
                        ),
                        if (guide != null)
                          TextButton(
                            onPressed: () => setState(() => editing = false),
                            child: const Text('برنامه‌ی ذخیره‌شده'),
                          ),
                      ])
                    else ...[
                      if (!online) panel([const ModelControl(guide: true)]),
                      if (online)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: Image.memory(
                            widget.onlinePhoto!,
                            height: 200,
                            fit: BoxFit.contain,
                          ),
                        ),
                      gap,
                      panel([
                        Text(
                          online
                              ? 'بررسی کاملاً آنلاین'
                              : 'برنامه‌ی پایه بدون عکس',
                          style: sub,
                        ),
                        Text(
                          online
                              ? 'نسخه‌ی کوچک‌شده‌ی عکس و پاسخ‌های انتخابی برای بررسی و ساخت برنامه به آیمونی ارسال می‌شوند.'
                              : 'فقط پاسخ‌های انتخابی برای ساخت برنامه ارسال می‌شوند.',
                          style: hint,
                        ),
                        gap,
                        FilledButton(
                          onPressed: !online && basicAnswers.isEmpty
                              ? null
                              : run,
                          child: Text(
                            online
                                ? 'ارسال عکس و ساخت برنامه'
                                : 'ساخت برنامه‌ی پایه',
                          ),
                        ),
                      ]),
                      gap,
                      Questions(basicAnswers, onChange: () => setState(() {})),
                    ],
                    if (!online) archives(),
                  ],
                ),
        ),
      ),
    );
  }
}

class ArchivedGuide extends StatelessWidget {
  const ArchivedGuide(this.entry, {super.key});
  final HistoryEntry entry;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: paper,
    appBar: AppBar(title: const Text('نتیجه‌ی بررسی آنلاین')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.only(bottom: 20),
        children: [
          MirrorResult(
            guide: entry.guide!,
            online: true,
            photo: entry.photo == null ? null : FileImage(entry.photo!),
          ),
          Text(moment(entry.time), style: hint, textAlign: TextAlign.center),
        ],
      ),
    ),
  );
}
