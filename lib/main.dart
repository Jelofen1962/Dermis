import 'dart:typed_data' show Float32List;
import 'dart:ui' as ui;
import 'dart:math' as math;
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:path_drawing/path_drawing.dart' show parseSvgPathData;
import 'package:shamsi_date/shamsi_date.dart' show Jalali;
import 'advice.dart';
import 'care.dart';
import 'skin_profile.dart';
import 'elements.dart';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'advice_page.dart';
import 'appearance.dart';

import 'history.dart';
import 'history_page.dart';
import 'maps.dart';
import 'models.dart';
import 'mirror.dart';
import 'patterns.dart';
import 'regions.dart';
import 'report.dart';
import 'report_page.dart';

part 'studio.dart';
part 'bloom.dart';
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
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: Care.shared.dark,
    builder: (_, dark, __) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: studioTheme(),
      locale: const Locale('fa'),
      supportedLocales: const [Locale('fa')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (_, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
            .copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: paper,
            ),
        child: CanvasPage(child!),
      ),
      home: const Welcome(),
    ),
  );
}

// Only the small picker result travels through the UI isolate. Decode the
// native payload here, then transfer ownership of the final result on exit.
Future<
  ({
    SkinMap? map,
    PhotoReport? report,
    Analysis? analysis,
    HeatSamples? samples,
    Uint8List? preview,
    String? issue,
  })
>
_readScan(ui.RootIsolateToken token) async {
  BackgroundIsolateBinaryMessenger.ensureInitialized(token);
  const channel = MethodChannel('dermis/photo');
  Future<Map<String, List<double>>> classify() async {
    try {
      final raw = await channel.invokeMapMethod<String, dynamic>('classify');
      if (raw == null) return {};
      return {
        for (final entry in raw.entries)
          entry.key: (entry.value as List).cast<double>(),
      };
    } on PlatformException {
      return {};
    }
  }

  final result = (await channel.invokeMapMethod<String, dynamic>('takeScan'))!;
  final faces = (result['faces'] as List).cast<double>();
  final quality = (result['quality'] as List).cast<double>();
  final issue = retake(faces, quality);
  final workerTimer = Stopwatch()..start();
  final map = faces.length == 4 && issue == null
      ? extractSkin((
          Size(result['width'].toDouble(), result['height'].toDouble()),
          (result['points'] as List).cast<double>(),
          result['mask'] as Uint8List,
        ))
      : null;

  final measured = map != null && issue == null
      ? measureScan((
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
                map.eyeSpan * (result['detailWidth'] as int) / map.size.width,
          ),
        ))
      : <Zone, Reading>{};

  if (measured.isEmpty || map == null)
    return (
      map: null,
      report: null,
      analysis: null,
      samples: null,
      preview: null,
      issue: issue,
    );
  final scores = measured.length >= 3
      ? await classify()
      : <String, List<double>>{};
  var message = guidance(faces, quality, measured);
  if (measured.isNotEmpty) {
    message +=
        ' Source ${result["originalWidth"]} × ${result["originalHeight"]}. Decoded ${result["detailWidth"]} × ${result["detailHeight"]}. Scan 1024 × 1024. Parser ${result["parserSide"]} × ${result["parserSide"]}.';
    if (result['detailWidth'] < 1024 || result['detailHeight'] < 1024) {
      message +=
          ' Low resolution limits fine detail. Choose the original file from storage.';
    }
    if (map.eyeSupport != true) {
      message += ' Under-eye results withheld. Keep both eyes visible.';
    }
    if (result['detectorAvailable'] != true)
      message += ' Spot detector unavailable.';
  }
  final report = PhotoReport(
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
        'noseOffsetEyeDistances': map.frame.nose.dx,
        'eyeDistancePx': map.eyeSpan * result['detailWidth'] / map.size.width,
        'eyeMaskSupport': map.eyeSupport,
        'cheekLightnessGap':
            measured[Zone.left] != null && measured[Zone.right] != null
            ? (measured[Zone.left]!.color.l - measured[Zone.right]!.color.l)
                  .abs()
            : null,
        'repeatabilityICC': null,
      },
      'detectorAvailable': result['detectorAvailable'],
      'processingMs':
          (result['nativeMs'] as int) + workerTimer.elapsedMilliseconds,
    },
  );

  return (
    map: map,
    report: report,
    analysis: Analysis.capture(report),
    samples: HeatSamples(map.parts, measured),
    preview: result['preview'] as Uint8List,
    issue: issue,
  );
}

// A checkmark updates only the visible routine view. Offstage views
// consume the newest state on their next activation.
class _CareView extends StatefulWidget {
  const _CareView(this.content);
  final Widget Function() content;
  @override
  State<_CareView> createState() => _CareViewState();
}

class _CareViewState extends State<_CareView> {
  Widget? current;
  bool active = false;
  void changed() {
    current = null;
    if (active) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    Care.shared.addListener(changed);
  }

  @override
  void dispose() {
    Care.shared.removeListener(changed);
    super.dispose();
  }

  @override
  void didUpdateWidget(_CareView oldWidget) {
    super.didUpdateWidget(oldWidget);
    current = null;
  }

  @override
  Widget build(BuildContext context) {
    active = TickerMode.of(context);
    return current ??= widget.content();
  }
}

class PhotoPage extends StatefulWidget {
  final bool loadLatest;
  const PhotoPage({super.key, this.loadLatest = false});

  @override
  State<PhotoPage> createState() => _PhotoPageState();
}

class _PhotoPageState extends State<PhotoPage> {
  static const channel = MethodChannel('dermis/photo');
  Uint8List? preview;
  PhotoReport? report;
  Analysis? captured;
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

  void changeLayer({Zone? zone, PatternKind? layer}) {
    setState(() {
      selected = zone;
      pattern = layer;
      original = false;
    });
    rememberPhoto();
  }

  void rememberPhoto() {
    final state = care.resume;
    if (report != null && !saved) return;
    state.photoId = captured?.id ?? latest?.analysis?.id;
    state.zone = selected?.index;
    state.metric = metric;
    state.checkpoint();
  }

  Widget layers(Analysis analysis) {
    if (skin == null) {
      final zones = Zone.values
          .where((z) => analysis.values.containsKey(z.label))
          .toList();
      return LayerPicker(
        zones: zones,
        selected: selected,
        pattern: null,
        counts: const {},
        selectZone: (z) => changeLayer(zone: z),
        selectPattern: (_) {},
      );
    }
    final counts = <PatternKind, int?>{
      for (final kind in PatternKind.values)
        kind:
            readings.entries.any(
              (e) =>
                  (selected == null || e.key == selected) &&
                  e.value.available(kind),
            )
            ? 0
            : null,
    };
    for (final e in readings.entries) {
      if (selected != null && e.key != selected) continue;
      for (final mark in e.value.marks) {
        if (counts[mark.kind] != null)
          counts[mark.kind] = counts[mark.kind]! + 1;
      }
    }
    return LayerPicker(
      zones: readings.keys.toList(),
      selected: selected,
      pattern: pattern,
      counts: counts,
      selectZone: (z) => changeLayer(zone: z),
      selectPattern: (k) => changeLayer(zone: selected, layer: k),
    );
  }

  HeatSamples? samples;
  bool saved = false;
  HistoryEntry? latest;
  ({String id, Guide guide, Uint8List bytes})? liveOnline;
  int metric = 1;
  final masks = <ui.Path, ui.Image>{};
  void releaseMasks() {
    for (final image in masks.values) {
      image.dispose();
    }
    masks.clear();
  }

  final pages = <int, Widget>{};
  Object? homeKey, photoKey;

  Widget tabs() {
    final h = (
      night,
      liveOnline,
      latest,
      preview,
      report,
      problem,
      dayKey(DateTime.now()),
    );
    final p = (
      night,
      liveOnline,
      latest,
      preview,
      report,
      saved,
      original,
      pattern,
      selected,
      metric,
    );
    if (h != homeKey) {
      pages.remove(0);
      homeKey = h;
    }
    if (p != photoKey) {
      pages.remove(2);
      photoKey = p;
    }
    pages.putIfAbsent(
      tab,
      () => switch (tab) {
        0 => ResumeScroll('home', _CareView(home)),
        1 => calendarPage(),
        _ => ResumeScroll('photo', result()),
      },
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        for (int i = 0; i < 3; i++)
          Offstage(
            offstage: i != tab,
            child: TickerMode(
              enabled: i == tab,
              child: _TabEntrance(
                selected: i == tab,
                child: pages[i] ?? const SizedBox.shrink(),
              ),
            ),
          ),
      ],
    );
  }

  Widget calendarPage({int? period, bool alarm = false}) => ResumeScroll(
    'routine',
    _CareView(() => Routine(initial: period, showReminders: alarm)),
  );
  int latestRequest = 0;
  Future<void> refreshLatest() async {
    final request = ++latestRequest;
    HistoryEntry? entry;
    try {
      entry = await (await HistoryStore.open()).latest(withPhoto: true);
    } catch (_) {}
    if (!mounted || request != latestRequest) return;
    setState(() {
      latest = entry;
      if (report == null) {
        selected = null;
        metric = 1;
      }
      if (report == null &&
          entry?.analysis != null &&
          care.resume.photoId == entry!.analysis!.id) {
        metric = care.resume.metric;
        selected = Zone.values
            .where(
              (z) =>
                  z.index == care.resume.zone &&
                  entry!.analysis!.values.containsKey(z.label),
            )
            .firstOrNull;
      }
    });
  }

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
    if (widget.loadLatest) {
      tab = care.resume.tab;
      refreshLatest();
      final route = care.resume.route;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (route == 'settings') openSettings();
        if (route == 'profile') edit();
        if (route == 'history') history();
        if (route == 'guide') recommendations();
      });
    }
    channel.setMethodCallHandler((call) async {
      if (!mounted || !scanning || cancelled) return;
      if (call.method == 'powerStop') {
        cancel(true);
        return;
      }
      if (call.method == 'scanThumbnail') {
        setState(() => scanThumbnail = call.arguments as Uint8List);
        return;
      }
      if (call.method == 'progress') {
        final part = call.arguments as int;
        if (part / 100 <= fraction) return;
        setState(() {
          fraction = part / 100;
          stage = part >= 90
              ? 'نتیجه‌ی شما به‌زودی آماده می‌شود'
              : part < 30
              ? 'در حال بررسی نور و زاویه‌ی عکس'
              : part < 50
              ? 'در حال شناسایی نواحی پوست'
              : 'در حال بررسی جزئیات عکس';
        });
      }
    });
  }

  @override
  void dispose() {
    releaseMasks();
    channel.setMethodCallHandler(null);
    super.dispose();
  }

  void clear() {
    releaseMasks();
    pages.remove(2);
    photoKey = null;
    preview = null;
    report = null;
    captured = null;
    samples = null;
    readings = {};
    selected = null;
    skin = null;
    pattern = null;
    metric = 1;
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
    if (saved || captured == null) return;
    try {
      final store = await HistoryStore.open();
      final current = captured!;
      final previous = await store.replaceCandidate(current.time);
      if (!mounted) return;
      final replace =
          previous != null &&
          await askReplace(
            context,
            previous,
            care.guides.containsKey(previous.analysis!.id),
          );
      if (!mounted || captured != current) return;
      await store.save(current, replace ? previous.name : '', preview);
      saved = true;
      care.resume.record(current.id, answers);
      if (replace) {
        try {
          await care.deleteScan(store, previous);
        } catch (_) {
          if (mounted)
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'بررسی جدید ذخیره شد. حذف اطلاعات قبلی کامل نشد؛ لطفاً تاریخچه را بررسی کنید.',
                ),
              ),
            );
        }
      }
      rememberPhoto();
      await refreshLatest();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ذخیره نشد. فضای آزاد گوشی را بررسی کنید.'),
          ),
        );
    }
  }

  void recommendations() {
    final map = skin;
    final anchors = <String, Offset>{};
    if (map != null) {
      for (final zone in [Zone.left, Zone.right, Zone.forehead, Zone.nose]) {
        final center = map.paths[zone]?.getBounds().center;
        if (center == null || !readings.containsKey(zone)) continue;
        final key = zone == Zone.left || zone == Zone.right
            ? 'cheek'
            : zone.name;
        anchors.putIfAbsent(
          key,
          () => Offset(center.dx / map.size.width, center.dy / map.size.height),
        );
      }
    }
    final page = AdvicePage(
      analysis: captured,
      anchors: anchors,

      preview: preview,
      answers: report == null ? null : answers,
    );
    openSection('guide', page);
  }

  Future<void> openSection(String name, Widget page) async {
    final prior = care.resume.route;
    care.resume.route = name;
    care.resume.checkpoint();
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => page),
    );
    if (!mounted) return;
    care.resume.route = prior == name ? '' : prior;
    care.resume.checkpoint();
  }

  bool openingHistory = false;
  Future<void> history() async {
    if (busy || openingHistory) return;
    openingHistory = true;
    try {
      final store = await HistoryStore.open();
      if (!mounted) return;
      await openSection('history', HistoryPage(store));
      await refreshLatest();
      if (mounted &&
          liveOnline != null &&
          !care.guides.containsKey(liveOnline!.id))
        setState(() => liveOnline = null);
      final current = report;
      if (!mounted || !saved || current == null) return;
      final exists = await store.contains(current.time);
      if (mounted && report == current)
        setState(() {
          saved = exists;
          if (!exists) {
            channel.invokeMethod<void>("forgetPhoto");
            clear();
          }
        });
    } catch (_) {
      if (!mounted) return;
      const bar = SnackBar(content: Text('تاریخچه باز نشد.'));
      ScaffoldMessenger.of(context).showSnackBar(bar);
    } finally {
      openingHistory = false;
    }
  }

  Uint8List? scanThumbnail;
  String? stage;
  bool get busy => stage != null;
  bool preparing = false;
  Future<void> choose([bool camera = false, Uint8List? rescan]) async {
    if (busy || openingHistory || preparing) return;
    preparing = true;
    try {
      final mode = rescan == null ? await prepareScan(context) : ScanMode.smart;
      if (mode == null || !mounted) return;
      if (mode == ScanMode.online) {
        if (await channel.invokeMethod<bool>('powerSaver') == true) {
          if (mounted) setState(() => problem = powerNote);
          return;
        }
        final photo = await channel.invokeMethod<Uint8List>(
          camera ? 'onlineCamera' : 'onlineGallery',
        );
        if (mounted && photo != null) {
          await openSection(
            'online',
            AdvicePage(
              onlinePhoto: photo,
              onReady: (id, guide) {
                if (!mounted) return;
                setState(() {
                  liveOnline = (id: id, guide: guide, bytes: photo);
                  care.resume.offsets.remove('photo');
                  pages.remove(2);
                  problem = null;
                });
              },
              onSmart: () {
                rescan = photo;
              },
            ),
          );
        }
        if (rescan == null || !mounted) return;
      }
    } catch (_) {
      if (mounted)
        setState(() => problem = 'بررسی شروع نشد. دوباره تلاش کنید.');
      return;
    } finally {
      preparing = false;
    }

    answers.clear();
    setState(() {
      cancelled = false;
      problem = null;
      pages.clear();
      scanning = true;
      fraction = .05;
      stage = rescan == null ? 'در انتظار انتخاب عکس' : 'آماده‌سازی اسکن عمیق';
    });
    try {
      final picked = await channel.invokeMethod<bool>(
        rescan == null ? (camera ? 'camera' : 'choose') : 'rescan',
        rescan,
      );
      if (!mounted || cancelled || picked != true) return;
      clear();
      setState(() {
        fraction = .72;
        stage = 'در حال بررسی رنگ و بافت پوست';
      });
      final scan = await compute(_readScan, ui.RootIsolateToken.instance!);
      if (!mounted || cancelled) return;
      if (scan.report == null) {
        problem = photoHelp(scan.issue);
        return;
      }
      report = scan.report;
      readings = report!.readings;
      samples = scan.samples;
      skin = scan.map;
      preview = scan.preview;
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
      captured = scan.analysis;
      liveOnline = null;
      care.resume.offsets.remove('photo');
      tab = 2;
      care.resume.tab = tab;
    } on PlatformException catch (e) {
      if (!cancelled)
        problem = e.code == 'power'
            ? powerNote
            : 'عکس باز نشد. لطفاً عکس دیگری انتخاب کنید.';
    } catch (_) {
      if (!cancelled)
        problem = 'بررسی کامل نشد. لطفاً با عکسی روشن و واضح دوباره تلاش کنید.';
    } finally {
      if (cancelled || problem != null) {
        clear();
        answers.clear();
      }
      try {
        await channel.invokeMethod('endScan', preview == null);
      } on PlatformException catch (_) {}
      if (mounted &&
          committing &&
          care.autoSave &&
          captured != null &&
          !cancelled &&
          problem == null)
        await saveCurrent();
      if (mounted)
        setState(() {
          stage = null;
          scanThumbnail = null;
          scanning = false;
          committing = false;
        });
    }
  }

  void showPage(Widget page) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
  void edit() => openSection(
    'profile',
    ProfileEditor(finish: () => Navigator.pop(context)),
  );
  Widget avatar() => GestureDetector(
    onTap: edit,
    child: CircleAvatar(
      radius: 26,
      backgroundColor: lilac,
      backgroundImage: care.avatar == null ? null : MemoryImage(care.avatar!),
      child: care.avatar == null
          ? Icon(CupertinoIcons.person, color: ink)
          : null,
    ),
  );

  void navigate(int target, {bool alarm = false, int? period}) {
    if (busy || target == tab) return;
    HapticFeedback.selectionClick();
    setState(() {
      tab = target;
      care.resume.tab = target;
      if (target == 1 && period != null) {
        care.resume.day = DateUtils.dateOnly(DateTime.now());
        care.resume.period = period;
        care.resume.offsets.remove('routine');
      }
      care.resume.checkpoint();
      if (target == 1 && (alarm || period != null)) {
        // Explicit shortcuts reset the day or open the reminder sheet.
        pages[1] = KeyedSubtree(
          key: UniqueKey(),
          child: calendarPage(period: period, alarm: alarm),
        );
      }
      problem = null;
    });
  }

  void openSettings() => openSection(
    "settings",
    Scaffold(
      appBar: AppBar(title: const Text('فضای من')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: care,
          builder: (_, child) => ResumeScroll('settings', settings()),
        ),
      ),
    ),
  );
  Widget scanActions({bool inCard = false, BuildContext? sheet}) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (inCard) ...[
        TextButton(
          onPressed: () => choose(true),
          style: TextButton.styleFrom(
            backgroundColor: lilac,
            foregroundColor: ink,
            minimumSize: const Size(44, 44),
          ),
          child: Text('گرفتن عکس', style: type(13)),
        ),
        TextButton(
          onPressed: () => choose(),
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            minimumSize: const Size(44, 44),
          ),
          child: Text('انتخاب از گالری', style: type(13)),
        ),
      ] else ...[
        const ScanSelector(),
        gap,
        FilledButton.icon(
          onPressed: () {
            if (sheet != null) Navigator.pop(sheet);
            choose(true);
          },
          icon: const Icon(CupertinoIcons.camera),
          label: const Text('گرفتن عکس'),
        ),
        TextButton.icon(
          onPressed: () {
            if (sheet != null) Navigator.pop(sheet);
            choose();
          },
          icon: const Icon(CupertinoIcons.photo),
          label: const Text('انتخاب از گالری'),
        ),
      ],
    ],
  );
  ImageProvider? get lastImage => liveOnline != null
      ? MemoryImage(liveOnline!.bytes)
      : preview != null
      ? MemoryImage(preview!)
      : latest?.photo == null
      ? null
      : FileImage(latest!.photo!);
  Widget home() {
    final today = DateTime.now();
    final done = care.done[dayKey(today)] ?? <int>{};
    final next = care.steps.indexed
        .where((e) => !done.contains(e.$1))
        .firstOrNull
        ?.$2;
    return Today(
      date: today,
      profile: openSettings,
      reminders: () => navigate(1, alarm: true),
      calendar: () => navigate(1, period: next?.period),
      photo: () => navigate(2),
      portrait: Image(
        image: ResizeImage.resizeIfNeeded(
          460,
          null,
          lastImage ?? const AssetImage('art/portrait.png'),
        ),
        errorBuilder: (_, _, _) => ColoredBox(color: lilac),
        fit: BoxFit.cover,
        alignment: const Alignment(0, -.12),
      ),
      last: liveOnline != null
          ? DateTime.fromMicrosecondsSinceEpoch(int.parse(liveOnline!.id))
          : report?.time ?? latest?.time,
      problem: problem,
      actions: lastImage == null ? scanActions(inCard: true) : null,
    );
  }

  Widget resultActions() => Wrap(
    alignment: WrapAlignment.spaceEvenly,
    children: [
      TextButton.icon(
        onPressed: history,
        icon: const Icon(CupertinoIcons.clock),
        label: const Text('تاریخچه'),
      ),
      TextButton.icon(
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          builder: (sheet) => SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: scanActions(sheet: sheet),
            ),
          ),
        ),
        icon: const Icon(CupertinoIcons.camera),
        label: const Text('بررسی تازه'),
      ),
    ],
  );

  Widget result() {
    final r = report;
    final analysis = captured ?? latest?.analysis;
    final image = lastImage;
    final online = liveOnline;
    final guide = online?.guide ?? (r == null ? latest?.guide : null);
    if (guide != null && image != null) {
      final id = online?.id ?? latest!.id!;
      return ListView(
        key: ValueKey(id),
        children: [
          MirrorResult(
            guide: guide,
            guideId: id,
            photo: image,
            online: true,
            onBack: () => navigate(0),
            onSmart: () async {
              try {
                final bytes =
                    online?.bytes ?? await latest!.photo!.readAsBytes();
                if (mounted) await choose(false, bytes);
              } catch (_) {
                if (mounted) setState(() => problem = 'عکس باز نشد.');
              }
            },
          ),
          Padding(padding: const EdgeInsets.all(16), child: resultActions()),
        ],
      );
    }
    if (analysis == null || image == null)
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('بررسی پوست', style: titleStyle.copyWith(color: heading)),
          gap,
          ClipRRect(
            borderRadius: BorderRadius.circular(34),
            child: Image.asset(
              'art/portrait.png',
              cacheWidth: 960,
              fit: BoxFit.cover,
              height: MediaQuery.sizeOf(context).height * .31,
            ),
          ),
          gap,
          Text(problem ?? 'رو به نور، بدون فیلتر', style: sub),
          gap,
          scanActions(),
          TextButton(onPressed: history, child: const Text('تاریخچه')),
        ],
      );
    final usable = readings.length;
    final map = skin;
    final points = <Zone, Offset>{};
    if (map != null) {
      final scale = math.max(4 / map.size.width, 5 / map.size.height);
      for (final zone in readings.keys) {
        final bounds = map.paths[zone]?.getBounds();
        if (bounds == null) continue;
        final offset = (bounds.center - map.size.center(Offset.zero)) * scale;
        final p = Offset(.5 + offset.dx / 4, .5 + offset.dy / 5);
        if (p.dx > .04 && p.dx < .96 && p.dy > .04 && p.dy < .92)
          points[zone] = p;
      }
    }
    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        BloomPhoto(
          image: image,
          date: analysis.time,
          modeLabel: 'هوشمند · ${persianDate(analysis.time)}',
          points: points,
          selected: selected,
          metrics: skinMetrics(analysis, selected),
          metric: metric,
          original: original,
          back: () => navigate(0),
          controls: layers(analysis),
          toggle: map == null
              ? null
              : () {
                  setState(() => original = !original);
                },
          selectZone: (z) => changeLayer(zone: selected == z ? null : z),
          selectMetric: (i) {
            setState(() => metric = i);
            rememberPhoto();
          },
          overlay: map == null
              ? null
              : FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox.fromSize(
                    size: map.size,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Offstage(
                          offstage: pattern != null,
                          child: ZoneOverlay(map, selected, cache: masks),
                        ),
                        if (pattern != null)
                          CustomPaint(
                            painter: SkinOverlay(map, matching(pattern!)),
                          ),
                      ],
                    ),
                  ),
                ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (r == null) ...[
                FilledButton(
                  onPressed: () =>
                      openSection('guide', AdvicePage(analysis: analysis)),
                  child: const Text('راهنمای مراقبت'),
                ),
              ] else ...[
                Text('${fa(usable)} از ۵ ناحیه قابل بررسی بود.', style: hint),
                if (r.colorLimited)
                  const Text('برای مقایسه در نور یکدست عکس بگیرید.'),
                if (r.scan['detectorAvailable'] != true)
                  const Text('این بار تشخیص نقاط در دسترس نبود.'),
                gap,
                FilledButton.icon(
                  onPressed: recommendations,
                  icon: const Icon(CupertinoIcons.wand_stars),
                  label: const Text('راهنمای مراقبت'),
                ),
                gap,
                panel([
                  Wrap(
                    alignment: WrapAlignment.spaceEvenly,
                    children: [
                      TextButton.icon(
                        icon: const Icon(CupertinoIcons.square_stack_3d_up),
                        label: const Text('نقشه‌ها'),
                        onPressed: () => showPage(
                          MapViewer(
                            preview!,
                            skin!,
                            readings,
                            samples: samples,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        icon: const Icon(CupertinoIcons.doc_text),
                        label: const Text('گزارش'),
                        onPressed: () => showPage(ReportPage(r)),
                      ),
                      if (!saved)
                        TextButton.icon(
                          icon: const Icon(CupertinoIcons.bookmark),
                          label: const Text('ذخیره'),
                          onPressed: () async {
                            setState(() => stage = 'در حال ذخیره');
                            await saveCurrent();
                            if (mounted) setState(() => stage = null);
                          },
                        ),
                    ],
                  ),
                ], pad: 6),
                if (!saved)
                  TextButton(
                    onPressed: () async {
                      final discard = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('این بررسی ذخیره‌نشده حذف شود؟'),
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
                      if (!mounted || discard != true || report != r) return;
                      channel.invokeMethod<void>('forgetPhoto');
                      setState(() {
                        clear();
                        answers.clear();
                      });
                      navigate(0);
                    },
                    child: const Text('پاک کردن بررسی ذخیره‌نشده'),
                  ),
              ],
              gap,
              resultActions(),
            ],
          ),
        ),
      ],
    );
  }

  Widget settings() => ListView(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 130),
    children: [
      panel([
        ListTile(
          leading: avatar(),
          title: Text(care.name, style: sub),
          subtitle: const Text('ویرایش نام و عکس'),
          onTap: edit,
        ),
        ListTile(
          leading: const Icon(CupertinoIcons.clock),
          title: const Text('تاریخچه'),
          onTap: history,
        ),
        ListTile(
          leading: const Icon(CupertinoIcons.heart),
          title: const Text('درباره‌ی پوست شما'),
          onTap: () => showPage(const SkinProfilePage()),
        ),
        SwitchListTile(
          title: const Text('ذخیره‌ی خودکار تاریخچه'),
          value: care.autoSave,
          onChanged: (v) {
            care.autoSave = v;
            care.save(context);
          },
        ),
        ListTile(
          onTap: () {
            if (liveOnline != null ||
                (report == null && latest?.guide != null)) {
              Navigator.pop(context);
              navigate(2);
            } else {
              recommendations();
            }
          },
          title: const Text('راهنمای مراقبت'),
          trailing: const Icon(CupertinoIcons.chevron_left),
        ),
      ], pad: 6),
      gap,
      panel([
        SwitchListTile.adaptive(
          secondary: Icon(
            night ? CupertinoIcons.moon_fill : CupertinoIcons.sun_max,
          ),
          title: const Text('حالت تاریک'),
          value: night,
          onChanged: (value) {
            care.dark.value = value;
            care.save(context);
          },
        ),
      ], pad: 6),
      gap,
      const ScanSelector(),
    ],
  );
  Widget processing() => ScanWait(
    photo: scanThumbnail == null ? null : MemoryImage(scanThumbnail!),
    stage: stage!,
    progress: scanning ? fraction : null,
    cancel: scanning && !committing && !cancelled ? () => cancel() : null,
    questions: scanning && !committing && !cancelled && fraction >= .12
        ? Questions(answers)
        : null,
  );
  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return PopScope(
      canPop: !busy && tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !busy) navigate(0);
      },
      child: Scaffold(
        body: SafeArea(
          child: busy
              ? processing()
              : Stack(
                  children: [
                    Positioned.fill(bottom: 84, child: tabs()),
                    PositionedDirectional(
                      bottom: compact(context) ? 10 : 18,
                      start: 0,
                      end: 0,
                      child: Center(child: BloomNav(tab, navigate)),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

Future<bool> askReplace(
  BuildContext context,
  HistoryEntry previous,
  bool hasPlan,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('بررسی قبلی را جایگزین کنیم؟'),
        content: Text(
          'از بررسی ${moment(previous.analysis!.time)} کمتر از سه ساعت گذشته است. اگر مایل باشید، این بررسی به‌جای عکس و نتیجه‌ی قبلی ذخیره می‌شود. عکس گالری شما تغییری نمی‌کند.${hasPlan ? ' برنامه‌ی مرتبط هم حذف می‌شود و اگر فعال باشد، تقویم به برنامه‌ی اولیه بازمی‌گردد.' : ''}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('خیر، هر دو بمانند'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('بله، جایگزین شود'),
          ),
        ],
      ),
    ) ??
    false;

const powerNote = 'برای بررسی عکس، لطفاً حالت ذخیره‌ی باتری را خاموش کنید.';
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
    return 'عکس واضح‌تری از روبه‌رو، بدون سایه و با چشم‌های باز بگیرید.';
  if (issue.startsWith('No face'))
    return 'چهره در تصویر مشخص نیست. یک عکس روشن از روبه‌رو بگیرید.';
  if (issue.contains('one person'))
    return 'لطفاً عکسی انتخاب کنید که فقط چهره‌ی شما در آن باشد.';
  if (issue.contains('soft'))
    return 'عکس کمی تار است. دوربین را ثابت نگه دارید و برای وضوح بیشتر روی چهره بزنید.';
  if (issue.contains('dark') || issue.contains('bright'))
    return 'کنار پنجره و دور از نور مستقیم دوباره امتحان کنید.';
  return 'چهره را در مرکز قاب قرار دهید تا پیشانی و چانه‌تان دیده شوند.';
}

class _TabEntrance extends StatefulWidget {
  const _TabEntrance({required this.selected, required this.child});
  final bool selected;
  final Widget child;
  @override
  State<_TabEntrance> createState() => _TabEntranceState();
}

class _TabEntranceState extends State<_TabEntrance>
    with SingleTickerProviderStateMixin {
  late final controller = AnimationController(vsync: this, value: 1);
  @override
  void didUpdateWidget(_TabEntrance oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.selected && widget.selected) {
      controller.duration = motion(context, 240);
      if (controller.duration == Duration.zero) {
        controller.value = 1;
      } else {
        controller.forward(from: .55);
      }
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: controller.drive(CurveTween(curve: Curves.easeOutCubic)),
    child: widget.child,
  );
}
