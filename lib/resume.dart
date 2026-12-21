import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'advice.dart';

// Small, independent checkpoints avoid encoding the avatar and all plans on each tap.
class ResumeState {
  ResumeState();
  ResumeState.fresh(File file) : _file = file;
  File? _file;
  Future<void> _writes = Future.value();
  int tab = 0, metric = 1;
  int? period, zone;
  final comparison = <String>{};
  String historyPage = '';
  String? detailId;
  String? chartArea, chartMetric, detailArea;
  DateTime? day;
  String? photoId, guideId;
  String route = '';
  final offsets = <String, double>{};
  final _remaining = <int>[];
  int? _last;
  final _answers = <String, Map<int, String>>{};
  Map<int, String> answers(String id) => Map.of(_answers[id] ?? {});

  Future<void> load(File file) async {
    _file = file;
    if (!await file.exists()) return;
    final j = jsonDecode(await file.readAsString()) as Json;
    final ids = List<int>.from(j['remaining'] ?? []);
    if (ids.toSet().length != ids.length ||
        ids.any((i) => i < 0 || i >= questions.length))
      throw const FormatException();
    _remaining
      ..clear()
      ..addAll(ids);
    _last = j['last'];
    tab = j['tab'] ?? 0;
    if (tab < 0 || tab > 2) tab = 0;
    metric = j['metric'] ?? 1;
    if (metric < 0 || metric >= 5) metric = 1;
    period = j['period'];
    if (period != 0 && period != 1) period = null;
    day = DateTime.tryParse(j['day'] ?? '');
    zone = j['zone'];
    comparison.addAll(List<String>.from(j['comparison'] ?? []).take(2));
    historyPage = j['historyPage'] ?? '';
    detailId = j['detailId'];
    chartArea = j['chartArea'];
    chartMetric = j['chartMetric'];
    detailArea = j['detailArea'];
    photoId = j['photo'];
    guideId = j['guide'];
    route = j['route'] ?? '';
    offsets.addAll(Map<String, double>.from(j['offsets'] ?? {}));
    for (final e in (j['answers'] as Map? ?? {}).entries) {
      final a = <int, String>{};
      for (final item in (e.value as Map).entries) {
        final id = int.tryParse(item.key);
        if (id != null &&
            id >= 0 &&
            id < questions.length &&
            questions.values.elementAt(id).contains(item.value))
          a[id] = item.value;
      }
      _answers[e.key] = a;
    }
  }

  Future<int> draw() async {
    if (_remaining.isEmpty) {
      _remaining.addAll(
        List.generate(questions.length, (i) => i)..shuffle(Random.secure()),
      );
      if (_remaining.last == _last) {
        _remaining.insert(0, _remaining.removeLast());
      }
    }
    final id = _remaining.removeLast();
    _last = id;
    // Never display a question until its reservation has been written.
    await persist();
    return id;
  }

  int get position => questions.length - _remaining.length;
  void record(String id, Map<int, String> answers) {
    if (answers.isEmpty) {
      _answers.remove(id);
    } else {
      _answers[id] = Map.of(answers);
    }
  }

  void forget(String id) {
    _answers.remove(id);
    if (guideId == id) {
      guideId = null;
      offsets.remove('guide');
    }
    if (detailId == id) {
      detailId = null;
      detailArea = null;
      offsets.remove('detail');
    }
    comparison.remove(id);
    if (photoId == id) {
      photoId = null;
      zone = null;
      metric = 1;
      offsets.remove('photo');
    }
  }

  Future<void> persist() {
    final file = _file;
    if (file == null) return Future.value();
    final text = jsonEncode({
      'tab': tab,
      'day': day?.toIso8601String(),
      'period': period,
      'metric': metric,
      'zone': zone,
      'historyPage': historyPage,
      'detailId': detailId,
      'comparison': comparison.toList(),
      'chartArea': chartArea,
      'chartMetric': chartMetric,
      'detailArea': detailArea,
      'photo': photoId,
      'guide': guideId,
      'route': route,
      'offsets': offsets,
      'remaining': _remaining,
      'last': _last,
      'answers': {
        for (final e in _answers.entries)
          e.key: {for (final a in e.value.entries) '${a.key}': a.value},
      },
    });
    final job = _writes.then((_) async {
      final temp = File('${file.path}.tmp');
      await temp.writeAsString(text, flush: true);
      await temp.rename(file.path);
    });
    _writes = job.catchError((Object _) {});
    return job;
  }

  // A failed navigation checkpoint must not block normal offline use.
  void checkpoint() {
    persist().catchError((Object _) {});
  }
}
