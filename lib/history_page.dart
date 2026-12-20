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
    title: Text(widget.name == null ? 'Save to history' : 'Rename analysis'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextFormField(
          initialValue: name,
          maxLength: 60,
          onChanged: (value) => name = value,
          decoration: const InputDecoration(
            labelText: 'Name (optional)',
            hintText: 'Use analysis date',
          ),
        ),
        if (widget.name == null) ...[
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: photo,
            onChanged: (value) => setState(() => photo = value!),
            title: const Text('Include portrait preview'),
            subtitle: const Text('For before-and-after photo comparisons'),
          ),
          const Text(
            'Measurements and model results stay in this app on this device. Clearing the current photo keeps history. Uninstalling Dermis removes it.',
          ),
        ],
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, (name: name, photo: photo)),
        child: const Text('Save'),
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
  final selected = <String>{};
  bool busy = true;
  String? error;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    try {
      entries = await widget.store.load();
      selected.removeWhere(
        (id) => !entries.any((entry) => entry.analysis?.id == id),
      );
      error = null;
    } catch (_) {
      error = 'Could not load history. Try again.';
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
        const bar = SnackBar(content: Text('Could not finish saving changes.'));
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
    final target = entry?.title ?? 'All ${entries.length} saved entries';
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(all ? 'Delete all history?' : 'Delete this analysis?'),
        content: Text(
          '$target will be permanently removed, including saved previews. Original photos and exported PDFs are unaffected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(all ? 'Delete all' : 'Delete'),
          ),
        ],
      ),
    );
    if (!mounted || confirm != true) return;
    await change(() async {
      for (final item in entry == null ? entries : [entry]) {
        await widget.store.remove(item);
        if (item.photo != null) await FileImage(item.photo!).evict();
      }
    });
  }

  void open(Widget page) {
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
  }

  void select(String id) {
    setState(() {
      if (!selected.remove(id) && selected.length < 2) selected.add(id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final valid = entries.where((e) => e.analysis != null).toList();
    final pair = valid.reversed.where((e) => selected.contains(e.analysis!.id));
    return Scaffold(
      appBar: AppBar(
        title: const Text('History'),
        actions: [
          if (!busy && error == null && entries.isNotEmpty)
            IconButton(
              tooltip: 'Delete all history',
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
                    ? () => open(AnalysisPage(pair.toList()))
                    : null,
                icon: const Icon(Icons.compare_outlined),
                label: Text('Compare (${selected.length}/2)'),
              ),
            ),
      body: SafeArea(child: body(valid)),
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
              Text('No saved analyses'),
              SizedBox(height: 8),
              Text(
                'Choose a photo and tap Save to history after analysis. Include previews to compare portraits.',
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
                  onPressed: () => open(ProgressPage(valid)),
                  icon: const Icon(Icons.bar_chart),
                  label: const Text('View progress'),
                ),
              const SizedBox(height: 12),
              Text(
                valid.length >= 2
                    ? 'Tap an analysis to open it. Check two to compare.'
                    : 'Save two analyses to compare changes.',
              ),
              const SizedBox(height: 12),
            ],
          );
        }
        final entry = entries[index - 1];
        final a = entry.analysis;
        final checked = a != null && selected.contains(a.id);
        return Card(
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 6),
            selected: checked,
            onTap: a == null ? null : () => open(AnalysisPage([entry])),
            leading: a == null
                ? const Icon(Icons.warning_amber)
                : valid.length < 2
                ? const Icon(Icons.assignment_outlined)
                : Checkbox(
                    semanticLabel: 'Select ${entry.title}',
                    value: checked,
                    onChanged: checked || selected.length < 2
                        ? (_) => select(a.id)
                        : null,
                  ),
            title: Text(entry.title),
            subtitle: a == null
                ? const Text('Damaged or unsupported record')
                : Text(
                    [
                      if (entry.name.isNotEmpty) a.date,
                      a.index == null
                          ? a.quality[whole] ?? 'Measurements'
                          : 'Legacy index ${valueText(a.index)} / 100',
                      entry.photo == null ? 'Measurements only' : 'With photo',
                    ].join('\n'),
                  ),
            trailing: PopupMenuButton<String>(
              tooltip: 'Manage ${entry.title}',
              onSelected: (action) {
                if (action == 'rename') {
                  rename(entry);
                } else {
                  delete(entry);
                }
              },
              itemBuilder: (_) => [
                if (a != null)
                  const PopupMenuItem(value: 'rename', child: Text('Rename')),
                const PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
          ),
        );
      },
    );
  }
}
