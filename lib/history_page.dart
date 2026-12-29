import 'elements.dart' show ResumeScroll;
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
          const Text('نتیجه روی همین گوشی ذخیره و با حذف برنامه پاک می‌شود.'),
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
      if (page == 'advice' && saved != null) open(page, ArchivedGuide(saved));
      final entry = valid
          .where((e) => e.analysis!.id == resume.detailId)
          .firstOrNull;
      if (entry != null && page == 'detail') open(page, AnalysisPage([entry]));
      if (entry != null && page == 'advice')
        open(page, AdvicePage(analysis: entry.analysis));
      if (page == 'chart' && valid.length >= 2) open(page, ProgressPage(valid));
      if (page == 'compare' && selected.length == 2)
        open(
          page,
          AnalysisPage(
            valid.reversed
                .where((e) => selected.contains(e.analysis!.id))
                .toList(),
          ),
        );
    });
  }

  Future<void> refresh() async {
    try {
      entries = await widget.store.load();
      selected.removeWhere(
        (id) => !entries.any((entry) => entry.analysis?.id == id),
      );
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
    final target = entry?.title ?? 'هر ${entries.length} مورد';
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
      if (!selected.remove(id) && selected.length < 2) selected.add(id);
      resume.offsets.remove('compare');
      resume.checkpoint();
    });
  }

  @override
  Widget build(BuildContext context) {
    final valid = entries.where((e) => e.analysis != null).toList();
    final pair = valid.reversed.where((e) => selected.contains(e.analysis!.id));
    return Scaffold(
      appBar: AppBar(
        title: const Text('تاریخچه'),
        actions: [
          if (!busy && error == null && entries.isNotEmpty)
            IconButton(
              tooltip: 'حذف کل تاریخچه',
              onPressed: () => delete(null),
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
        ],
      ),
      bottomNavigationBar: busy || error != null || valid.length < 2
          ? null
          : SafeArea(
              minimum: const EdgeInsets.all(16),
              child: FilledButton.icon(
                onPressed: selected.length == 2
                    ? () => open('compare', AnalysisPage(pair.toList()))
                    : null,
                icon: const Icon(Icons.compare_outlined),
                label: Text(fa('مقایسه (${selected.length}/2)')),
              ),
            ),
      body: SafeArea(child: ResumeScroll('history', body(valid))),
    );
  }

  Widget body(List<HistoryEntry> valid) {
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
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: entries.length + 1,
      itemBuilder: (_, index) {
        if (index == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (valid.isNotEmpty)
                FilledButton.tonalIcon(
                  onPressed: () => open('chart', ProgressPage(valid)),
                  icon: const Icon(Icons.bar_chart),
                  label: const Text('روند تغییرات'),
                ),
              const SizedBox(height: 12),
              if (valid.isNotEmpty)
                Text(
                  valid.length >= 2
                      ? 'برای مقایسه، دو بررسی را انتخاب کنید.'
                      : 'با ثبت دو بررسی می‌توانید تغییرات را ببینید.',
                ),
              const SizedBox(height: 12),
            ],
          );
        }
        final entry = entries[index - 1];
        final a = entry.analysis;
        final checked = a != null && selected.contains(a.id);
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          color: checked ? lilac : glass,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 6),
            selected: checked,
            onTap: entry.guide != null
                ? () => open('advice', ArchivedGuide(entry), id: entry.id)
                : a == null
                ? null
                : () => open('detail', AnalysisPage([entry]), id: a.id),
            leading: entry.guide != null
                ? const Icon(Icons.cloud_done_outlined)
                : a == null
                ? const Icon(Icons.warning_amber)
                : valid.length < 2
                ? const Icon(Icons.assignment_outlined)
                : Checkbox(
                    semanticLabel: 'انتخاب ${entry.title}',
                    value: checked,
                    onChanged: checked || selected.length < 2
                        ? (_) => select(a.id)
                        : null,
                  ),
            title: Text(
              entry.id != null && entry.name.isEmpty
                  ? moment(entry.time)
                  : fa(entry.title),
            ),
            subtitle: entry.id == null
                ? const Text('این نتیجه باز نمی‌شود')
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (entry.name.isNotEmpty) Text(moment(entry.time)),
                      if (entry.photo != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Image.file(
                              entry.photo!,
                              width: double.infinity,
                              height: 140,
                              cacheWidth: 520,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  const Text('عکس باز نشد'),
                            ),
                          ),
                        )
                      else
                        const Text('فقط نتیجه'),
                      if (a == null)
                        const Text('بررسی آنلاین · مشاهده‌ی نتیجه')
                      else
                        TextButton.icon(
                          onPressed: () =>
                              open('advice', AdvicePage(analysis: a), id: a.id),
                          icon: const Icon(
                            Icons.auto_awesome_outlined,
                            size: 18,
                          ),
                          label: Text(
                            Care.shared.guides.containsKey(a.id)
                                ? 'برنامه‌ی ذخیره‌شده'
                                : 'دریافت برنامه',
                          ),
                        ),
                    ],
                  ),
            trailing: PopupMenuButton<String>(
              tooltip: 'مدیریت ${entry.title}',
              onSelected: (action) {
                if (action == 'rename') {
                  rename(entry);
                } else {
                  delete(entry);
                }
              },
              itemBuilder: (_) => [
                if (entry.id != null)
                  const PopupMenuItem(
                    value: 'rename',
                    child: Text('ویرایش نام'),
                  ),
                const PopupMenuItem(value: 'delete', child: Text('حذف')),
              ],
            ),
          ),
        );
      },
    );
  }
}
