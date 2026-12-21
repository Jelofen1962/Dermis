import 'dart:convert';
import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'advice.dart';
import 'advice_history.dart';
import 'gap_page.dart';
import 'history.dart';
import 'maps.dart';
import 'regions.dart';
import 'report.dart';
import 'report_pdf.dart';
import 'trace.dart';

class AdvicePage extends StatefulWidget {
  const AdvicePage({super.key, this.report, this.skin, this.preview});

  final PhotoReport? report;
  final SkinMap? skin;
  final Uint8List? preview;

  @override
  State<AdvicePage> createState() => _AdvicePageState();
}

class _AdvicePageState extends State<AdvicePage> {
  late AdviceStore store;
  late final current = widget.report == null
      ? null
      : Analysis.capture(widget.report!);
  List<HistoryEntry> history = [];
  Map<String, String> profile = {};
  Analysis? selected;
  final earlier = <Analysis>{};
  final maps = <HeatLayer>{};
  final previews = <HistoryEntry>{};
  bool photo = false;
  bool masks = false;
  bool audit = true;
  bool includeProfile = false;
  bool loading = true;
  bool busy = false;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final archive = await HistoryStore.open();
      store = AdviceStore(Directory('${archive.root.parent.path}/advice'));
      history = (await archive.load())
          .where((e) => e.analysis != null && e.analysis!.id != current?.id)
          .toList();
      selected = current ?? history.firstOrNull?.analysis;
      profile = await store.profile();
      failed = false;
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<T?> open<T>(Widget page) =>
      Navigator.push<T>(context, MaterialPageRoute<T>(builder: (_) => page));

  Future<void> editProfile() async {
    final updated = await open<Map<String, String>>(_Profile(store, profile));
    if (mounted && updated != null) {
      setState(() {
        profile = updated;
        includeProfile = false;
      });
    }
  }

  HistoryEntry? get saved =>
      history.where((entry) => entry.analysis == selected).firstOrNull;

  Future<AdviceInput> prepare(bool api) async {
    final live = selected == current && widget.skin != null;
    final complete = live && !api && audit;
    final images = <String, Uint8List>{};
    if (photo) {
      images['photos/portrait.jpg'] = selected == current
          ? widget.preview!
          : await saved!.photo!.readAsBytes();
    }
    var size = images['photos/portrait.jpg']?.length ?? 0;
    if (size > 8 * 1024 * 1024) throw const FormatException();
    for (final entry in previews) {
      if (!earlier.contains(entry.analysis)) continue;
      size += await entry.photo!.length();
      if (size > 8 * 1024 * 1024) throw const FormatException();
      final path = 'photos/${entry.analysis!.id}.jpg';
      images[path] = await entry.photo!.readAsBytes();
    }
    for (final layer in complete ? HeatLayer.values : maps) {
      final field = HeatField(
        widget.skin!,
        widget.report!.readings,
        layer,
        Group.all,
      );
      final raster = field.raster(layer);
      if (raster == null) throw const FormatException();
      try {
        final data = await raster.toByteData(format: ImageByteFormat.png);
        images['maps/${layer.name}.png'] = data!.buffer.asUint8List();
      } finally {
        raster.dispose();
      }
    }
    if (live && (complete || masks)) {
      for (final layer in Evidence.values) {
        if (!complete && layer != Evidence.regions && layer != Evidence.model) {
          continue;
        }
        if (layer == Evidence.model &&
            widget.report!.scan['detectorAvailable'] != true) {
          continue;
        }
        final name = layer == Evidence.model ? 'model-boxes' : layer.name;
        images['maps/$name.png'] = await evidenceLayer(
          widget.skin!,
          widget.report!,
          layer,
        );
      }
    }
    final trace = live
        ? scanTrace(
            widget.report!,
            widget.skin!,
            jsonDecode(await rootBundle.loadString('assets/manifest.json'))
                as Map,
            images.keys,
            spatial: !api || masks,
          )
        : <String, Object?>{};
    final past = earlier.toList()..sort((a, b) => a.time.compareTo(b.time));
    return AdviceInput(
      selected!,
      past,
      includeProfile ? profile : {},
      images,
      trace: trace,
    );
  }

  Future<void> proceed({bool api = false, bool paste = false}) async {
    if (busy || selected == null) return;
    setState(() => busy = true);
    try {
      Advice? result;
      if (paste) {
        result = await open<Advice>(ImportPage(selected!.time));
      } else {
        final input = await prepare(api);
        if (!mounted) return;
        if (api) {
          result = await open<Advice>(GapPage(input));
        } else {
          final live = selected == current ? widget.report : null;
          await open<void>(_FilesPage(input, live));
        }
      }
      if (mounted && result != null) {
        await open<void>(AdviceView(store, result));
      }
    } catch (_) {
      if (mounted) {
        notifyUser(
          context,
          'Check the files and keep portraits below 8 MB total.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('AI recommendations')),
    body: SafeArea(
      child: loading
          ? const Center(child: CircularProgressIndicator())
          : failed
          ? Center(
              child: TextButton(
                onPressed: () {
                  setState(() => loading = true);
                  load();
                },
                child: const Text('Could not read local data. Try again.'),
              ),
            )
          : selection(),
    ),
  );

  Widget selection() {
    final text = Theme.of(context).textTheme;
    final past = history.where(
      (e) => e.analysis!.time.isBefore(selected!.time),
    );
    final canInclude = selected == current
        ? widget.preview != null
        : saved?.photo != null;
    return AbsorbPointer(
      absorbing: busy,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(aiNotice),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.person_outline),
            title: const Text('My skincare profile'),
            subtitle: Text('${profile.length} optional fields saved locally'),
            trailing: const Icon(Icons.chevron_right),
            onTap: editProfile,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.history),
            title: const Text('Recommendation history'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => open<void>(AdviceHistory(store)),
          ),
          const Divider(height: 32),
          if (selected == null)
            const Text('Analyze a portrait first or open a saved analysis.')
          else ...[
            DropdownButtonFormField<Analysis>(
              value: selected,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Select analysis',
                border: OutlineInputBorder(),
              ),
              items: [
                if (current != null)
                  DropdownMenuItem(
                    value: current,
                    child: Text('Current · ${current!.date}'),
                  ),
                for (final e in history)
                  DropdownMenuItem(
                    value: e.analysis,
                    child: Text(
                      e.name.isEmpty
                          ? e.title
                          : '${e.name} · ${e.analysis!.date}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (next) => setState(() {
                selected = next;
                photo = false;
                masks = false;
                maps.clear();
                earlier.clear();
                previews.clear();
                includeProfile = false;
              }),
            ),
            const SizedBox(height: 12),
            Text('Include with measurements', style: text.titleMedium),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Skincare profile'),
              value: includeProfile,
              onChanged: profile.isEmpty
                  ? null
                  : (v) => setState(() => includeProfile = v!),
            ),
            if (past.isNotEmpty)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text('Earlier measurements (${earlier.length})'),
                children: [
                  for (final e in past) ...[
                    CheckboxListTile(
                      value: earlier.contains(e.analysis),
                      title: Text(e.title),
                      subtitle: e.name.isEmpty ? null : Text(e.analysis!.date),
                      onChanged: (_) => setState(() {
                        if (earlier.remove(e.analysis)) {
                          previews.remove(e);
                        } else {
                          earlier.add(e.analysis!);
                        }
                      }),
                    ),
                    if (earlier.contains(e.analysis) && e.photo != null)
                      CheckboxListTile(
                        value: previews.contains(e),
                        title: const Text('Include this portrait too'),
                        onChanged: (_) => setState(() {
                          if (!previews.remove(e)) previews.add(e);
                        }),
                      ),
                  ],
                ],
              ),
            if (selected == current && widget.skin != null)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text('Skin maps (${maps.length})'),
                children: [
                  for (final layer in HeatLayer.values)
                    CheckboxListTile(
                      value: maps.contains(layer),
                      title: Text(layer.title),
                      onChanged: (_) => setState(() {
                        if (!maps.remove(layer)) maps.add(layer);
                      }),
                    ),
                ],
              )
            else
              const Text('Maps are available only for the current portrait.'),
            if (selected == current && widget.skin != null)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Region mask and model boxes'),
                subtitle: const Text(
                  'Adds spatial detail to API requests. This can increase cost.',
                ),
                value: masks,
                onChanged: (v) => setState(() => masks = v!),
              ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Portrait preview'),
              subtitle: Text(
                canInclude ? 'May identify you' : 'No preview available',
              ),
              value: photo,
              onChanged: canInclude ? (v) => setState(() => photo = v!) : null,
            ),
            const Divider(height: 24),
            Text('Use your preferred AI', style: text.titleLarge),
            const Text(
              'Prepare files locally, then choose where to share them. No key required.',
            ),
            if (selected == current)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('All maps and boxes in offline ZIP'),
                subtitle: const Text(
                  'Includes masks and heatmaps plus individual coordinates. These files can reveal facial features. API requests use only your selections above. Select Portrait preview above or add the original on the next screen.',
                ),
                value: audit,
                onChanged: (v) => setState(() => audit = v!),
              ),
            FilledButton.icon(
              onPressed: () => proceed(),
              icon: const Icon(Icons.folder_zip_outlined),
              label: const Text('Get files and prompt'),
            ),
            OutlinedButton(
              onPressed: () => proceed(api: true),
              child: const Text('Use GapGPT API'),
            ),
            TextButton(
              onPressed: () => proceed(paste: true),
              child: const Text('Import AI response'),
            ),
            if (busy) const LinearProgressIndicator(),
          ],
        ],
      ),
    );
  }
}

class _Profile extends StatefulWidget {
  const _Profile(this.store, this.initial);

  final AdviceStore store;
  final Map<String, String> initial;

  @override
  State<_Profile> createState() => _ProfileState();
}

class _ProfileState extends State<_Profile> {
  late final fields = Map.of(widget.initial);
  bool busy = false;

  Future<void> save(Map<String, String> data) async {
    setState(() => busy = true);
    try {
      await widget.store.setProfile(data);
      if (mounted) Navigator.pop(context, data);
    } catch (_) {
      if (mounted) notifyUser(context, 'Could not update your profile.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('My skincare profile')),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const Text(
              'All fields are optional. Saved privately on this device. Include your profile only when you choose to. Leave out names and private keys.',
            ),
            for (final field in profileFields)
              TextFormField(
                initialValue: fields[field],
                maxLength: 500,
                maxLines: null,
                decoration: InputDecoration(labelText: field),
                onChanged: (value) {
                  fields[field] = value.trim();
                },
              ),
            FilledButton(
              onPressed: busy
                  ? null
                  : () {
                      fields.removeWhere((_, v) => v.isEmpty);
                      save(fields);
                    },
              child: const Text('Save profile'),
            ),
            if (widget.initial.isNotEmpty)
              TextButton(
                onPressed: busy ? null : () => save({}),
                child: const Text('Delete profile from this device'),
              ),
          ],
        ),
      ),
    ),
  );
}

class _FilesPage extends StatefulWidget {
  const _FilesPage(this.input, this.live);

  final AdviceInput input;
  final PhotoReport? live;

  @override
  State<_FilesPage> createState() => _FilesPageState();
}

class _FilesPageState extends State<_FilesPage> {
  bool original = false;
  bool busy = false;

  Future<Uint8List> report() async {
    final live = widget.live;
    if (live != null) {
      final manifest = await rootBundle.loadString('assets/manifest.json');
      return createPdf(live, manifest);
    }
    final a = widget.input.analysis;
    return textPdf(
      [
        'Dermis | Saved analysis | ${a.date}',
        'Private research only. Experimental image measurements.',
        ...a.predictions.entries.map((e) => '${e.key}   ${e.value}'),
        for (final region in a.values.entries) ...[
          '\n${region.key}   ${a.quality[region.key]}',
          for (final e in region.value.entries)
            '${e.key}   ${e.value.toStringAsFixed(2)}',
        ],
      ].join('\n'),
    );
  }

  Future<void> export(bool share) async {
    setState(() => busy = true);
    try {
      final files = widget.input.files(await report());
      if (original && widget.live != null) {
        try {
          final source = await documents.invokeMapMethod<String, dynamic>(
            'originalPhoto',
          );
          files['photos/${source!['name']}'] = source['data'] as Uint8List;
        } catch (_) {
          if (mounted)
            notifyUser(
              context,
              'Could not read the original. Check access, image type and the 20 MiB limit.',
            );
          return;
        }
      }
      final zip = await compute(zipFiles, files);
      if (!mounted) return;
      final ok = await documents.invokeMethod<bool>(
        share ? 'shareFiles' : 'saveFiles',
        zip,
      );
      if (mounted && ok == true) notifyUser(context, 'ZIP saved.');
    } catch (_) {
      if (mounted) notifyUser(context, 'Could not save your ZIP. Try again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final input = widget.input;
    return Scaffold(
      appBar: AppBar(title: const Text('Get files and prompt')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Save the ZIP in a private location. Extract it and attach the selected files to your preferred AI. Paste the prompt, then import the response into Dermis. Sharing opens the Android share sheet after saving.',
            ),
            const SizedBox(height: 12),
            for (final name in [
              ...input.documents.keys,
              'report.pdf',
              'prompt.txt',
            ])
              Text(name),
            for (final e in input.images.entries) ...[
              Text(e.key),
              Image.memory(e.value, height: 160),
            ],
            if (widget.live != null)
              CheckboxListTile(
                value: original,
                onChanged: busy ? null : (v) => setState(() => original = v!),
                title: const Text('Include original file in ZIP'),
                subtitle: const Text(
                  'Up to 20 MiB. Includes private metadata such as location. Only share with trusted recipients.',
                ),
              ),
            FilledButton(
              onPressed: busy ? null : () => export(false),
              child: const Text('Download all files'),
            ),
            OutlinedButton(
              onPressed: busy ? null : () => export(true),
              child: const Text('Share files'),
            ),
            OutlinedButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: input.prompt));
                if (context.mounted) notifyUser(context, 'Prompt copied.');
              },
              child: const Text('Copy prompt'),
            ),
            if (busy) const LinearProgressIndicator(),
            const Divider(height: 32),
            SelectableText(input.message),
          ],
        ),
      ),
    );
  }
}
