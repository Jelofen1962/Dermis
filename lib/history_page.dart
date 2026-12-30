import 'comparison_page.dart';
import 'elements.dart' show ResumeScroll, motion;
import 'care.dart';
import 'advice_page.dart';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'history.dart';
import 'progress_page.dart';
import 'report.dart';

class _EntryDialog extends StatefulWidget {
  const _EntryDialog({this.name});

  final String? name;

  @override
  State<_EntryDialog> createState() => _EntryDialogState();
}

typedef _Selection = ({String name, bool photo});

class _EntryDialogState extends State<_EntryDialog> {
  late String name = widget.name ?? '';
  bool photo = false;

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(widget.name == null ? 'ذخیره در تاریخچه' : 'ویرایش نام'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextFormField(
          initialValue: name,
          maxLength: 60,
          onChanged: (value) => name = value,
          decoration: const InputDecoration(
            labelText: 'نام دلخواه',
            hintText: 'تاریخ بررسی',
          ),
        ),
        if (widget.name == null) ...[
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: photo,
            onChanged: (value) => setState(() => photo = value!),
            title: const Text('همراه با عکس'),
            subtitle: const Text('برای مقایسه‌ی تغییرات'),
          ),
        ],
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('برگشت'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, (name: name, photo: photo)),
        child: const Text('ذخیره'),
      ),
    ],
  );
}

Future<bool> saveAnalysis(
  BuildContext context,
  PhotoReport report,
  Uint8List preview,
) async {
  final choice = await showDialog<_Selection>(
    context: context,
    builder: (_) => const _EntryDialog(),
  );
  if (choice == null) return false;
  final store = await HistoryStore.open();
  await store.save(
    Analysis.capture(report),
    choice.name,
    choice.photo ? preview : null,
  );
  return true;
}

class HistoryPage extends StatefulWidget {
  const HistoryPage(this.store, {super.key});

  final HistoryStore store;

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  List<HistoryEntry> entries = [];
  final resume = Care.shared.resume;
  Set<String> get selected => resume.comparison;
  bool busy = true;
  String? error;

  @override
  void initState() {
    super.initState();
    refresh().then((_) {
      if (!mounted || error != null) return;
      final valid = entries.where((e) => e.analysis != null).toList();
      final page = resume.historyPage;
      final saved = entries
          .where((e) => e.guide != null && e.id == resume.detailId)
          .firstOrNull;
      if (page == 'advice' && saved != null) {
        open(page, ArchivedGuide(saved));
        return;
      }
      final entry = valid
          .where((e) => e.analysis!.id == resume.detailId)
          .firstOrNull;
      if (entry != null && page == 'detail') open(page, AnalysisPage([entry]));
      if (entry != null && page == 'advice')
        open(page, AdvicePage(analysis: entry.analysis));
      if (page == 'chart' && valid.length >= 2) open(page, ProgressPage(valid));
      if (page == 'compare' && pair.length == 2)
        open(page, ComparisonPage(pair));
    });
  }

  late bool comparing = selected.isNotEmpty;
  List<HistoryEntry> get pair =>
      entries.where((e) => e.id != null && selected.contains(e.id)).toList()
        ..sort((a, b) => a.time.compareTo(b.time));

  Future<void> refresh() async {
    try {
      entries = await widget.store.load();
      selected.removeWhere((id) => !entries.any((entry) => entry.id == id));
      error = null;
    } catch (_) {
      error = 'تاریخچه باز نشد. دوباره امتحان کنید.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> change(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted) {
        const bar = SnackBar(content: Text('ذخیره‌ی تغییرات انجام نشد.'));
        ScaffoldMessenger.of(context).showSnackBar(bar);
      }
    } finally {
      await refresh();
    }
  }

  Future<void> rename(HistoryEntry entry) async {
    final choice = await showDialog<_Selection>(
      context: context,
      builder: (_) => _EntryDialog(name: entry.name),
    );
    if (!mounted || choice == null) return;
    await change(() => widget.store.rename(entry, choice.name));
  }

  Future<void> delete(HistoryEntry? entry) async {
    final all = entry == null;
    final target = entry != null
        ? (entry.id == null ? "بررسی ناقص" : entry.title)
        : 'هر ${entries.length} مورد';
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(all ? 'حذف کل تاریخچه؟' : 'این بررسی حذف شود؟'),
        content: Text(
          '${fa(target)} همراه عکس و برنامه‌ی مرتبط حذف می‌شود. با حذف برنامه‌ی فعال، تقویم به روال اولیه برمی‌گردد. عکس گالری و گزارش‌های خروجی باقی می‌مانند.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('برگشت'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(all ? 'حذف همه' : 'حذف'),
          ),
        ],
      ),
    );
    if (!mounted || confirm != true) return;
    await change(() async {
      for (final item in entry == null ? entries : [entry]) {
        await Care.shared.deleteScan(widget.store, item);
      }
    });
  }

  Future<void> open(String name, Widget page, {String? id}) async {
    if (id != null && id != resume.detailId) {
      resume.detailId = id;
      resume.detailArea = null;
      resume.offsets.remove('detail');
    }
    resume.historyPage = name;
    resume.checkpoint();
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => ResumeScroll(name, page)),
    );
    if (!mounted) return;
    resume.historyPage = '';
    resume.checkpoint();
    setState(() {});
  }

  void select(String id) {
    setState(() {
      comparing = true;
      if (!selected.remove(id) && selected.length < 2) selected.add(id);
      resume.offsets.remove('compare');
      resume.checkpoint();
    });
  }

  @override
  Widget build(BuildContext context) {
    final valid = entries.where((e) => e.analysis != null).toList();
    final ready = !busy && error == null && entries.isNotEmpty;
    final enough = entries.where((e) => e.id != null).take(2).length == 2;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 50,
        title: Text(
          comparing ? 'انتخاب دو بررسی' : 'تاریخچه',
          style: sub.copyWith(fontSize: 17, color: heading),
        ),
        actions: [
          if (ready && (enough || comparing))
            TextButton(
              onPressed: () => setState(() {
                comparing = !comparing;
                selected.clear();
                resume.checkpoint();
              }),
              child: Text(comparing ? 'لغو' : 'مقایسه'),
            ),
          if (ready && !comparing)
            PopupMenuButton<String>(
              tooltip: 'گزینه‌های تاریخچه',
              icon: const Icon(Icons.tune_rounded, size: 20),
              onSelected: (value) => value == 'chart'
                  ? open('chart', ProgressPage(valid))
                  : delete(null),
              itemBuilder: (_) => [
                if (valid.isNotEmpty)
                  const PopupMenuItem(
                    value: 'chart',
                    child: Text('روند تغییرات'),
                  ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Text('حذف کل تاریخچه'),
                ),
              ],
            ),
        ],
      ),
      bottomNavigationBar: !ready || !comparing
          ? null
          : SafeArea(
              minimum: const EdgeInsets.all(16),
              child: FilledButton.icon(
                onPressed: pair.length == 2
                    ? () => open('compare', ComparisonPage(pair))
                    : null,
                icon: const Icon(Icons.compare_rounded),
                label: Text(fa('مقایسه (${selected.length}/2)')),
              ),
            ),
      body: SafeArea(child: ResumeScroll('history', body(enough))),
    );
  }

  Widget body(bool enough) {
    if (busy) return const Center(child: CircularProgressIndicator());
    if (error != null) {
      return Center(
        child: TextButton(
          onPressed: () {
            setState(() => busy = true);
            refresh();
          },
          child: Text(error!),
        ),
      );
    }
    if (entries.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.history, size: 48),
              SizedBox(height: 12),
              Text('هنوز بررسی‌ای ذخیره نشده است'),
              SizedBox(height: 8),
              Text(
                'با ذخیره‌ی اولین بررسی، می‌توانید تغییرات را در عکس‌های بعدی دنبال کنید.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }
    String month(HistoryEntry e) =>
        e.id == null ? 'سایر' : persianDate(e.time.toLocal(), year: true);
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      itemCount: entries.length,
      itemBuilder: (_, index) {
        final e = entries[index];
        final id = e.id;
        final a = e.analysis;
        final first = index == 0 || month(entries[index - 1]) != month(e);
        final last =
            index == entries.length - 1 ||
            month(entries[index + 1]) != month(e);
        final single = entries.length == 1;
        final local = id == null ? null : e.time.toLocal();
        final date = local == null ? '' : persianDate(local);
        final time = local == null ? '' : clock(local.hour * 60 + local.minute);
        final mode = a == null ? 'آنلاین' : 'هوشمند';
        final named = e.name.isNotEmpty;
        final title = local == null
            ? 'بررسی ناقص'
            : named
            ? fa(e.name)
            : single
            ? fullDate(local)
            : persianDate(local, weekday: true);
        final details = local == null
            ? 'نتیجه باز نمی‌شود'
            : named && single
            ? moment(local)
            : named
            ? '$date، $time'
            : time;
        final checked = selected.contains(id);
        final blocked =
            comparing && !checked && (selected.length == 2 || id == null);
        final hasPlan = Care.shared.guides.containsKey(id);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!single && first)
              Padding(
                padding: EdgeInsets.fromLTRB(6, index == 0 ? 0 : 16, 6, 6),
                child: Text(
                  month(e),
                  style: sub.copyWith(color: quiet, fontSize: 13),
                ),
              ),
            Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 2),
              child: AnimatedOpacity(
                opacity: blocked ? 0.5 : 1,
                duration: motion(context),
                child: Material(
                  color: checked ? lilac : glass,
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(first ? 20 : 5),
                    bottom: Radius.circular(last ? 20 : 5),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: ValueKey('entry-$id'),
                    onLongPress: !comparing && enough && id != null
                        ? () => select(id)
                        : null,
                    onTap: blocked || id == null
                        ? null
                        : comparing
                        ? () => select(id)
                        : e.guide != null
                        ? () => open('advice', ArchivedGuide(e), id: id)
                        : () => open('detail', AnalysisPage([e]), id: id),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        10,
                        9,
                        4,
                        9,
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 48,
                            height: 48,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(13),
                              child: ColoredBox(
                                color: card,
                                child: scanPhoto(e, 144),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: sub.copyWith(
                                    fontSize: 15,
                                    height: 1.45,
                                    color: ink,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                _ScanMetadata(
                                  mode: id == null ? null : mode,
                                  details: details,
                                  selected: checked,
                                ),
                              ],
                            ),
                          ),
                          if (comparing)
                            Checkbox(
                              value: checked,
                              onChanged: blocked || id == null
                                  ? null
                                  : (_) => select(id),
                            )
                          else
                            PopupMenuButton<String>(
                              tooltip: 'مدیریت ${id == null ? index : e.title}',
                              icon: Icon(
                                Icons.more_horiz_rounded,
                                size: 21,
                                color: quiet,
                              ),
                              onSelected: (v) {
                                if (v == 'plan') {
                                  open(
                                    'advice',
                                    AdvicePage(analysis: a),
                                    id: id,
                                  );
                                } else if (v == 'rename') {
                                  rename(e);
                                } else {
                                  delete(e);
                                }
                              },
                              itemBuilder: (_) => [
                                if (a != null && (e.photo != null || hasPlan))
                                  PopupMenuItem(
                                    value: 'plan',
                                    child: Text(
                                      hasPlan
                                          ? 'برنامه‌ی ذخیره‌شده'
                                          : 'دریافت برنامه',
                                    ),
                                  ),
                                if (id != null)
                                  const PopupMenuItem(
                                    value: 'rename',
                                    child: Text('ویرایش نام'),
                                  ),
                                const PopupMenuItem(
                                  value: 'delete',
                                  child: Text('حذف'),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ScanMetadata extends StatelessWidget {
  const _ScanMetadata({
    required this.mode,
    required this.details,
    required this.selected,
  });
  final String? mode;
  final String details;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final caption = hint.copyWith(
      decoration: TextDecoration.none,
      fontSize: 11.5,
      height: 1.45,
      color: quiet,
      fontVariations: const [FontVariation('wght', 500)],
    );
    if (mode == null) return Text(details, style: caption);
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Container(
          decoration: BoxDecoration(
            color: selected
                ? glass
                : lilac.withValues(alpha: night ? 0.75 : 0.6),
            borderRadius: BorderRadius.circular(20),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          child: Text(
            mode!,
            style: caption.copyWith(
              color: heading,
              fontSize: 11.5,
              fontVariations: const [FontVariation('wght', 620)],
            ),
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.schedule_rounded, size: 12, color: quiet),
            const SizedBox(width: 3),
            Flexible(child: Text(details, style: caption)),
          ],
        ),
      ],
    );
  }
}
