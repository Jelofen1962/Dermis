import 'dart:typed_data' show Float32List;

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'advice_page.dart';
import 'appearance.dart';
import 'appearance_panel.dart';
import 'classifiers.dart';
import 'history.dart';
import 'history_page.dart';
import 'maps.dart';
import 'patterns.dart';
import 'regions.dart';
import 'report.dart';
import 'report_page.dart';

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
    theme: ThemeData(colorSchemeSeed: const Color(0xff176252)),
    home: const PhotoPage(),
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
  Map<String, List<double>> outputs = {};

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
    final count = available ? matching(kind).length.toString() : 'Unavailable';
    return ChoiceChip(
      label: Text('${kind.label} ($count)'),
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

  Future<void> save() async {
    if (busy || saved || report == null) return;
    setState(() => stage = 'Saving analysis…');
    try {
      saved = await saveAnalysis(context, report!, preview!);
      if (mounted && saved) {
        const bar = SnackBar(content: Text('Saved to history.'));
        ScaffoldMessenger.of(context).showSnackBar(bar);
      }
    } catch (_) {
      if (mounted) {
        const bar = SnackBar(content: Text('Could not save this analysis.'));
        ScaffoldMessenger.of(context).showSnackBar(bar);
      }
    } finally {
      if (mounted) setState(() => stage = null);
    }
  }

  void recommendations() {
    final page = AdvicePage(report: report, skin: skin, preview: preview);
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
  }

  Future<void> history() async {
    if (busy) return;
    setState(() => stage = 'Opening history…');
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
      const bar = SnackBar(content: Text('Could not access history.'));
      ScaffoldMessenger.of(context).showSnackBar(bar);
    }
  }

  bool singleFace = false;
  String message = 'Check framing, light and focus.';
  String? stage;
  bool get busy => stage != null;

  Future<void> choose() async {
    setState(
      () => stage =
          'Checking the portrait, mapping skin and scanning five overlapping views…',
    );
    try {
      final result = await channel.invokeMapMethod<String, dynamic>('choose');
      if (!mounted || result == null) return;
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
        setState(() => stage = 'Measuring color, texture and fine detail…');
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
              frontFacing:
                  map.frame.nose.dx.abs() <= .15 &&
                  map.frame.mouth.dx.abs() <= .16,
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
      if (!mounted) return;
      if (measured.length >= 3) {
        setState(() => stage = 'Comparing patterns at two resolutions…');
      }
      final scores = measured.length >= 3
          ? await classify(result['rgb'] as Uint8List)
          : <String, List<double>>{};
      if (!mounted) return;
      saved = false;
      outputs = scores;
      pattern = null;
      readings = measured;
      skin = map;
      preview = result['preview'] as Uint8List;
      message = guidance(faces, quality, measured);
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
      singleFace = faces.length == 4;
      selected = null;
      original = false;
    } on PlatformException {
      saved = false;
      preview = null;
      report = null;
      skin = null;
      readings = {};
      outputs = {};
      pattern = null;
      singleFace = false;
      message = 'Could not check this photo. Try another image.';
    } finally {
      if (mounted) setState(() => stage = null);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Dermis'),
      actions: [
        TextButton.icon(
          onPressed: busy ? null : recommendations,
          icon: const Icon(Icons.auto_awesome_outlined),
          label: const Text('AI'),
        ),
        TextButton.icon(
          onPressed: busy ? null : history,
          icon: const Icon(Icons.history),
          label: const Text('History'),
        ),
      ],
    ),
    bottomNavigationBar: stage == null
        ? null
        : SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const LinearProgressIndicator(),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Semantics(liveRegion: true, child: Text(stage!)),
                ),
              ],
            ),
          ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            'Portrait check',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const Text('Private research and evaluation only.'),
          const SizedBox(height: 20),
          ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: AspectRatio(
              aspectRatio: 1,
              child: ColoredBox(
                color: const Color(0xffe1eee9),
                child: preview == null
                    ? const Icon(Icons.portrait_outlined, size: 96)
                    : CustomPaint(
                        foregroundPainter: skin == null || original
                            ? null
                            : SkinOverlay(
                                skin!,
                                selected,
                                pattern == null ? null : matching(pattern!),
                              ),
                        child: Image.memory(preview!, fit: BoxFit.contain),
                      ),
              ),
            ),
          ),
          if (report != null)
            FilledButton.tonalIcon(
              onPressed: busy ? null : (saved ? history : save),
              icon: Icon(saved ? Icons.check : Icons.bookmark_add_outlined),
              label: Text(saved ? 'Saved · Open history' : 'Save to history'),
            ),
          if (report != null)
            FilledButton.icon(
              onPressed: busy
                  ? null
                  : () {
                      final page = ReportPage(report!);
                      Navigator.of(
                        context,
                      ).push(MaterialPageRoute<void>(builder: (_) => page));
                    },
              icon: const Icon(Icons.assessment_outlined),
              label: const Text('View report and save PDF'),
            ),
          if (report != null)
            OutlinedButton.icon(
              onPressed: busy ? null : recommendations,
              icon: const Icon(Icons.auto_awesome_outlined),
              label: const Text('AI recommendations'),
            ),
          if (readings.isNotEmpty)
            FilledButton.tonalIcon(
              onPressed: busy
                  ? null
                  : () {
                      final viewer = MapViewer(preview!, skin!, readings);
                      Navigator.of(
                        context,
                      ).push(MaterialPageRoute<void>(builder: (_) => viewer));
                    },
              icon: const Icon(Icons.layers_outlined),
              label: const Text('Explore skin maps'),
            ),
          if (skin != null) ...[
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Show overlay'),
              value: !original,
              onChanged: (value) => setState(() => original = !value),
            ),
            if (!original) ...[
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('All'),
                    selected: selected == null,
                    onSelected: (_) => setState(() => selected = null),
                  ),
                  for (final zone in Zone.values)
                    if (skin!.paths.containsKey(zone))
                      ChoiceChip(
                        avatar: CircleAvatar(backgroundColor: zone.color),
                        label: Text(zone.label),
                        selected: selected == zone,
                        onSelected: (active) => setState(() {
                          selected = active ? zone : null;
                          final detail = readings[zone];
                          if (active &&
                              pattern != null &&
                              detail?.available(pattern!) != true) {
                            pattern = null;
                          }
                        }),
                      ),
                ],
              ),
              const Text('Estimates only. Left and right follow the photo.'),
              if (readings.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  'Local patterns',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Region colors'),
                      selected: pattern == null,
                      onSelected: (_) => setState(() => pattern = null),
                    ),
                    for (final kind in PatternKind.values) patternChip(kind),
                  ],
                ),
                const Text(detailNote),
                const Text(
                  'Use a sharp, high-resolution portrait in even light. Counts include eligible regions only. See the report for under-eye comparisons.',
                ),
                const Text(
                  'Combined candidates count each model box once, including matching color groups. Unmatched red and dark groups must pass a size check.',
                ),
              ],
            ],
          ] else if (singleFace)
            const Text('Try a clear front-facing photo for the skin map.'),
          const SizedBox(height: 24),
          Semantics(
            liveRegion: true,
            child: Text(message, style: Theme.of(context).textTheme.titleLarge),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: busy ? null : choose,
            icon: const Icon(Icons.photo_outlined),
            label: Text(busy ? 'Checking…' : 'Choose photo'),
          ),
          if (preview != null)
            TextButton(
              onPressed: busy
                  ? null
                  : () => setState(() {
                      channel.invokeMethod<void>('forgetPhoto');
                      saved = false;
                      preview = null;
                      report = null;
                      skin = null;
                      readings = {};
                      outputs = {};
                      pattern = null;
                      singleFace = false;
                      message = 'Check framing, light and focus.';
                    }),
              child: const Text('Clear photo'),
            ),
          if (readings.length >= 3)
            ClassifierPanel(outputs)
          else if (readings.isNotEmpty)
            const Text('Whole-photo results need three usable regions.'),
          if (skin != null)
            AppearancePanel(readings, original ? null : selected),
          const SizedBox(height: 12),
          const Text(
            'Photo analysis runs on this device. Optional AI requests send only the data you select and confirm.',
          ),
        ],
      ),
    ),
  );
}
