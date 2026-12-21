import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'history.dart';

const bridge = MethodChannel('dermis/photo');
const lilac = Color(0xffe7dcfc);
const violet = Color(0xffbda2ec);
const paper = Color(0xfff4f2f8);
const ink = Color(0xff141217);
const quiet = Color(0xff625f6b);
const gap = SizedBox(height: 16);
const titleStyle = TextStyle(
  fontSize: 29,
  fontWeight: FontWeight.w900,
  height: 1.4,
);
const sub = TextStyle(fontSize: 18, fontWeight: FontWeight.w800);
const hint = TextStyle(color: quiet, height: 1.8);
String fa(Object n) => n.toString().replaceAllMapped(
  RegExp('[0-9]'),
  (m) => '۰۱۲۳۴۵۶۷۸۹'[int.parse(m[0]!)],
);
String dayKey(DateTime day) => day.toIso8601String().split('T').first;
String clock(int minutes) => fa(
  '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}',
);
const times = ['صبح', 'شب'];

Widget panel(
  List<Widget> children, {
  Color color = Colors.white,
  double pad = 18,
}) => Container(
  padding: EdgeInsets.all(pad),
  decoration: BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(26),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  ),
);

class StepItem {
  final String product, detail;
  final int period;
  const StepItem(this.period, this.product, this.detail);
  List<dynamic> toJson() => [period, product, detail];
  factory StepItem.read(List row) => StepItem(row[0], row[1], row[2]);
}

// Keep free text visible. Only explicit daily rows can enter the calendar.
List<StepItem> parseSteps(String response) {
  final steps = <StepItem>[];
  for (final line in const LineSplitter().convert(response)) {
    final fields = line
        .replaceAll('**', '')
        .replaceFirst(RegExp(r'^[\s•*|\-]+'), '')
        .split('|')
        .map((s) => s.trim())
        .toList();
    if (fields.length < 3) continue;
    final period = times.indexOf(fields.first);
    final detail = fields.skip(2).where((e) => e.isNotEmpty).join(' · ');
    if (period < 0 ||
        fields[1].isEmpty ||
        fields[1].length > 100 ||
        detail.isEmpty ||
        detail.length > 500)
      continue;
    if (steps.any((s) => s.period == period && s.product == fields[1]))
      continue;
    steps.add(StepItem(period, fields[1], detail));
    if (steps.length == 20) break;
  }
  return steps;
}

class Care extends ChangeNotifier {
  static final shared = Care();
  String name = '';
  Uint8List? avatar;
  bool api = false, autoSave = true;
  List<int> reminders = [-1, -1];
  List<StepItem> steps = [
    const StepItem(0, 'شوینده‌ی ملایم', 'صورتت رو با آب ولرم بشور.'),
    const StepItem(0, 'مرطوب‌کننده', 'روی پوست کمی نم‌دار بزن.'),
    const StepItem(
      0,
      'ضدآفتاب',
      'پیش از بیرون رفتن، طبق راهنمای محصول استفاده کن.',
    ),
    const StepItem(1, 'پاک‌کننده', 'آرایش و ضدآفتاب رو به‌آرومی پاک کن.'),
    const StepItem(1, 'مرطوب‌کننده', 'با یک لایه‌ی سبک، روزت رو تموم کن.'),
  ];
  Map<String, Set<int>> done = {};
  late File file;
  Future<void> load() async {
    final store = await HistoryStore.open();
    file = File('${store.root.parent.path}/care.json');
    if (!await file.exists()) return;
    final j = jsonDecode(await file.readAsString());
    name = j['name'];
    avatar = j['avatar'] == null ? null : base64Decode(j['avatar']);
    api = j['api'];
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
      'avatar': avatar == null ? null : base64Encode(avatar!),
      'api': api,
      'autoSave': autoSave,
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
          const SnackBar(content: Text('ذخیره نشد. فضای گوشی رو بررسی کن.')),
        );
    }
  }
}

class PlanPreview extends StatelessWidget {
  const PlanPreview(this.steps, {super.key});
  final List<StepItem> steps;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      gap,
      const Text('پیشنهادهای روتینت', style: sub),
      for (final s in steps)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            s.period == 0 ? Icons.wb_sunny_outlined : Icons.nightlight_outlined,
          ),
          title: Text(s.product),
          subtitle: Text('${times[s.period]} • ${s.detail}'),
        ),
      FilledButton(
        onPressed: () async {
          final yes = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('برنامه‌ی روزانه عوض بشه؟'),
              content: const Text(
                'اول سازگاری محصولات با پوستت رو بررسی کن. مراحل فعلی و تیک‌های تقویم پاک می‌شن. یادآورها خاموش می‌مونن.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('برگشت'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('جایگزینی'),
                ),
              ],
            ),
          );
          if (yes != true || !context.mounted) return;
          final care = Care.shared;
          try {
            await bridge.invokeMethod('reminders', [-1, -1]);
            care.steps = steps;
            care.done.clear();
            care.reminders = [-1, -1];
            await care.persist();
            if (context.mounted)
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('برنامه توی تقویمت ذخیره شد.')),
              );
          } catch (_) {
            if (context.mounted)
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('برنامه ذخیره نشد.')),
              );
          }
        },
        child: const Text('افزودن به تقویم مراقبت'),
      ),
      gap,
    ],
  );
}
