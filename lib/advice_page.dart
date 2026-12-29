import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Uint8List;
import 'package:http/http.dart' as http;

import 'advice.dart';
import 'aimony.dart';
import 'care.dart';
import 'elements.dart' show Questions;
import 'history.dart';
import 'main.dart' show skinMetrics;
import 'mirror.dart';

class AdvicePage extends StatefulWidget {
  const AdvicePage({
    this.analysis,
    this.onSmart,
    this.onReady,
    this.onlinePhoto,
    this.anchors = const {},
    this.preview,
    this.answers,
    super.key,
  });
  final VoidCallback? onSmart;
  final void Function(String, Guide)? onReady;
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
  final drafts = <String, Map<int, String>>{};
  Map<int, String> responses(Analysis scan) => drafts.putIfAbsent(
    scan.id,
    () => scan == widget.analysis && widget.answers != null
        ? widget.answers!
        : care.resume.answers(scan.id),
  );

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
  bool interpreting = false;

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
        if (scan == null) {
          if (entry.photo case final file?)
            photos[entry.time.microsecondsSinceEpoch.toString()] = FileImage(
              file,
            );
          continue;
        }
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
              id == care.active
                  ? 'برنامه‌ی فعلی تقویم'
                  : photos.containsKey(id)
                  ? 'آنلاین'
                  : 'بدون ذخیره‌ی عکس',
            ),
            children: [
              MirrorResult(
                guide: care.guides[id]!,
                guideId: id,
                photo: photos[id],
                online: photos.containsKey(id),
              ),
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
    if (busy || (target == null && !online)) return;
    final photo = photos[target?.id];
    if (!await confirmUpload(context, online) ||
        !mounted ||
        target != analysis ||
        busy)
      return;
    final id = target?.id ?? DateTime.now().microsecondsSinceEpoch.toString();
    final client = http.Client();
    setState(() {
      request = client;
      interpreting = false;
      error = null;
    });
    bool current() => mounted && request == client;
    try {
      final answers = target == null ? <int, String>{} : responses(target);
      Uint8List? image = widget.onlinePhoto;
      if (!online) {
        final bytes = switch (photo) {
          MemoryImage() => photo.bytes,
          FileImage() => await photo.file.readAsBytes(),
          _ => throw const ProviderError(
            'عکس این بررسی در دسترس نیست. دوباره عکس بگیرید.',
          ),
        };
        if (!current()) return;
        image = await bridge.invokeMethod<Uint8List>('guidePhoto', bytes);
      }
      if (!current()) return;
      if (image == null || image.isEmpty)
        throw const ProviderError('عکس باز نشد.');
      setState(() => interpreting = true);
      final guide = await GuideService(client)
          .generate(prompt(target, answers, onlinePhoto: online), photo: image)
          .timeout(const Duration(seconds: 90));
      if (!current()) return;
      setState(() => saving = true);
      await care.previewGuide(id, guide);
      if (target == null) basicId = id;
      if (online) {
        widget.onReady?.call(id, guide);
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
          appBar: AppBar(
            title: const Text('بررسی پوست'),
            automaticallyImplyLeading: false,
          ),
          body: SafeArea(
            child: ScanWait(
              photo: photo,
              ai: true,
              phase: saving
                  ? 2
                  : interpreting
                  ? 1
                  : 0,
              stage: saving
                  ? 'در حال ذخیره‌ی برنامه'
                  : interpreting
                  ? 'تفسیر عکس و تنظیم روتین'
                  : online
                  ? 'آماده‌سازی عکس'
                  : 'آماده‌سازی عکس و اندازه‌گیری‌ها',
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
        appBar: result && photo != null
            ? null
            : AppBar(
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
                        guideId: analysis?.id ?? basicId,
                        photo: photo,
                        online: online,
                        date: analysis?.time,
                        onSmart: widget.onSmart,
                        onLayers:
                            analysis == widget.analysis &&
                                widget.preview != null
                            ? () => Navigator.pop(context)
                            : null,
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
                    ] else if (photo != null) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(28),
                        child: Image(
                          image: ResizeImage.resizeIfNeeded(820, null, photo),
                          height: MediaQuery.sizeOf(context).height * .35,
                          fit: BoxFit.cover,
                          alignment: const Alignment(0, -.24),
                          errorBuilder: (_, _, _) =>
                              const Center(child: Text('عکس باز نشد')),
                        ),
                      ),
                      gap,
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: card,
                          borderRadius: BorderRadius.circular(26),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              online ? 'بررسی آنلاین' : 'بررسی هوشمند',
                              style: titleStyle.copyWith(color: heading),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              online
                                  ? 'فقط از روی عکس، بدون اندازه‌گیری عمیق. ممکن است برخی جزئیات دیده نشوند.'
                                  : 'بررسی رنگ و بافت در ${fa(analysis!.values.length - 1)} ناحیه آماده است. با کمک عکس و این اندازه‌گیری‌ها برنامه بسازید.',
                              style: hint,
                            ),
                            if (analysis case final scan?) ...[
                              gap,
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final m in skinMetrics(
                                    scan,
                                    null,
                                  ).where((m) => m.value != '—').take(3))
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: paper,
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            m.value,
                                            style: sub.copyWith(color: heading),
                                          ),
                                          Text(m.label, style: hint),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ],
                            gap,
                            if (analysis case final scan?) ...[
                              Questions(
                                responses(scan),
                                key: ValueKey(scan.id),
                                onChange: () {
                                  care.resume.record(scan.id, responses(scan));
                                  care.resume.checkpoint();
                                },
                              ),
                              gap,
                            ],
                            FilledButton.icon(
                              icon: const Icon(CupertinoIcons.wand_stars),
                              onPressed: run,
                              label: const Text('ساخت راهنمای مراقبت'),
                            ),
                            if (!online &&
                                widget.preview != null &&
                                analysis == widget.analysis)
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: const Text(
                                  'دیدن لایه‌ها و اندازه‌گیری‌ها',
                                ),
                              ),
                            if (guide != null)
                              TextButton(
                                onPressed: () =>
                                    setState(() => editing = false),
                                child: const Text('برنامه‌ی ذخیره‌شده'),
                              ),
                          ],
                        ),
                      ),
                    ] else ...[
                      panel([
                        const Text('برای راهنما، یک عکس لازم است.', style: sub),
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('بازگشت'),
                        ),
                      ]),
                      if (guide != null)
                        TextButton(
                          onPressed: () => setState(() => editing = false),
                          child: const Text('برنامه‌ی ذخیره‌شده'),
                        ),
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
    appBar: entry.photo == null
        ? AppBar(title: const Text('نتیجه‌ی بررسی آنلاین'))
        : null,
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.only(bottom: 20),
        children: [
          MirrorResult(
            guide: entry.guide!,
            guideId: entry.id,
            online: true,
            date: entry.time,
            photo: entry.photo == null ? null : FileImage(entry.photo!),
          ),
          Text(moment(entry.time), style: hint, textAlign: TextAlign.center),
        ],
      ),
    ),
  );
}

Future<bool> confirmUpload(BuildContext context, bool online) async {
  bool agreed = false;
  return await showModalBottomSheet<bool>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (sheet) => StatefulBuilder(
          builder: (context, update) => SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: agreed,
                    onChanged: (v) => update(() => agreed = v == true),
                    title: Text(
                      online
                          ? 'با پذیرش این شرایط، عکس خود را برای هوش مصنوعی درمیس می‌فرستم.'
                          : 'با پذیرش این شرایط، عکس، اندازه‌گیری‌های پوست، نتایج مدل‌ها و پاسخ‌های این بررسی را برای هوش مصنوعی درمیس می‌فرستم.',
                      style: hint,
                    ),
                  ),
                  gap,
                  FilledButton(
                    onPressed: agreed ? () => Navigator.pop(sheet, true) : null,
                    child: const Text('ارسال و بررسی'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(sheet, false),
                    child: const Text('انصراف'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ) ??
      false;
}
