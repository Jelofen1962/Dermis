import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:http/http.dart' as http;
import 'advice.dart';
import 'care.dart';
import 'elements.dart';
import 'gap_api.dart';
import 'history.dart';

class AdvicePage extends StatefulWidget {
  final Analysis? analysis;
  final Map<int, String>? answers;
  const AdvicePage({this.analysis, this.answers, super.key});
  @override
  State<AdvicePage> createState() => _AdvicePageState();
}

class _AdvicePageState extends State<AdvicePage> {
  final care = Care.shared;
  final token = TextEditingController();
  late final answers = Map<int, String>.of(widget.answers ?? {});
  Analysis? analysis;
  List<Analysis> entries = [];
  bool loading = true,
      busy = false,
      gemini = false,
      tested = false,
      editing = false,
      saving = false;
  http.Client? request;
  String? error;
  Json parts = {};
  Guide? get stored => care.guides[analysis?.id];
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final history = await HistoryStore.open();
      final list = await history.load();
      entries = [
        if (widget.analysis != null) widget.analysis!,
        for (final e in list)
          if (e.analysis != null && e.analysis!.id != widget.analysis?.id)
            e.analysis!,
      ];
      analysis =
          widget.analysis ??
          entries.where((a) => a.id == care.active).firstOrNull ??
          entries.firstOrNull;
    } catch (_) {
      error = 'تاریخچه باز نشد. دوباره امتحان کن.';
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  void dispose() {
    request?.close();
    token.clear();
    token.dispose();
    super.dispose();
  }

  void cancel() {
    request?.close();
    setState(() {
      request = null;
      busy = false;
      parts = {};
      error =
          'درخواست متوقف شد. ممکنه سرویس هزینه‌ی بخش ارسال‌شده رو حساب کنه.';
    });
  }

  Widget archives() {
    final other = care.guides.keys.where(
      (id) => !entries.any((a) => a.id == id),
    );
    if (other.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        for (final id in other)
          ExpansionTile(
            key: ValueKey(id),
            initiallyExpanded: id == care.active && widget.analysis == null,
            title: Text(
              'برنامه‌ی ${fa(DateTime.fromMicrosecondsSinceEpoch(int.parse(id)).toString().substring(0, 16))}',
            ),
            subtitle: Text(
              id == care.active ? 'برنامه‌ی فعلی تقویم' : 'بدون ذخیره‌ی عکس',
            ),
            children: [
              content(care.guides[id]!.data),
              TextButton(
                onPressed: () async {
                  final yes = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('این برنامه پاک بشه؟'),
                      content: const Text(
                        'با حذف برنامه‌ی فعال، تقویم به روتین اولیه برمی‌گرده.',
                      ),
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
                  if (yes != true || !mounted) return;
                  try {
                    await care.removeGuide(id);
                  } catch (_) {
                    error = 'ذخیره نشد.';
                  }
                  if (mounted) setState(() {});
                },
                child: const Text('حذف برنامه'),
              ),
            ],
          ),
      ],
    );
  }

  Future<void> run() async {
    if (busy || analysis == null) return;
    final key = token.text.trim();
    if (key.isEmpty) {
      setState(() => error = 'کلید دسترسی رو وارد کن.');
      return;
    }
    final probe = gemini && !tested;
    final target = analysis!;
    final client = http.Client();
    final service = GuideApi(client, gemini: gemini);
    setState(() {
      error = null;
      busy = true;
      request = client;
      parts = {};
    });
    FocusManager.instance.primaryFocus?.unfocus();
    bool current() => mounted && request == client;
    try {
      if (probe) {
        await service.testGemini(key).timeout(const Duration(seconds: 40));
        if (current()) setState(() => tested = true);
        return;
      }
      final result = await service
          .generate(key, prompt(target, answers), (data) {
            if (current()) setState(() => parts = data);
          })
          .timeout(const Duration(seconds: 100));
      if (!current()) return;
      setState(() => saving = true);
      await care.install(target.id, result);
      if (current()) {
        token.clear();
        tested = false;
        editing = false;
        parts = {};
      }
    } catch (e) {
      if (current())
        error = saving
            ? 'ذخیره نشد. فضای گوشی رو بررسی کن.'
            : switch (e) {
                ProviderError() => e.message,
                TimeoutException() =>
                  'زمان پاسخ تموم شد. قبل از تلاش دوباره، مصرف حسابت رو ببین.',
                FormatException() ||
                TypeError() => 'ساختار پاسخ کامل نبود. برنامه‌ات تغییر نکرد.',
                _ => 'اتصال کامل نشد. اینترنت و دسترسی مدل رو بررسی کن.',
              };
    } finally {
      client.close();
      if (current())
        setState(() {
          busy = false;
          saving = false;
          request = null;
          if (error != null) parts = {};
        });
    }
  }

  Widget content(Json data) {
    final info = data['explanation'];
    final guide = data.length == 3 ? Guide(data) : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (info != null) ...[
          panel([
            const Text('پوستت در این عکس', style: sub),
            gap,
            Text(
              fa(info['summary']),
              style: const TextStyle(fontSize: 17, height: 1.8),
            ),
            gap,
            Text(fa(info['why']), style: hint),
          ]),
          gap,
        ],
        if (data['products'] != null) ...[
          const Text('محصولات پیشنهادی', style: sub),
          gap,
          for (final row in data['products'])
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: panel([
                Row(
                  children: [
                    Bottle(row['kind']),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(fa(row['name']), style: sub),
                          Text(fa(row['reason']), style: hint),
                        ],
                      ),
                    ),
                  ],
                ),
              ]),
            ),
        ],
        if (guide != null) ...[
          for (int i = 0; i < 2; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: panel([
                Text('مراقبت ${times[i]}', style: sub),
                for (final step in guide.steps.where(
                  (item) => item.period == i,
                ))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Text(clock(step.minute)),
                    title: Text(fa(step.product)),
                    subtitle: Text(fa(step.detail)),
                  ),
              ], color: i == 0 ? sand : lilac),
            ),
        ],
        if (info != null) ...[gap, Text(fa(info['caution']), style: hint)],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final ready = stored != null && !editing;
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('راهنمای پوست'),
          automaticallyImplyLeading: !busy,
        ),
        body: SafeArea(
          child: loading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (error != null) ...[Text(error!, style: sub), gap],
                    if (!busy) archives(),
                    if (analysis == null &&
                        error == null &&
                        care.guides.isEmpty)
                      panel([
                        const Icon(CupertinoIcons.camera, size: 38),
                        gap,
                        const Text(
                          'اول یک عکس رو بررسی کن تا پیشنهادها با پوستت هماهنگ باشن.',
                          textAlign: TextAlign.center,
                        ),
                        gap,
                        FilledButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('برگشت به بررسی'),
                        ),
                      ]),
                    if (analysis != null && !busy) ...[
                      if (entries.length > 1)
                        DropdownButtonFormField<Analysis>(
                          itemHeight: null,
                          value: analysis,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'بررسی انتخابی',
                          ),
                          items: [
                            for (final a in entries)
                              DropdownMenuItem(
                                value: a,
                                child: Text(
                                  '${fa(a.date)} ${care.guides.containsKey(a.id) ? '• برنامه دارد' : ''}',
                                ),
                              ),
                          ],
                          onChanged: (val) => setState(() {
                            analysis = val;
                            editing = false;
                            answers.clear();
                            if (val == widget.analysis)
                              answers.addAll(widget.answers ?? {});
                            error = null;
                          }),
                        )
                      else
                        Text('بررسی ${fa(analysis!.date)}', style: hint),
                      gap,
                      if (ready) ...[
                        content(stored!.data),
                        gap,
                        Text(
                          care.active == analysis!.id
                              ? 'برنامه‌ی فعلی تقویم'
                              : 'برنامه‌ی قبلی',
                          style: sub,
                        ),
                        TextButton(
                          onPressed: () => setState(() => editing = true),
                          child: const Text('دریافت برنامه‌ی تازه'),
                        ),
                      ] else ...[
                        Questions(answers),
                        gap,
                        if (devMode)
                          SwitchListTile(
                            title: const Text('آزمایش با جمینای'),
                            subtitle: const Text('فقط نسخه‌ی توسعه'),
                            value: gemini,
                            onChanged: (v) => setState(() {
                              token.clear();
                              gemini = v;
                              tested = false;
                              error = null;
                            }),
                          ),
                        TextField(
                          controller: token,
                          obscureText: true,
                          autocorrect: false,
                          enableSuggestions: false,
                          textDirection: TextDirection.ltr,
                          keyboardType: TextInputType.visiblePassword,
                          onChanged: (_) => setState(() => tested = false),
                          decoration: InputDecoration(
                            labelText: gemini
                                ? 'کلید جمینای'
                                : 'کلید گپ‌جی‌پی‌تی',
                          ),
                        ),
                        gap,
                        Text(
                          gemini && !tested
                              ? 'اول یک پیام کوتاه برای آزمایش اتصال می‌فرستیم. هیچ اطلاعاتی از پوستت ارسال نمی‌شه.'
                              : 'با تأیید تو، فقط اندازه‌گیری‌های همین بررسی و جواب‌های بالا به ${gemini ? 'گوگل' : 'گپ‌جی‌پی‌تی'} می‌ره. عکس، اسم و تاریخچه فرستاده نمی‌شن. سرویس ممکنه داده‌ها رو نگه داره و هزینه بگیره. کلید روی گوشی ذخیره نمی‌شه.',
                          style: hint,
                        ),
                        gap,
                        if (!gemini || tested) ...[
                          const Text(
                            'نتیجه روی گوشی ذخیره و جایگزین برنامه و تیک‌های امروز می‌شه. یادآورها طبق تنظیمات قبلی می‌مونن. این راهنما تشخیص پزشکی نیست.',
                            style: hint,
                          ),
                          gap,
                        ],
                        FilledButton(
                          onPressed: run,
                          child: Text(
                            gemini && !tested
                                ? 'آزمایش اتصال'
                                : tested
                                ? 'اتصال برقرار شد • تأیید و ارسال'
                                : 'تأیید و ساخت برنامه',
                          ),
                        ),
                        if (stored != null)
                          TextButton(
                            onPressed: () => setState(() => editing = false),
                            child: const Text('نمایش برنامه‌ی قبلی'),
                          ),
                      ],
                    ],
                    if (busy) ...[
                      const Orbit(),
                      gap,
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          gemini && !tested
                              ? 'بررسی اتصال به مدل'
                              : saving
                              ? 'ذخیره روی گوشی'
                              : '${fa(parts.length)} از ۳ بخش آماده‌ست',
                          style: sub,
                        ),
                      ),
                      gap,
                      LinearProgressIndicator(
                        value: parts.isEmpty ? null : parts.length / 3,
                        color: ink,
                        backgroundColor: lilac,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      if (!saving)
                        TextButton(
                          onPressed: cancel,
                          child: const Text('توقف درخواست'),
                        ),
                      AnimatedSize(
                        duration: motion(context),
                        alignment: Alignment.topCenter,
                        child: content(parts),
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}
