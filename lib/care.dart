import 'package:shamsi_date/shamsi_date.dart' show Jalali;
import 'advice.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'history.dart';
import 'resume.dart';

const bridge = MethodChannel('dermis/photo');
bool get night => Care.shared.dark.value;
Color get lilac => night ? const Color(0xff56436e) : const Color(0xffe8dff4);
const violet = Color(0xffcdb9e8);
Color get paper => night ? const Color(0xff16141a) : const Color(0xffeeecef);
Color get card => night ? const Color(0xff292531) : const Color(0xfff7f6f8);
Color get sand => night ? const Color(0xff41343a) : const Color(0xfff3e9d8);
Color get ink => night ? const Color(0xfffaf7ff) : const Color(0xff24202a);
Color get quiet => night ? const Color(0xffd1c8da) : const Color(0xff635b6c);
Color get inverseInk => night ? const Color(0xff201a28) : Colors.white;
const gap = SizedBox(height: 16);
const plum = Color(0xff41275e);
Color get heading => night ? const Color(0xffe3ccff) : plum;
const titleStyle = TextStyle(
  fontFamily: 'Vazirmatn',
  fontVariations: [FontVariation('wght', 760)],
  fontSize: 21,
  height: 1.4,
);
const sub = TextStyle(
  fontSize: 16,
  height: 1.55,
  fontVariations: [FontVariation('wght', 730)],
);
const hint = TextStyle(
  fontSize: 14,

  height: 1.7,
  fontVariations: [FontVariation('wght', 440)],
);
String fa(Object n) => n
    .toString()
    .replaceAllMapped(
      RegExp(r'[A-Za-z]+(?:[ -]?[A-Za-z0-9]+)*'),
      (m) => '\u2066${m[0]}\u2069',
    )
    .replaceAll('%', '٪')
    .replaceAll('ي', 'ی')
    .replaceAll('ك', 'ک')
    .replaceAllMapped(
      RegExp('[0-9٠-٩]'),
      (m) => '۰۱۲۳۴۵۶۷۸۹'[m[0]!.codeUnitAt(0) & 15],
    );
String persianDate(DateTime d, {bool year = false, bool weekday = false}) {
  final j = Jalali.fromDateTime(d);
  return fa(
    '${weekday ? '${j.formatter.wN}، ' : ''}${year ? '' : '${j.day} '}${j.formatter.mN}${year ? ' ${j.year}' : ''}',
  );
}

String fullDate(DateTime local) =>
    '${persianDate(local)} ${fa(Jalali.fromDateTime(local).year)}';

String moment(DateTime value) {
  final local = value.toLocal();
  return '${fullDate(local)}، ${clock(local.hour * 60 + local.minute)}';
}

String dayKey(DateTime day) => day.toIso8601String().split('T').first;
String clock(int minutes) => fa(
  '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}',
);
const times = ['صبح', 'شب'];

Color get glass => night ? const Color(0xf22b2633) : const Color(0xd9ffffff);
const lift = [
  BoxShadow(color: Color(0x14665185), offset: Offset(0, 10), blurRadius: 26),
];
BoxDecoration surface({Color? color, double radius = 30, Gradient? gradient}) =>
    BoxDecoration(
      color: color ?? glass,
      gradient: gradient,
      boxShadow: lift,
      borderRadius: BorderRadius.circular(radius),
    );

Widget panel(List<Widget> children, {Color? color, double pad = 16}) =>
    Container(
      padding: EdgeInsets.all(pad),
      decoration: surface(color: color),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );

enum ScanMode { online, smart }

class Care extends ChangeNotifier {
  final dark = ValueNotifier(false);
  ScanMode mode = ScanMode.smart;
  bool skipOffer = false;
  static final shared = Care();
  ResumeState resume = ResumeState();
  String name = '';
  Uint8List? _avatar;
  String? _encodedAvatar;
  Uint8List? get avatar => _avatar;
  set avatar(Uint8List? value) {
    _avatar = value;
    _encodedAvatar = null;
  }

  bool autoSave = true;
  Map<String, Guide> guides = {};
  String? active;
  Map<String, List<StepItem>> past = {};
  List<StepItem> onDay(String date) => past[date] ?? steps;
  void toggle(BuildContext context, DateTime day, int index) {
    if (DateUtils.dateOnly(day).isAfter(DateTime.now())) return;
    final completed = done.putIfAbsent(dayKey(day), () => <int>{});
    if (!completed.remove(index)) completed.add(index);
    HapticFeedback.selectionClick();
    save(context);
  }

  Future<void> previewGuide(String id, Guide guide) async {
    final previous = guides[id];
    guides[id] = guide;
    try {
      await persist();
    } catch (_) {
      if (previous == null) {
        guides.remove(id);
      } else {
        guides[id] = previous;
      }
      notifyListeners();
      rethrow;
    }
  }

  bool applied(String id, Guide guide) =>
      active == id && jsonEncode(steps) == jsonEncode(guide.steps);

  Future<void> install(String id, Guide guide) async {
    final today = dayKey(DateTime.now());
    final old = (steps, active, guides[id], done[today], Map.of(past));
    for (final date in done.keys.where((d) => d != today)) {
      past.putIfAbsent(date, () => steps);
    }
    // Match each completed step once, even when the order or time changes.
    final remaining = {
      for (final i in done[today] ?? <int>{})
        if (i >= 0 && i < steps.length) i,
    };
    final matched = <int>{};
    for (final (i, next) in guide.steps.indexed) {
      final prior = remaining.where((j) {
        final before = steps[j];
        return before.period == next.period &&
            before.kind == next.kind &&
            fa(before.product.trim()) == fa(next.product.trim());
      }).firstOrNull;
      if (prior != null) {
        matched.add(i);
        remaining.remove(prior);
      }
    }
    if (matched.isEmpty) {
      done.remove(today);
    } else {
      done[today] = matched;
    }
    guides[id] = guide;
    active = id;
    steps = guide.steps;
    try {
      await persist();
    } catch (_) {
      steps = old.$1;
      active = old.$2;
      past = old.$5;
      guides.remove(id);
      if (old.$3 != null) guides[id] = old.$3!;
      done.remove(today);
      if (old.$4 != null) done[today] = old.$4!;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> deleteScan(HistoryStore store, HistoryEntry entry) async {
    await store.remove(entry);
    final id = entry.id;
    if (id != null) {
      resume.forget(id);
      await resume.persist();
      await removeGuide(id);
    }
    if (entry.photo != null) {
      final image = FileImage(entry.photo!);
      await image.evict();
      // Drop resized variants across rotations, including MemoryImage previews.
      PaintingBinding.instance.imageCache.clear();
    }
  }

  Future<void> removeGuide(String id) async {
    if (guides.remove(id) == null) return;
    if (active == id) {
      active = null;
      steps = Care().steps;
      done.remove(dayKey(DateTime.now()));
    }
    await persist();
  }

  List<int> reminders = [-1, -1];
  List<StepItem> steps = [
    const StepItem(
      0,
      'شوینده‌ی ملایم',
      'صورتتان را با آب ولرم بشویید.',
      kind: 'cleanser',
    ),
    const StepItem(
      0,
      'مرطوب‌کننده',
      'روی پوست کمی نم‌دار بزنید.',
      kind: 'cream',
    ),
    const StepItem(
      0,
      'ضدآفتاب',
      'پیش از بیرون رفتن، طبق راهنمای محصول استفاده کنید.',
      kind: 'spf',
    ),
    const StepItem(
      1,
      'پاک‌کننده',
      'آرایش و ضدآفتاب را به‌آرامی پاک کنید.',
      kind: 'cleanser',
    ),
    const StepItem(
      1,
      'مرطوب‌کننده',
      'پیش از خواب، لایه‌ای نازک روی پوست بزنید.',
      kind: 'cream',
    ),
  ];
  Map<String, Set<int>> done = {};
  late File file;
  Future<void> load() async {
    final store = await HistoryStore.open();
    file = File('${store.root.parent.path}/care.json');
    final checkpoint = File('${store.root.parent.path}/resume.json');
    try {
      await resume.load(checkpoint);
    } catch (_) {
      // A broken checkpoint must not prevent access to the profile or history.
      resume = ResumeState.fresh(checkpoint);
    }
    if (!await file.exists()) return;
    final j = jsonDecode(await file.readAsString());
    dark.value = j['dark'] == true;
    skipOffer = j['skipOffer'] == true;
    mode = j['scanMode'] == 'online' || (j['scanMode'] == 'hybrid' && skipOffer)
        ? ScanMode.online
        : ScanMode.smart;
    name = j['name'];
    _encodedAvatar = j['avatar'];
    _avatar = _encodedAvatar == null ? null : base64Decode(_encodedAvatar!);
    active = j['active'];
    for (final e in (j['guides'] as Map? ?? {}).entries) {
      try {
        guides[e.key] = Guide(e.value);
      } on FormatException {
        continue;
      }
    }
    past = {
      for (final e in (j['past'] as Map? ?? {}).entries)
        e.key: [for (final s in e.value) StepItem.read(s)],
    };
    autoSave = j['autoSave'];
    steps = [for (final row in j['steps']) StepItem.read(row)];
    reminders = List<int>.from(j['reminders']);
    done = {
      for (final e in (j['done'] as Map).entries) e.key: Set<int>.from(e.value),
    };
  }

  Future<void> _queue = Future.value();
  Future<void> persist() {
    final data = jsonEncode({
      'name': name,
      'avatar': avatar == null
          ? null
          : (_encodedAvatar ??= base64Encode(avatar!)),
      'active': active,
      'guides': guides.map((id, g) => MapEntry(id, g.data)),
      'past': past,
      'autoSave': autoSave,
      'dark': dark.value,
      'skipOffer': skipOffer,
      'scanMode': mode.name,
      'steps': steps,
      'reminders': reminders,
      'done': done.map((k, v) => MapEntry(k, v.toList())),
    });
    notifyListeners();
    final job = _queue.then((_) async {
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(data, flush: true);
      await tmp.rename(file.path);
    });
    _queue = job.catchError((Object _) {});
    return job;
  }

  Future<void> save(BuildContext context) async {
    try {
      await persist();
    } catch (_) {
      if (context.mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ذخیره نشد. فضای گوشی را بررسی کنید.')),
        );
    }
  }
}
