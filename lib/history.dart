import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/services.dart' show MethodChannel;

import 'advice.dart' show Guide;
import 'appearance.dart';
import 'patterns.dart';
import 'regions.dart';
import 'report.dart';

const whole = 'Whole photo';
const indexMetric = 'Consistency index';
const coverageMetric = 'Usable skin (%)';

typedef Measurements = Map<String, num>;

Measurements _scores(Consistency? score) => {
  if (score != null) ...{
    for (final item in score.components.entries)
      '${item.key} (%)': item.value * 100,
  },
};

// Keep full precision in the archive. No pixels, coordinates or paths go into
// the measurement data. A missing key means the measurement was withheld.
Measurements _region(Reading r, Consistency? score, double meanRed) {
  final eye = r.details.eye;
  final pigment = r.details.pigment;
  return {
    ..._scores(score),
    coverageMetric: r.coverage * 100,
    if (r.windowRatio != null) 'Skin / window (%)': r.windowRatio! * 100,
    if (r.coreRatio != null) 'Skin / landmark core (%)': r.coreRatio! * 100,
    'Red and dark groups per 10k usable pixels': r.density,
    'Lightness (L*)': r.color.l,
    'Red-green (a*)': r.color.a,
    'Yellow-blue (b*)': r.color.b,
    'Relative redness (a*)': r.color.a - meanRed,
    'Color spread': r.spread,
    'Tone variation (L*)': r.variation,
    'Dark area (%)': r.dark * 100,
    'Irregular texture (%)': r.texture * 100,
    'Roughness (L*)': r.roughness,
    'Possible shine (%)': r.shine * 100,
    'Possible shadow (%)': r.shadow * 100,
    if (pigment != null) 'Pigmentation-like area (%)': pigment * 100,
    if (eye != null) ...{
      'Under-eye darkness (L*)': eye.darkness,
      'Dark under-eye area (%)': eye.fraction * 100,
      'Under-eye roughness (L*)': eye.texture,
    },
    for (final kind in PatternKind.values)
      if (r.available(kind))
        '${kind.label} (count)': r.marks.where((m) => m.kind == kind).length,
  };
}

class Analysis {
  Analysis(
    this.time,
    this.values,
    this.quality,
    this.predictions, [
    this.models = const {},
  ]);
  final Map<String, dynamic> models;

  final DateTime time;
  final Map<String, Measurements> values;
  final Map<String, String> quality;
  final Map<String, String> predictions;

  String get id => time.microsecondsSinceEpoch.toString();
  String get date => time.toLocal().toString().substring(0, 19);
  num? get index => values[whole]![indexMetric];

  factory Analysis.capture(PhotoReport report) {
    final readings = report.readings;
    if (readings.isEmpty) throw ArgumentError('No measurements');
    final left = readings[Zone.left];
    final right = readings[Zone.right];
    final mean = readings.values.fold<double>(0, (v, r) => v + r.color.a);
    return Analysis(
      report.time,
      {
        whole: {
          ..._scores(report.overall),
          'Measured regions': readings.length,
          'Strong regions': report.scores.length,
          'Combined candidates': readings.values
              .expand((r) => r.combined)
              .length,
          if (left != null && right != null)
            'Uneven lighting flag': report.colorLimited ? 1 : 0,
          if (report.scan['detectorAvailable'] == true)
            'Model spot candidates': readings.values
                .expand((r) => r.marks)
                .where((m) => m.kind == PatternKind.spot)
                .length,
          if (report.scan['qualityMetrics'] is Map)
            for (final entry in (report.scan['qualityMetrics'] as Map).entries)
              if (entry.value is num) entry.key as String: entry.value as num,
          if (left != null && right != null)
            'Cheek difference (CIE76)': distance(left.color, right.color),
        },
        for (final entry in readings.entries)
          entry.key.label: _region(
            entry.value,
            report.scores[entry.key],
            mean / readings.length,
          ),
      },
      {
        whole: report.coverage,
        for (final entry in readings.entries)
          entry.key.label: entry.value.strong ? 'Good' : 'Limited',
      },
      report.predictions,
      {
        if (report.scan['image'] != null) 'image': report.scan['image'],
        'detectorAvailable': report.scan['detectorAvailable'] == true,
        'eyeMaskSupport':
            (report.scan['qualityMetrics'] as Map?)?['eyeMaskSupport'],
        if (readings.length >= 3)
          'classifierLogits': {
            for (final e in report.outputs.entries)
              if (e.value.every((n) => n.isFinite)) e.key: e.value,
          },
        'summary': report.summary,
      },
    );
  }

  Map<String, Object> toJson() => {
    'version': 1,
    'time': id,
    'values': values,
    'quality': quality,
    'predictions': predictions,
    if (models.isNotEmpty) 'models': models,
  };

  factory Analysis.decode(String data) {
    final json = jsonDecode(data) as Map<String, dynamic>;
    if (json['version'] != 1) throw const FormatException();
    final values = <String, Measurements>{};
    for (final entry in (json['values'] as Map).entries) {
      final metrics = Map<String, num>.from(entry.value as Map);
      if (metrics.isEmpty || metrics.values.any((v) => !v.isFinite)) {
        throw const FormatException();
      }
      values[entry.key as String] = metrics;
    }
    if (values[whole]?['Measured regions'] == null || values.length < 2) {
      throw const FormatException();
    }
    return Analysis(
      DateTime.fromMicrosecondsSinceEpoch(int.parse(json['time'] as String)),
      values,
      Map<String, String>.from(json['quality'] as Map),
      Map<String, String>.from(json['predictions'] as Map),
      json['models'] as Map<String, dynamic>? ?? const {},
    );
  }
}

class HistoryEntry {
  HistoryEntry(this.folder, this.analysis, this.name, this.photo, [this.guide]);

  final Directory folder;
  final Analysis? analysis;
  final String name;
  final File? photo;

  final Guide? guide;
  String? get id =>
      analysis?.id ??
      (guide == null
          ? null
          : folder.uri.pathSegments.where((s) => s.isNotEmpty).last);
  DateTime get time =>
      analysis?.time ?? DateTime.fromMicrosecondsSinceEpoch(int.parse(id!));
  String get title => name.isEmpty ? (analysis?.date ?? time.toString()) : name;
}

class HistoryStore {
  HistoryStore(this.root);

  final Directory root;
  static HistoryStore? _shared;
  Future<List<HistoryEntry>>? _snapshot;

  void _invalidate() {
    _snapshot = null;
    if (_shared?.root.path == root.path) _shared?._snapshot = null;
  }

  static Future<HistoryStore> open() async {
    const channel = MethodChannel('dermis/photo');
    final path = await channel.invokeMethod<String>('historyPath');
    if (path == null || path.isEmpty) throw const FileSystemException();
    if (_shared?.root.path != path) _shared = HistoryStore(Directory(path));
    return _shared!;
  }

  Future<bool> contains(DateTime time) =>
      Directory('${root.path}/${time.microsecondsSinceEpoch}').exists();

  Future<void> save(Analysis analysis, String name, Uint8List? preview) async {
    await _save(
      analysis.time,
      name,
      preview,
      'analysis.json',
      jsonEncode(analysis),
    );
  }

  Future<void> saveOnline(String id, Guide guide, Uint8List photo) {
    final time = DateTime.fromMicrosecondsSinceEpoch(int.parse(id));
    return _save(time, '', photo, 'guide.json', jsonEncode(guide.data));
  }

  Future<void> _save(
    DateTime time,
    String name,
    Uint8List? preview,
    String filename,
    String payload,
  ) async {
    await root.create(recursive: true);
    final target = '${root.path}/${time.microsecondsSinceEpoch}';
    if (await contains(time)) {
      throw const FileSystemException('Already saved');
    }
    final draft = await root.createTemp('draft-');
    try {
      final file = File('${draft.path}/$filename');
      await file.writeAsString(payload, flush: true);
      await File('${draft.path}/name').writeAsString(name.trim(), flush: true);
      if (preview != null) {
        final image = File('${draft.path}/preview.jpg');
        await image.writeAsBytes(preview, flush: true);
      }
      await draft.rename(target);
      _invalidate();
    } catch (_) {
      await draft.delete(recursive: true);
      rethrow;
    }
  }

  // Enumerate cheap timestamp names before opening any analysis JSON.
  Future<List<Directory>> _folders() async {
    if (!await root.exists()) return [];
    final folders = <Directory>[];
    await for (final folder in root.list(followLinks: false)) {
      if (folder is Directory) folders.add(folder);
    }
    int time(Directory folder) =>
        int.tryParse(folder.path.split(Platform.pathSeparator).last) ?? -1;
    folders.sort((a, b) => time(b).compareTo(time(a)));
    return folders;
  }

  Future<HistoryEntry> _read(Directory folder) async {
    try {
      final online = File('${folder.path}/guide.json');
      if (await online.exists()) {
        final id = folder.path.split(Platform.pathSeparator).last;
        DateTime.fromMicrosecondsSinceEpoch(int.parse(id));
        final guide = Guide(jsonDecode(await online.readAsString()));
        final title = await File('${folder.path}/name').readAsString();
        final photo = File('${folder.path}/preview.jpg');
        return HistoryEntry(
          folder,
          null,
          title,
          await photo.exists() ? photo : null,
          guide,
        );
      }
      final data = Analysis.decode(
        await File('${folder.path}/analysis.json').readAsString(),
      );
      if (data.id != folder.path.split(Platform.pathSeparator).last)
        throw const FormatException();
      final title = await File('${folder.path}/name').readAsString();
      final photo = File('${folder.path}/preview.jpg');
      return HistoryEntry(
        folder,
        data,
        title,
        await photo.exists() ? photo : null,
      );
    } catch (_) {
      return HistoryEntry(folder, null, 'Unreadable entry', null);
    }
  }

  Future<HistoryEntry?> latest({bool withPhoto = false}) async {
    for (final folder in await _folders()) {
      if (withPhoto && !await File('${folder.path}/preview.jpg').exists())
        continue;
      final entry = await _read(folder);
      if ((entry.analysis != null || (withPhoto && entry.guide != null)) &&
          (!withPhoto || entry.photo != null))
        return entry;
    }
    return null;
  }

  Future<HistoryEntry?> replaceCandidate(DateTime now) async {
    final previous = await latest();
    if (previous == null) return null;
    final gap = now.difference(previous.analysis!.time);
    return gap > Duration.zero && gap < const Duration(hours: 3)
        ? previous
        : null;
  }

  // Both the history and guide views use the same immutable metadata snapshot.
  // Never send the store itself (which may hold pending Futures) to an isolate.
  Future<List<HistoryEntry>> load() async {
    if (!identical(this, _shared)) return _readAll();
    final pending = _snapshot ??= _loadFromPath(root.path);
    try {
      return List.of(await pending);
    } catch (_) {
      if (identical(pending, _snapshot)) _snapshot = null;
      rethrow;
    }
  }

  static Future<List<HistoryEntry>> _loadFromPath(String path) =>
      Isolate.run(() => HistoryStore(Directory(path))._readAll());

  Future<List<HistoryEntry>> _readAll() async {
    final entries = <HistoryEntry>[], damaged = <HistoryEntry>[];
    final folders = await _folders();
    for (var i = 0; i < folders.length; i += 6) {
      final batch = await Future.wait(folders.skip(i).take(6).map(_read));
      for (final item in batch) {
        (item.id == null ? damaged : entries).add(item);
      }
    }
    return entries..addAll(damaged);
  }

  Future<void> rename(HistoryEntry entry, String name) async {
    final target = '${entry.folder.path}/name';
    final draft = File('$target.tmp');
    await draft.writeAsString(name.trim(), flush: true);
    await draft.rename(target);
    _invalidate();
  }

  Future<void> remove(HistoryEntry entry) async {
    await entry.folder.delete(recursive: true);
    _invalidate();
  }
}
