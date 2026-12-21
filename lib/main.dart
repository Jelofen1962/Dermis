import 'dart:typed_data' show Float32List;
import 'dart:ui' as ui;
import 'dart:math' as math;
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'care.dart';
import 'elements.dart';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'advice_page.dart';
import 'ai_settings.dart';
import 'appearance.dart';

import 'history.dart';
import 'history_page.dart';
import 'maps.dart';
import 'patterns.dart';
import 'regions.dart';
import 'report.dart';
import 'report_page.dart';

part 'studio.dart';
part 'insights.dart';

void main() => runApp(const Dermis());

String guidance(
  List<double> face, [
  List<double> quality = const [],
  Map<Zone, Reading>? readings,
]) {
  final issue = retake(face, quality);
  if (issue != null) return issue;
  if (readings != null && unevenLight(readings)) {
    return 'Framing is acceptable. Asymmetric lighting may limit color comparisons. Retake facing soft, even light.';
  }
  if (quality.last < 100) return 'Well framed. Focus may limit fine detail.';
  if (quality.first < 65 || quality.first > 195) {
    return 'Well framed. Exposure may limit color comparisons.';
  }
  if (readings?[Zone.left] == null || readings?[Zone.right] == null) {
    return 'Well framed. Lighting balance could not be checked.';
  }
  return 'Well framed. No strong lighting imbalance detected.';
}

String? retake(List<double> face, List<double> quality) {
  if (face.isEmpty) return 'No face found. Try a brighter photo.';
  if (face.length > 4) return 'Choose a photo with just one person.';
  final [x, y, w, h] = face;
  if (w > .83 || h > .86) return 'Step back a little.';
  if (x < .03 ||
      y < .03 ||
      x + w > .97 ||
      y + h > .97 ||
      (x + w / 2 - .5).abs() > .13 ||
      (y + h / 2 - .5).abs() > .16) {
    return 'Move your face toward the center.';
  }
  if (h < .34) return 'Move closer to the camera.';
  if (quality.length != 2) return 'Try another photo to check image quality.';
  final [light, sharpness] = quality;
  if (light < 45) return 'Too dark. Face a window and try again.';
  if (light > 215) return 'Too bright. Move away from direct light.';
  if (sharpness < 60) return 'Looks soft. Hold steady and tap to focus.';
  return null;
}

class Dermis extends StatelessWidget {
  const Dermis({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: studioTheme(),
    locale: const Locale('fa'),
    supportedLocales: const [Locale('fa')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    builder: (_, child) => CanvasPage(child!),
    home: const Welcome(),
  );
}

class PhotoPage extends StatefulWidget {
  const PhotoPage({super.key});

  @override
  State<PhotoPage> createState() => _PhotoPageState();
}

class _PhotoPageState extends State<PhotoPage> {
  static const channel = MethodChannel('dermis/photo');
  Uint8List? preview;
  PhotoReport? report;
  SkinMap? skin;
  Map<Zone, Reading> readings = {};
  Zone? selected;
  bool original = false;
  PatternKind? pattern;

  List<Mark> matching(PatternKind kind) => [
    for (final entry in readings.entries)
      if (selected == null || selected == entry.key)
        for (final mark in entry.value.marks)
          if (mark.kind == kind) mark,
  ];

  Widget patternChip(PatternKind kind) {
    final available = readings.entries.any(
      (e) => (selected == null || selected == e.key) && e.value.available(kind),
    );
    final count = available ? matching(kind).length.toString() : '—';
    return ChoiceChip(
      label: Text('${patternNames[kind.index]} (${fa(count)})'),
      selected: pattern == kind && available,
      onSelected: available
          ? (active) => setState(() => pattern = active ? kind : null)
          : null,
    );
  }

  Future<Map<String, List<double>>> classify(Uint8List rgb) async {
    try {
      final raw = await channel.invokeMapMethod<String, dynamic>(
        'classify',
        rgb,
      );
      if (raw == null) return {};
      return {
        for (final entry in raw.entries)
          entry.key: (entry.value as List).cast<double>(),
      };
    } on PlatformException {
      return {};
    }
  }

  bool saved = false;

  int tab = 0;
  final care = Care.shared;
  final answers = <int, String>{};
  bool cancelled = false;
  bool scanning = false;
  double fraction = 0;
  String? problem;
  bool committing = false;
  @override
  void initState() {
    super.initState();
    channel.setMethodCallHandler((call) async {
      if (!mounted || !scanning || cancelled) return;
      if (call.method == 'powerStop') {
        cancel(true);
        return;
      }
      if (call.method == 'progress') {
        final part = call.arguments as int;
        setState(() {
          fraction = part / 100;
          stage = part < 30
              ? 'دارم نور و زاویه رو بررسی می‌کنم'
              : part < 50
              ? 'دارم ناحیه‌های پوستت رو پیدا می‌کنم'
              : 'دارم جزئیات رو از نزدیک می‌بینم';
        });
      }
    });
  }

  @override
  void dispose() {
    channel.setMethodCallHandler(null);
    super.dispose();
  }

  void clear() {
    preview = null;
    report = null;
    readings = {};
    selected = null;
    skin = null;
    pattern = null;
    original = false;
    saved = false;
  }

  void cancel([bool power = false]) {
    if (committing || cancelled) return;
    setState(() {
      cancelled = true;
      clear();
      stage = 'در حال پاک کردن این بررسی…';
      if (power) problem = powerNote;
    });
    channel.invokeMethod<void>('cancelScan');
  }

  Future<void> saveCurrent() async {
    if (saved || report == null) return;
    try {
      final store = await HistoryStore.open();
      await store.save(Analysis.capture(report!), '', preview);
      saved = true;
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ذخیره نشد. فضای آزاد گوشی رو بررسی کن.'),
          ),
        );
    }
  }

  void recommendations() {
    final page = AdvicePage(
      analysis: report == null ? null : Analysis.capture(report!),
      answers: report == null ? null : answers,
    );
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
  }

  Future<void> history() async {
    if (busy) return;
    setState(() => stage = 'در حال باز کردن تاریخچه…');
    try {
      final store = await HistoryStore.open();
      if (!mounted) return;
      setState(() => stage = null);
      await Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => HistoryPage(store)));
      final current = report;
      if (!mounted || !saved || current == null) return;
      final exists = await store.contains(current.time);
      if (mounted && report == current) setState(() => saved = exists);
    } catch (_) {
      if (!mounted) return;
      setState(() => stage = null);
      const bar = SnackBar(content: Text('تاریخچه باز نشد.'));
      ScaffoldMessenger.of(context).showSnackBar(bar);
    }
  }

  String? stage;
  bool get busy => stage != null;
  Future<void> choose([bool camera = false]) async {
    if (busy) return;
    answers.clear();
    setState(() {
      cancelled = false;
      problem = null;
      scanning = true;
      fraction = .05;
      stage = 'منتظر عکس توام';
    });
    try {
      final result = await channel.invokeMapMethod<String, dynamic>(
        camera ? 'camera' : 'choose',
      );
      if (!mounted || cancelled || result == null) return;
      clear();
      final faces = (result['faces'] as List).cast<double>();
      final quality = (result['quality'] as List).cast<double>();
      final issue = retake(faces, quality);
      final workerTimer = Stopwatch()..start();
      final map = faces.length == 4
          ? SkinMap.extract(
              Size(result['width'].toDouble(), result['height'].toDouble()),
              (result['points'] as List).cast<double>(),
              result['mask'] as Uint8List,
            )
          : null;
      if (map != null && issue == null) {
        setState(() {
          fraction = .72;
          stage = 'دارم رنگ و بافت پوستت رو می‌سنجم';
        });
      }
      final measured = map != null && issue == null
          ? await compute(measureScan, (
              boxes: result['detectorAvailable'] == true
                  ? result['spots'] as Float32List
                  : null,
              expected: map.expected,
              windowSkin: map.windowSkin!,
              coreCoverage: map.coreCoverage!,
              eyeSupport: map.eyeSupport,
              frontFacing: map.frontal,
              photo: (
                rgb: result['rgb'] as Uint8List,
                zones: map.zones,
                areas: map.areas,
                focus: quality[1],
                light: quality[0],
              ),
              detail: (
                parts: map.parts,
                gray: result['gray'] as Uint8List,
                width: result['detailWidth'] as int,
                height: result['detailHeight'] as int,
                eyeSpan:
                    map.eyeSpan *
                    (result['detailWidth'] as int) /
                    map.size.width,
              ),
            ))
          : <Zone, Reading>{};
      if (!mounted || cancelled) return;
      if (measured.length >= 3) {
        setState(() {
          fraction = .9;
          stage = 'نتیجه‌ات داره آماده می‌شه';
        });
      }
      final scores = measured.length >= 3
          ? await classify(result['rgb'] as Uint8List)
          : <String, List<double>>{};
      if (!mounted || cancelled) return;
      if (measured.isEmpty) {
        problem = photoHelp(issue);
        return;
      }
      readings = measured;
      skin = map;
      preview = result['preview'] as Uint8List;
      var message = guidance(faces, quality, measured);
      if (measured.isNotEmpty) {
        message +=
            ' Source ${result["originalWidth"]} × ${result["originalHeight"]}. Decoded ${result["detailWidth"]} × ${result["detailHeight"]}. Scan 1024 × 1024. Parser ${result["parserSide"]} × ${result["parserSide"]}.';
        if (result['detailWidth'] < 1024 || result['detailHeight'] < 1024) {
          message +=
              ' Low resolution limits fine detail. Choose the original file from storage.';
        }
        if (map?.eyeSupport != true) {
          message += ' Under-eye results withheld. Keep both eyes visible.';
        }
        if (result['detectorAvailable'] != true)
          message += ' Spot detector unavailable.';
      }
      report = measured.isEmpty
          ? null
          : PhotoReport(
              DateTime.now(),
              measured,
              message,
              scores,
              scan: {
                'image': {
                  'originalWidth': result['originalWidth'],
                  'originalHeight': result['originalHeight'],
                  'decodedWidth': result['detailWidth'],
                  'decodedHeight': result['detailHeight'],
                  'faceLocator': [result['width'], result['height']],
                  'parserSide': result['parserSide'],
                  'orientation':
                      'Upright image, origin top left, x right, y down. Left means image left.',
                },
                'qualityMetrics': {
                  'laplacianVariance160': quality[1],
                  'meanGray160': quality[0],
                  'noseOffsetEyeDistances': map!.frame.nose.dx,
                  'eyeDistancePx':
                      map.eyeSpan * result['detailWidth'] / map.size.width,
                  'eyeMaskSupport': map.eyeSupport,
                  'cheekLightnessGap':
                      measured[Zone.left] != null &&
                          measured[Zone.right] != null
                      ? (measured[Zone.left]!.color.l -
                                measured[Zone.right]!.color.l)
                            .abs()
                      : null,
                  'repeatabilityICC': null,
                },
                'detectorAvailable': result['detectorAvailable'],
                'processingMs':
                    (result['nativeMs'] as int) +
                    workerTimer.elapsedMilliseconds,
              },
            );
      if (await channel.invokeMethod<bool>('powerSaver') == true) {
        cancel(true);
        return;
      }
      if (!mounted || cancelled) return;
      setState(() {
        committing = true;
        stage = 'آماده شد';
        fraction = 1;
      });
      if (care.autoSave) await saveCurrent();
      tab = 0;
    } on PlatformException catch (e) {
      if (!cancelled)
        problem = e.code == 'power'
            ? powerNote
            : 'عکس باز نشد. یک عکس دیگه انتخاب کن.';
    } catch (_) {
      if (!cancelled) problem = 'این بار نشد. یک عکس روشن و واضح امتحان کن.';
    } finally {
      if (cancelled || problem != null) {
        clear();
        answers.clear();
      }
      try {
        await channel.invokeMethod('endScan', preview == null);
      } on PlatformException catch (_) {}
      if (mounted)
        setState(() {
          stage = null;
          scanning = false;
          committing = false;
        });
    }
  }

  void showPage(Widget page) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
  void edit() => showPage(ProfileEditor(finish: () => Navigator.pop(context)));
  Widget avatar() => GestureDetector(
    onTap: edit,
    child: CircleAvatar(
      radius: 26,
      backgroundColor: lilac,
      backgroundImage: care.avatar == null ? null : MemoryImage(care.avatar!),
      child: care.avatar == null
          ? const Icon(CupertinoIcons.person, color: ink)
          : null,
    ),
  );
  Widget home() {
    final done = care.done[dayKey(DateTime.now())] ?? <int>{};
    final steps = care.steps;
    final progress = steps.isEmpty ? 0.0 : done.length / steps.length;
    final next = steps.indexed
        .where((e) => !done.contains(e.$1))
        .firstOrNull
        ?.$2;
    void calendar() => setState(() => tab = 1);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 122),
      children: [
        Rise(
          Row(
            children: [
              Expanded(
                child: Text(
                  'سلام،\n${care.name}',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: titleStyle.copyWith(
                    fontSize: MediaQuery.sizeOf(context).width < 360 ? 27 : 32,
                    height: 1.35,
                  ),
                ),
              ),
              IconButton(
                onPressed: calendar,
                tooltip: 'یادآورها',
                icon: Icon(
                  care.reminders.any((v) => v >= 0)
                      ? CupertinoIcons.bell_fill
                      : CupertinoIcons.bell,
                ),
              ),
              avatar(),
            ],
          ),
        ),
        gap,
        if (problem != null) ...[
          panel([Text(problem!, style: sub)]),
          gap,
        ],
        Rise(
          panel([
            Row(
              children: [
                Ring(progress, size: 82),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${fa(done.length)} از ${fa(steps.length)} قدم امروز',
                        style: hint,
                      ),
                      Text(
                        next == null ? 'برای امروز تموم شد' : fa(next.product),
                        style: sub,
                      ),
                      Text(
                        next == null
                            ? 'به خودت وقت دادی.'
                            : 'قدم بعدی • ${times[next.period]}',
                        style: hint,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            gap,
            FilledButton.icon(
              onPressed: calendar,
              icon: const Icon(CupertinoIcons.check_mark_circled),
              label: const Text('دیدن برنامه‌ی امروز'),
            ),
          ]),
          delay: 50,
        ),
        const SizedBox(height: 10),
        Rise(
          panel([
            Row(
              children: [
                Expanded(
                  flex: 6,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('یه شروع قشنگ', style: sub),
                      const Text('رو به نور، بدون فیلتر', style: hint),
                      const SizedBox(height: 10),
                      TextButton.icon(
                        style: TextButton.styleFrom(backgroundColor: lilac),
                        onPressed: () => choose(true),
                        icon: const Icon(CupertinoIcons.camera, size: 20),
                        label: const Text('عکس بگیر'),
                      ),
                      TextButton.icon(
                        onPressed: () => choose(),
                        icon: const Icon(CupertinoIcons.photo, size: 19),
                        label: const Text('انتخاب از گالری'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 4,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.asset(
                      'art/portrait.png',
                      height: 170,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ],
            ),
          ], pad: 12),
          delay: 110,
        ),
        const SizedBox(height: 10),
        Rise(
          panel([
            Row(
              children: [
                const Expanded(child: Text('روتین من', style: sub)),
                Text('${fa((progress * 100).round())}٪', style: sub),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: progress,
              minHeight: 5,
              backgroundColor: const Color(0xffe5e1e6),
              color: const Color(0xff9076ac),
              borderRadius: BorderRadius.circular(6),
            ),
            gap,
            LayoutBuilder(
              builder: (_, box) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (i, step) in steps.indexed)
                      SizedBox(
                        width: math.max(
                          MediaQuery.textScalerOf(context).scale(62),
                          box.maxWidth / 5,
                        ),
                        child: Semantics(
                          button: true,
                          label: step.product,
                          child: InkWell(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              if (!done.remove(i)) done.add(i);
                              care.done[dayKey(DateTime.now())] = done;
                              care.save(context);
                            },
                            child: Column(
                              children: [
                                AnimatedContainer(
                                  duration: motion(context),
                                  padding: const EdgeInsets.all(9),
                                  decoration: BoxDecoration(
                                    color: done.contains(i)
                                        ? lilac
                                        : Colors.transparent,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    done.contains(i)
                                        ? CupertinoIcons.check_mark
                                        : careIcon(step.kind),
                                    size: 21,
                                  ),
                                ),
                                Text(
                                  switch (step.kind) {
                                    'cleanser' => 'پاک‌سازی',
                                    'cream' => 'رطوبت',
                                    'serum' => 'سرم',
                                    'spf' => 'ضدآفتاب',
                                    _ => 'مراقبت',
                                  },
                                  style: const TextStyle(fontSize: 12),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ], pad: 12),
          delay: 150,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (int i = 0; i < 2; i++)
              Expanded(
                child: Padding(
                  padding: EdgeInsetsDirectional.only(
                    end: i == 0 ? 5 : 0,
                    start: i == 0 ? 0 : 5,
                  ),
                  child: InkWell(
                    onTap: () {
                      startPeriod = i;
                      calendar();
                    },
                    child: panel([
                      Row(
                        children: [
                          Icon(
                            i == 0
                                ? CupertinoIcons.sun_max
                                : CupertinoIcons.moon,
                            size: 20,
                          ),
                          const SizedBox(width: 6),
                          Text(times[i], style: sub),
                        ],
                      ),
                      Text(
                        '${fa(steps.where((s) => s.period == i).length)} مرحله',
                        style: hint,
                      ),
                    ], color: i == 0 ? sand : lilac),
                  ),
                ),
              ),
          ],
        ),
        gap,
        TextButton.icon(
          onPressed: recommendations,
          icon: const Icon(CupertinoIcons.wand_stars),
          label: Text(
            care.active == null ? 'برنامه‌ی مخصوص پوستت' : 'چرا این محصولات؟',
          ),
        ),
      ],
    );
  }

  int? startPeriod;
  Widget result() {
    final r = report!;
    final usable = readings.length;
    return ListView(
      padding: const EdgeInsets.only(bottom: 125),
      children: [
        ClipRRect(
          borderRadius: const BorderRadius.vertical(
            bottom: Radius.circular(36),
          ),
          child: ColoredBox(
            color: ink,
            child: Stack(
              children: [
                AspectRatio(
                  aspectRatio: skin!.size.aspectRatio.clamp(.65, 1.4),
                  child: CustomPaint(
                    foregroundPainter: original
                        ? null
                        : SkinOverlay(
                            skin!,
                            selected,
                            pattern == null ? null : matching(pattern!),
                          ),
                    child: Image.memory(preview!, fit: BoxFit.contain),
                  ),
                ),
                if (!original)
                  const PositionedDirectional(
                    start: 0,
                    end: 0,
                    top: 0,
                    height: 126,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.black87, Colors.transparent],
                          ),
                        ),
                        child: Center(
                          child: Text(
                            'پوست تو',
                            style: TextStyle(
                              fontFamily: 'Alexandria',
                              fontSize: 23,
                              color: Colors.white,
                              fontVariations: [ui.FontVariation('wght', 700)],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (!original && pattern == null)
                  Positioned.fill(
                    child: Callouts(
                      skin!,
                      readings,
                      (zone) => setState(
                        () => selected = selected == zone ? null : zone,
                      ),
                    ),
                  ),
                Positioned(
                  top: 14,
                  left: 14,
                  right: 14,
                  child: Row(
                    children: [
                      IconButton.filled(
                        tooltip: 'برگشت به خانه',
                        onPressed: () {
                          channel.invokeMethod('forgetPhoto');
                          setState(clear);
                        },
                        icon: const Icon(CupertinoIcons.arrow_right),
                      ),
                      const Spacer(),
                      FilledButton.tonalIcon(
                        onPressed: () => setState(() => original = !original),
                        icon: const Icon(CupertinoIcons.eye),
                        label: Text(original ? 'نمایش نقشه' : 'عکس اصلی'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('نگاهی به پوستت', style: titleStyle),
              gap,
              ScanFacts(readings),
              gap,
              Text(
                'از ۵ ناحیه، ${fa(usable)} ناحیه قابل بررسی بود. این تصویر برای شناخت ظاهری پوستته و تشخیص پزشکی نیست.',
                style: hint,
              ),
              if (r.colorLimited)
                const Text(
                  'نور دو طرف صورت یکسان نیست. برای مقایسه‌ی رنگ دوباره در نور یکدست عکس بگیر.',
                ),
              if (r.scan['detectorAvailable'] != true)
                const Text('این بار تشخیص نقاط در دسترس نبود.'),
              gap,
              if (!original) ...[
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ChoiceChip(
                        label: const Text('همه'),
                        selected: selected == null,
                        onSelected: (_) => setState(() => selected = null),
                      ),
                      for (final zone in readings.keys)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(start: 6),
                          child: ChoiceChip(
                            label: Text(zonesFa[zone.index]),
                            avatar: CircleAvatar(backgroundColor: zone.color),
                            selected: selected == zone,
                            onSelected: (on) => setState(() {
                              selected = on ? zone : null;
                              pattern = null;
                            }),
                          ),
                        ),
                    ],
                  ),
                ),
                gap,
                panel([
                  const Text('روی عکس چی ببینم؟', style: sub),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final k in [
                        PatternKind.fused,
                        PatternKind.red,
                        PatternKind.pigment,
                        PatternKind.texture,
                      ])
                        patternChip(k),
                    ],
                  ),
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: const Text('لایه‌های بیشتر'),
                    children: [
                      Wrap(
                        spacing: 6,
                        children: [
                          for (final k in PatternKind.values)
                            if (![
                              PatternKind.fused,
                              PatternKind.red,
                              PatternKind.pigment,
                              PatternKind.texture,
                            ].contains(k))
                              patternChip(k),
                        ],
                      ),
                    ],
                  ),
                  const Text(
                    'عددها تعداد نشانه‌های روی عکس هستن. ممکنه یک نشونه توی چند لایه دیده بشه.',
                    style: hint,
                  ),
                ]),
                gap,
              ],
              FilledButton.icon(
                onPressed: recommendations,
                icon: const Icon(CupertinoIcons.wand_stars),
                label: const Text('راهنمای هوش مصنوعی'),
              ),
              gap,
              panel([
                ListTile(
                  leading: const Icon(CupertinoIcons.square_stack_3d_up),
                  title: const Text('نقشه‌ها و مقایسه با عکس'),
                  onTap: () => showPage(MapViewer(preview!, skin!, readings)),
                ),
                ListTile(
                  leading: const Icon(CupertinoIcons.doc_text),
                  title: const Text('جزئیات بررسی و گزارش \u2066PDF\u2069'),
                  onTap: () => showPage(ReportPage(r)),
                ),
                ListTile(
                  leading: Icon(
                    saved ? CupertinoIcons.check_mark : CupertinoIcons.bookmark,
                  ),
                  title: Text(
                    saved ? 'ذخیره شد • دیدن تاریخچه' : 'ذخیره‌ی عکس و نتیجه',
                  ),
                  onTap: saved
                      ? history
                      : () async {
                          setState(() => stage = 'در حال ذخیره');
                          await saveCurrent();
                          if (mounted) setState(() => stage = null);
                        },
                ),
              ], pad: 6),
            ],
          ),
        ),
      ],
    );
  }

  Widget settings() => ListView(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 130),
    children: [
      Text('فضای من', style: titleStyle.copyWith(fontFamily: 'Vazirmatn')),
      gap,
      panel([
        ListTile(
          leading: avatar(),
          title: Text(care.name, style: sub),
          subtitle: const Text('ویرایش اسم و عکس'),
          onTap: edit,
        ),
        const AiLink(),
        SwitchListTile(
          title: const Text('ذخیره‌ی خودکار تاریخچه'),
          subtitle: const Text('عکس و نتیجه روی این گوشی'),
          value: care.autoSave,
          onChanged: (v) {
            care.autoSave = v;
            care.save(context);
          },
        ),
        ListTile(
          onTap: recommendations,
          title: const Text('توضیحات و محصولات پیشنهادی'),
          trailing: const Icon(CupertinoIcons.chevron_left),
        ),
      ], pad: 6),
      gap,
      panel([
        const Text('پشت آینه‌ی درمیس', style: sub),
        gap,
        const Text(
          'اول مدل تشخیص چهره، جای چشم‌ها و زاویه‌ی صورتت رو پیدا می‌کنه. مدل بعدی که با نمونه‌های برچسب‌خورده آموزش دیده، پوست رو از مو، چشم و لب جدا می‌کنه. بعد یک نمای کامل و چهار نمای نزدیک بررسی می‌شن تا یک نقطه چند بار شمرده نشه.\n\nدرمیس رنگ هر بخش رو با اطراف خودش می‌سنجه. نور، آرایش و کیفیت دوربین می‌تونن نتیجه رو تغییر بدن. این مدل‌ها آزمایشی‌ان و جای نظر پزشک رو نمی‌گیرن.',
          style: hint,
        ),
      ]),
      gap,
      panel([
        const Text('از طرف من، برای تو', style: sub),
        gap,
        const Text(
          'درمیس رو ساختم تا نگاه کردن به پوستت، لحظه‌ای برای رسیدگی به خودت باشه. قرار نیست هر روز شبیه دیروز باشی. با خودت مهربون باش.',
          style: TextStyle(fontFamily: 'Markazi', fontSize: 22, height: 1.6),
        ),
        gap,
        const Text('با مهر، \u2066Jelofen\u2069', style: sub),
      ], color: lilac),
    ],
  );
  Widget processing() => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(30),
      child: Column(
        children: [
          if (scanning && fraction >= .12 && !cancelled)
            const Orbit()
          else
            const Icon(CupertinoIcons.viewfinder, size: 56),
          gap,
          Semantics(
            liveRegion: true,
            child: Text(stage!, style: sub, textAlign: TextAlign.center),
          ),
          gap,
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: fraction),
            duration: motion(context),
            builder: (_, v, child) => LinearProgressIndicator(
              value: scanning ? v : null,
              minHeight: 11,
              borderRadius: BorderRadius.circular(20),
              color: violet,
              backgroundColor: Colors.white,
            ),
          ),
          if (scanning) ...[
            gap,
            Text('${fa((fraction * 100).round())}٪', style: titleStyle),
            if (scanning && fraction >= .12 && !cancelled) ...[
              gap,
              Questions(answers),
            ],
            gap,
            if (!committing)
              TextButton(
                onPressed: cancelled ? null : () => cancel(),
                child: const Text('لغو و پاک کردن این بررسی'),
              ),
          ],
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: care,
    builder: (_, child) {
      final current = tab == 0 && report != null;
      return PopScope(
        canPop: !busy && tab == 0 && !current,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop || busy) return;
          if (tab != 0) {
            setState(() => tab = 0);
          } else {
            channel.invokeMethod('forgetPhoto');
            setState(clear);
          }
        },
        child: Scaffold(
          body: SafeArea(
            child: busy
                ? processing()
                : Stack(
                    children: [
                      Positioned.fill(
                        child: AnimatedSwitcher(
                          duration: motion(context),
                          child: KeyedSubtree(
                            key: ValueKey((tab, current)),
                            child: tab == 1
                                ? Routine(initial: startPeriod)
                                : tab == 2
                                ? settings()
                                : current
                                ? result()
                                : home(),
                          ),
                        ),
                      ),
                      PositionedDirectional(
                        bottom: 12,
                        start: 16,
                        end: 16,
                        child: Center(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(42),
                            child: BackdropFilter(
                              filter: ui.ImageFilter.blur(
                                sigmaX: 16,
                                sigmaY: 16,
                              ),
                              child: Container(
                                constraints: const BoxConstraints(
                                  maxWidth: 420,
                                ),
                                color: Colors.white.withAlpha(205),
                                padding: const EdgeInsets.all(6),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceEvenly,
                                  children: [
                                    for (final (i, e) in const [
                                      (CupertinoIcons.house, 'خانه'),
                                      (CupertinoIcons.calendar, 'تقویم'),
                                      (CupertinoIcons.clock, 'تاریخچه'),
                                      (CupertinoIcons.wand_stars, 'راهنما'),
                                      (CupertinoIcons.person, 'من'),
                                    ].indexed)
                                      Flexible(
                                        flex:
                                            (i == 0 && tab == 0 ||
                                                i == 1 && tab == 1 ||
                                                i == 4 && tab == 2)
                                            ? 2
                                            : 1,
                                        child: Builder(
                                          builder: (_) {
                                            final active =
                                                i == 0 && tab == 0 ||
                                                i == 1 && tab == 1 ||
                                                i == 4 && tab == 2;
                                            return Tooltip(
                                              message: e.$2,
                                              child: InkWell(
                                                borderRadius:
                                                    BorderRadius.circular(40),
                                                onTap: () {
                                                  HapticFeedback.selectionClick();
                                                  if (i == 0 && current) {
                                                    channel.invokeMethod(
                                                      'forgetPhoto',
                                                    );
                                                    setState(clear);
                                                  } else if (i == 2) {
                                                    history();
                                                  } else if (i == 3) {
                                                    recommendations();
                                                  } else {
                                                    setState(() {
                                                      startPeriod = null;
                                                      tab = i == 4 ? 2 : i;
                                                    });
                                                  }
                                                },
                                                child: AnimatedContainer(
                                                  duration: motion(context),
                                                  height: 50,
                                                  decoration: BoxDecoration(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          40,
                                                        ),
                                                    color: active
                                                        ? ink
                                                        : Colors.white,
                                                  ),
                                                  child: Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    children: [
                                                      Icon(
                                                        e.$1,
                                                        size: 22,
                                                        color: active
                                                            ? Colors.white
                                                            : ink,
                                                      ),
                                                      if (active)
                                                        Flexible(
                                                          child: Text(
                                                            ' ${e.$2}',
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style:
                                                                const TextStyle(
                                                                  color: Colors
                                                                      .white,
                                                                ),
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      );
    },
  );
}

const powerNote = 'برای بررسی عکس، اول حالت ذخیره‌ی باتری رو خاموش کن.';
const zonesFa = ['پیشانی', 'گونه‌ی چپ', 'گونه‌ی راست', 'بینی', 'چانه'];
const patternNames = [
  'نقاط ترکیبی',
  'نقاط مدل',
  'قرمزی',
  'نقاط تیره',
  'خطوط',
  'بافت',
  'درخشش',
  'منافذ',
  'فرورفتگی',
  'تغییر رنگ',
  'زیر چشم',
];
String photoHelp(String? issue) {
  if (issue == null)
    return 'عکس واضح‌تری از روبه‌رو، بدون سایه و با چشم‌های باز بگیر.';
  if (issue.startsWith('No face'))
    return 'صورت پیدا نشد. یک عکس روشن از روبه‌رو بگیر.';
  if (issue.contains('one person'))
    return 'عکسی انتخاب کن که فقط خودت توش باشی.';
  if (issue.contains('soft'))
    return 'عکس کمی تاره. دوربین رو ثابت نگه دار و روی صورتت فوکوس کن.';
  if (issue.contains('dark') || issue.contains('bright'))
    return 'کنار پنجره و دور از نور مستقیم دوباره امتحان کن.';
  return 'صورتت رو وسط قاب جا بده، طوری که پیشانی و چانه دیده بشن.';
}
