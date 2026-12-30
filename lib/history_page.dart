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
        title: Text(comparing ? 'انتخاب دو بررسی' : 'تاریخچه'),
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
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      itemCount: entries.length,
      itemBuilder: (_, index) {
        final e = entries[index];
        final id = e.id;
        final a = e.analysis;
        final checked = selected.contains(id);
        final blocked =
            comparing && !checked && (selected.length == 2 || id == null);
        final hasPlan = Care.shared.guides.containsKey(id);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (index == 0 || month(entries[index - 1]) != month(e))
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 16, 6, 10),
                child: Text(month(e), style: sub.copyWith(color: heading)),
              ),
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AnimatedOpacity(
                opacity: blocked ? 0.5 : 1,
                duration: motion(context),
                child: Material(
                  color: checked ? lilac : glass,
                  borderRadius: BorderRadius.circular(24),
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
                        10,
                        4,
                        10,
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 76,
                            height: 90,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: ColoredBox(
                                color: card,
                                child: scanPhoto(e, 230),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  id == null
                                      ? 'بررسی ناقص'
                                      : e.name.isEmpty
                                      ? persianDate(e.time.toLocal())
                                      : fa(e.name),
                                  style: sub,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  id == null
                                      ? 'نتیجه باز نمی‌شود'
                                      : e.name.isEmpty
                                      ? clock(
                                          e.time.toLocal().hour * 60 +
                                              e.time.toLocal().minute,
                                        )
                                      : moment(e.time),
                                  style: hint,
                                ),
                                if (id != null)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 5),
                                    child: Text(
                                      a == null ? 'آنلاین' : 'هوشمند',
                                      style: hint.copyWith(
                                        color: heading,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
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
                              icon: const Icon(Icons.more_horiz),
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
