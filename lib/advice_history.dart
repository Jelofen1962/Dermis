import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'advice.dart';

const documents = MethodChannel('dermis/photo');

void notifyUser(BuildContext context, String text) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

Future<Uint8List> textPdf(String text) async {
  final bytes = await documents.invokeMethod<Uint8List>('advicePdf', text);
  if (bytes == null) throw const FormatException();
  return bytes;
}

class ImportPage extends StatefulWidget {
  const ImportPage(this.analysis, {super.key});

  final DateTime analysis;

  @override
  State<ImportPage> createState() => _ImportPageState();
}

class _ImportPageState extends State<ImportPage> {
  final text = TextEditingController();
  bool busy = false;

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  Future<void> read() async {
    setState(() => busy = true);
    try {
      final data = await documents.invokeMethod<Uint8List>('importAdvice');
      if (!mounted || data == null) return;
      final value = utf8.decode(data).trim();
      if (value.isEmpty ||
          value.length > maxResponse ||
          value.contains('\x00')) {
        throw const FormatException();
      }
      text.text = value;
    } catch (_) {
      if (mounted) {
        notifyUser(
          context,
          'Choose a UTF-8 text file up to 60,000 characters.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void finish() {
    final value = text.text.trim();
    if (value.isEmpty || value.length > maxResponse) {
      notifyUser(context, 'Enter up to 60,000 characters.');
      return;
    }
    final result = Advice(DateTime.now(), widget.analysis, 'Imported', value);
    Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Import AI response')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Paste a response or load plain text. Remove private keys.',
          ),
          OutlinedButton(
            onPressed: busy ? null : read,
            child: const Text('Open text file'),
          ),
          TextField(
            controller: text,
            enabled: !busy,
            minLines: 8,
            maxLines: 20,
            maxLength: maxResponse,
            decoration: const InputDecoration(labelText: 'Response'),
          ),
          FilledButton(
            onPressed: busy ? null : finish,
            child: const Text('Preview response'),
          ),
        ],
      ),
    ),
  );
}

class AdviceView extends StatefulWidget {
  const AdviceView(this.store, this.item, {super.key, this.saved = false});

  final AdviceStore store;
  final Advice item;
  final bool saved;

  @override
  State<AdviceView> createState() => _AdviceViewState();
}

class _AdviceViewState extends State<AdviceView> {
  late bool saved = widget.saved;
  bool busy = false;

  Future<void> save(bool pdf) async {
    setState(() => busy = true);
    try {
      if (pdf) {
        final bytes = await textPdf(widget.item.document);
        if (!mounted) return;
        final ok = await documents.invokeMethod<bool>('saveReport', bytes);
        if (mounted && ok == true) notifyUser(context, 'PDF saved.');
      } else {
        await widget.store.save(widget.item);
        saved = true;
        if (mounted) {
          notifyUser(context, 'Recommendation saved on this device.');
        }
      }
    } catch (_) {
      if (mounted) notifyUser(context, 'Could not save. Please try again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return Scaffold(
      appBar: AppBar(title: const Text('Recommendation')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('${item.source} · ${item.date}'),
            Text('Analysis from ${item.linked}'),
            const SizedBox(height: 12),
            const Text(aiNotice),
            Wrap(
              spacing: 8,
              children: [
                if (!saved)
                  FilledButton(
                    onPressed: busy ? null : () => save(false),
                    child: const Text('Save recommendation'),
                  ),
                OutlinedButton(
                  onPressed: busy ? null : () => save(true),
                  child: const Text('Export PDF'),
                ),
              ],
            ),
            if (!saved)
              const Text(
                'Unsaved responses disappear on exit. Saved responses remain separate from analysis history.',
              ),
            const Divider(height: 32),
            SelectableText(item.text),
          ],
        ),
      ),
    );
  }
}

class AdviceHistory extends StatefulWidget {
  const AdviceHistory(this.store, {super.key});

  final AdviceStore store;

  @override
  State<AdviceHistory> createState() => _AdviceHistoryState();
}

class _AdviceHistoryState extends State<AdviceHistory> {
  late Future<List<Advice>> items = widget.store.load();
  final selected = <Advice>{};

  Future<void> remove(Advice item) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete recommendation?'),
        content: Text('Remove the response from ${item.date} on this device?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (!mounted || yes != true) return;
    try {
      await widget.store.remove(item);
      if (!mounted) return;
      setState(() {
        selected.clear();
        items = widget.store.load();
      });
    } catch (_) {
      if (mounted) notifyUser(context, 'Could not delete the recommendation.');
    }
  }

  void compare() {
    final pair = selected.toList()..sort((a, b) => a.time.compareTo(b.time));
    final page = DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Compare recommendations'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Earlier'),
              Tab(text: 'Later'),
            ],
          ),
        ),
        body: SafeArea(
          child: TabBarView(
            children: [
              for (final item in pair)
                SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: SelectableText(item.document),
                ),
            ],
          ),
        ),
      ),
    );
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Recommendation history')),
    bottomNavigationBar: SafeArea(
      minimum: const EdgeInsets.all(12),
      child: FilledButton(
        onPressed: selected.length == 2 ? compare : null,
        child: Text('Compare (${selected.length}/2)'),
      ),
    ),
    body: SafeArea(
      child: FutureBuilder<List<Advice>>(
        future: items,
        builder: (_, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Could not read recommendations.'));
          }
          final rows = snapshot.data;
          if (rows == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (rows.isEmpty) {
            return const Center(child: Text('No saved recommendations'));
          }
          return ListView.builder(
            itemCount: rows.length,
            itemBuilder: (_, index) {
              final a = rows[index];
              final checked = selected.contains(a);
              return ListTile(
                leading: Checkbox(
                  value: checked,
                  semanticLabel: 'Select ${a.date}',
                  onChanged: !checked && selected.length == 2
                      ? null
                      : (_) => setState(() {
                          if (!selected.remove(a)) selected.add(a);
                        }),
                ),
                title: Text(a.source),
                subtitle: Text('${a.date}\nAnalysis ${a.linked}'),
                onTap: () {
                  final page = AdviceView(widget.store, a, saved: true);
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(builder: (_) => page),
                  );
                },
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Delete recommendation',
                  onPressed: () => remove(a),
                ),
              );
            },
          );
        },
      ),
    ),
  );
}
