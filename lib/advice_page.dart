import 'labels.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'advice.dart';
import 'care.dart';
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
  bool audit = false;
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
        notifyUser(context, 'حجم کل عکس‌ها باید کمتر از ۸ مگابایت باشه.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('راهنمای هوش مصنوعی')),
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
                child: const Text('اطلاعات باز نشد. دوباره امتحان کن.'),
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
          panel([
            const Text('برنامه‌ای برای پوست تو', style: sub),
            gap,
            const Text(aiNotice, style: hint),
          ], color: lilac),
          gap,
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.person_outline),
            title: const Text('پروفایل پوستی من'),
            subtitle: Text('${profile.length} مورد روی گوشی ذخیره شده'),
            trailing: const Icon(Icons.chevron_left),
            onTap: editProfile,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.history),
            title: const Text('پیشنهادهای قبلی'),
            trailing: const Icon(Icons.chevron_left),
            onTap: () => open<void>(AdviceHistory(store)),
          ),
          const Divider(height: 32),
          if (selected == null)
            const Text('اول یک عکس بررسی کن تا بتونی برنامه‌ی خودت رو بسازی.')
          else ...[
            DropdownButtonFormField<Analysis>(
              value: selected,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'انتخاب بررسی'),
              items: [
                if (current != null)
                  DropdownMenuItem(
                    value: current,
                    child: Text('الان • ${current!.date}'),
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
            ExpansionTile(
              title: Text(
                'چه چیزهایی همراه نتیجه باشه؟',
                style: text.titleMedium,
              ),
              subtitle: Text('پروفایل، عکس و نقشه‌ها • اختیاری'),
              children: [
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('پروفایل پوستی'),
                  value: includeProfile,
                  onChanged: profile.isEmpty
                      ? null
                      : (v) => setState(() => includeProfile = v!),
                ),
                if (past.isNotEmpty)
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text('بررسی‌های قبلی (${earlier.length})'),
                    children: [
                      for (final e in past) ...[
                        CheckboxListTile(
                          value: earlier.contains(e.analysis),
                          title: Text(e.title),
                          subtitle: e.name.isEmpty
                              ? null
                              : Text(e.analysis!.date),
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
                            title: const Text('این عکس هم اضافه بشه'),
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
                    title: Text('نقشه‌های پوست (${maps.length})'),
                    children: [
                      for (final layer in HeatLayer.values)
                        CheckboxListTile(
                          value: maps.contains(layer),
                          title: Text(labelFa(layer.label)),
                          onChanged: (_) => setState(() {
                            if (!maps.remove(layer)) maps.add(layer);
                          }),
                        ),
                    ],
                  )
                else
                  const Text('نقشه‌ها فقط برای عکس فعلی در دسترس هستن.'),
                if (selected == current && widget.skin != null)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('نقشه‌ی ناحیه‌ها و نقاط'),
                    subtitle: const Text(
                      'جزئیات بیشتری می‌فرسته و ممکنه هزینه بیشتر بشه.',
                    ),
                    value: masks,
                    onChanged: (v) => setState(() => masks = v!),
                  ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('پیش‌نمایش عکس'),
                  subtitle: Text(
                    canInclude
                        ? 'ممکنه از روی عکس شناسایی بشی'
                        : 'عکسی ذخیره نشده',
                  ),
                  value: photo,
                  onChanged: canInclude
                      ? (v) => setState(() => photo = v!)
                      : null,
                ),
              ],
            ),
            gap,
            Text('انتخاب با توئه', style: text.titleLarge),
            const Text(
              'بسته رو روی گوشی بساز و به هوش مصنوعی دلخواهت بده. کلید لازم نداری.',
            ),
            if (selected == current)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('همه‌ی نقشه‌ها و نقاط در بسته'),
                subtitle: const Text(
                  'این فایل‌ها می‌تونن ویژگی‌های صورتت رو نشون بدن. برای ارسال مستقیم فقط انتخاب‌های بالا فرستاده می‌شن.',
                ),
                value: audit,
                onChanged: (v) => setState(() => audit = v!),
              ),
            FilledButton.icon(
              onPressed: () => proceed(),
              icon: const Icon(Icons.folder_zip_outlined),
              label: const Text('دریافت بسته و متن درخواست'),
            ),
            if (Care.shared.api)
              OutlinedButton(
                onPressed: () => proceed(api: true),
                child: const Text('ارسال با GapGPT'),
              ),
            gap,
            OutlinedButton(
              onPressed: () => proceed(paste: true),
              child: const Text('وارد کردن پاسخ'),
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
      if (mounted) notifyUser(context, 'پروفایل ذخیره نشد.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('پروفایل پوستی من')),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const Text(
              'همه‌ی موارد اختیاری هستن و فقط با انتخاب تو ارسال می‌شن. اطلاعات هویتی و کلید خصوصی ننویس.',
            ),
            for (final field in profileFields)
              TextFormField(
                initialValue: fields[field],
                maxLength: 500,
                maxLines: null,
                decoration: InputDecoration(
                  labelText: const [
                    'سن',
                    'جنسیت',
                    'نوع پوست و حساسیت',
                    'آلرژی‌ها و واکنش‌ها',
                    'محصولات و روتین فعلی',
                    'خواسته‌ها و دغدغه‌ها',
                    'کشور',
                    'بودجه و واحد پول',
                    'زبان پاسخ',
                  ][profileFields.indexOf(field)],
                ),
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
              child: const Text('ذخیره‌ی پروفایل'),
            ),
            if (widget.initial.isNotEmpty)
              TextButton(
                onPressed: busy ? null : () => save({}),
                child: const Text('حذف پروفایل پوستی از گوشی'),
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
              'عکس اصلی باز نشد. حجم عکس، فرمت و دسترسی رو بررسی کن.',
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
      if (mounted && ok == true) notifyUser(context, 'بسته ذخیره شد.');
    } catch (_) {
      if (mounted) notifyUser(context, 'بسته ذخیره نشد. دوباره امتحان کن.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final input = widget.input;
    return Scaffold(
      appBar: AppBar(title: const Text('دریافت بسته و متن درخواست')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'بسته رو در جای امن ذخیره و باز کن. فایل‌های انتخابی و متن درخواست رو به هوش مصنوعی دلخواهت بده. پاسخ رو به درمیس برگردون تا برنامه‌ات رو ببینی.',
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
                title: const Text('افزودن عکس اصلی به بسته'),
                subtitle: const Text(
                  'تا ۲۰ مگابایت. ممکنه اطلاعات خصوصی مثل موقعیت مکانی همراه عکس باشه.',
                ),
              ),
            FilledButton(
              onPressed: busy ? null : () => export(false),
              child: const Text('ذخیره‌ی بسته'),
            ),
            OutlinedButton(
              onPressed: busy ? null : () => export(true),
              child: const Text('اشتراک‌گذاری'),
            ),
            OutlinedButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: input.prompt));
                if (context.mounted) notifyUser(context, 'متن کپی شد.');
              },
              child: const Text('کپی متن درخواست'),
            ),
            if (busy) const LinearProgressIndicator(),
            const Divider(height: 32),
            SelectableText(input.prompt),
            ExpansionTile(
              title: const Text('اطلاعات همراه درخواست'),
              children: [
                for (final entry in input.documents.entries)
                  SelectableText(entry.value),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
