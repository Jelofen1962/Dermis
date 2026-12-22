import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:http/http.dart' as http;
import 'advice.dart';
import 'ai_settings.dart';
import 'care.dart';
import 'package:flutter/services.dart' show Uint8List;
import 'skin_profile.dart';
import 'catalog.dart';
import 'elements.dart';
import 'gap_api.dart';
import 'history.dart';
import 'shop.dart';

class AdvicePage extends StatefulWidget {
  final Analysis? analysis;
  final Map<int, String>? answers;
  final bool rememberAnswers;
  final bool livePhoto;
  const AdvicePage({
    this.analysis,
    this.livePhoto = false,
    this.answers,
    this.rememberAnswers = true,
    super.key,
  });
  @override
  State<AdvicePage> createState() => _AdvicePageState();
}

class _AdvicePageState extends State<AdvicePage> {
  final care = Care.shared;
  final ai = AiPreferences.shared;
  final answers = <int, String>{};
  Map<String, String> profile = {};
  bool sharePhoto = false, shareProfile = false;
  String? shopping;
  bool get canSendPhoto =>
      widget.livePhoto && analysis != null && analysis == widget.analysis;
  void resetConsent() {
    sharePhoto = false;
    shareProfile = false;
  }

  void changedProvider() {
    if (mounted) setState(resetConsent);
  }

  Widget catalogToggle(String id) => SwitchListTile.adaptive(
    contentPadding: EdgeInsets.zero,
    title: const Text('یافتن محصولات در دیجی‌کالا'),
    subtitle: const Text(
      'دیجی‌کالا فقط واژه‌های عمومی را دریافت می‌کند. هنگام ساخت برنامه، نام محصولات پیداشده و مشخصاتِ تأییدشده در یک درخواست دوم (با هزینه) به مدل فرستاده می‌شود. ترکیبات را خودتان بررسی کنید.',
      style: hint,
    ),
    value: shopping == id,
    onChanged: (v) => setState(() => shopping = v ? id : null),
  );
  void restoreAnswers() {
    final id = analysis?.id;
    resetConsent();
    shopping = null;
    answers.clear();
    if (id == null) return;
    if (care.resume.guideId != id) care.resume.offsets.remove('guide');
    care.resume.guideId = id;
    if (analysis == widget.analysis && !widget.rememberAnswers)
      answers.addAll(widget.answers ?? {});
    answers.addAll(care.resume.answers(id));
    care.resume.checkpoint();
  }

  void remember() {
    if (analysis == widget.analysis && !widget.rememberAnswers) {
      widget.answers
        ?..clear()
        ..addAll(answers);
      return;
    }
    care.resume.record(analysis!.id, answers);
    care.resume.checkpoint();
  }

  Analysis? analysis;
  List<Analysis> entries = [];
  bool loading = true, busy = false, editing = false, saving = false;
  http.Client? request;
  String? error;
  Json parts = {};
  Guide? get stored => care.guides[analysis?.id];
  @override
  void initState() {
    super.initState();
    ai.addListener(changedProvider);
    load();
  }

  Future<void> load() async {
    try {
      profile = SkinProfile.forGuide(await SkinProfile.read());
    } catch (_) {}
    if (!mounted) return;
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
          entries.where((a) => a.id == care.resume.guideId).firstOrNull ??
          entries.where((a) => a.id == care.active).firstOrNull ??
          entries.firstOrNull;
      if (mounted) restoreAnswers();
    } catch (_) {
      error = 'تاریخچه باز نشد. دوباره امتحان کنید.';
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  void dispose() {
    ai.removeListener(changedProvider);
    request?.close();
    super.dispose();
  }

  void cancel() {
    request?.close();
    setState(() {
      request = null;
      busy = false;
      parts = {};
      error = 'درخواست متوقف شد. ممکن است هزینه‌ی بخش ارسال‌شده محاسبه شود.';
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
              'برنامه‌ی ${moment(DateTime.fromMicrosecondsSinceEpoch(int.parse(id)))}',
            ),
            subtitle: Text(
              id == care.active ? 'برنامه‌ی فعلی تقویم' : 'بدون ذخیره‌ی عکس',
            ),
            children: [
              content(care.guides[id]!.data, id: id),
              TextButton(
                onPressed: () async {
                  final yes = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('این برنامه حذف شود؟'),
                      content: const Text(
                        'با حذف برنامه‌ی فعال، تقویم به روتین اولیه بازمی‌گردد.',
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
    final key = ai.keyFor(ai.mode);
    if (key == null) return;
    final target = analysis!;
    final includePhoto = sharePhoto && canSendPhoto;
    final included = shareProfile ? profile : const <String, String>{};
    final shop = shopping == target.id;
    final gemini = ai.mode == AssistantMode.gemini;
    final model = ai.model;
    resetConsent();
    final client = http.Client();
    final service = GuideApi(
      client,
      gemini: ai.mode == AssistantMode.gemini,
      model: ai.model,
    );
    setState(() {
      error = null;
      busy = true;
      request = client;
      parts = {};
    });
    FocusManager.instance.primaryFocus?.unfocus();
    bool current() => mounted && request == client;
    try {
      Uint8List? photo;
      if (includePhoto) {
        try {
          photo = await bridge.invokeMethod<Uint8List>('originalPhoto');
        } catch (_) {}
        if (!current()) return;
        if (photo == null)
          throw const ProviderError(
            'اصل عکس در دسترس نیست یا بیش از ۸ مگابایت است. عکس دیگری انتخاب کنید یا بدون عکس ادامه دهید.',
          );
      }
      final result = await service
          .generate(key, prompt(target, answers, profile: included), (data) {
            if (current()) setState(() => parts = data);
          }, photo: photo)
          .timeout(const Duration(seconds: 100));
      if (!current()) return;
      setState(() => saving = true);
      await care.install(target.id, result);
      if (shop) {
        unawaited(
          Shop.shared.find(
            target.id,
            result,
            key: key,
            gemini: gemini,
            model: model,
            profile: included,
          ),
        );
      }
      if (current()) {
        editing = false;
        parts = {};
      }
    } catch (e) {
      if (current())
        error = saving
            ? 'ذخیره نشد. فضای گوشی را بررسی کنید.'
            : switch (e) {
                ProviderError() => e.message,
                TimeoutException() =>
                  'زمان انتظار پایان یافت. پیش از تلاش دوباره، مصرف حسابتان را بررسی کنید.',
                FormatException() || TypeError() =>
                  'ساختار پاسخ کامل نبود. برنامه‌ی شما تغییری نکرد.',
                _ => 'اتصال کامل نشد. اینترنت و دسترسی مدل را بررسی کنید.',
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

  Widget content(Json data, {String? id}) {
    final info = data['explanation'];
    final guide = data.length == 3 ? Guide(data) : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (info != null) ...[
          panel([
            const Text('پوست شما در این عکس', style: sub),
            gap,
            Text(
              fa(info['summary']),
              style: const TextStyle(fontSize: 17, height: 1.8),
            ),
            gap,
            const Text('اولویت‌های مراقبت و دلیل آن‌ها', style: sub),
            Text(fa(info['why']), style: hint),
          ]),
          gap,
        ],
        if (data['products'] != null) ...[
          const Text('محصولات پیشنهادی', style: sub),
          if (guide != null && id != null) catalogToggle(id),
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
                if (id != null)
                  ListenableBuilder(
                    listenable: Shop.shared,
                    builder: (_, _) {
                      final pick = Shop.shared.picks[id]?[row['id']];
                      final status = Shop.shared.status[id];
                      if (pick == null) {
                        return status == null
                            ? const SizedBox.shrink()
                            : Text(status, style: hint);
                      }
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(fa(pick.title)),
                        subtitle: const Text('انتخاب هوش مصنوعی از دیجی‌کالا'),
                        trailing: const Icon(Icons.open_in_new, size: 18),
                        onTap: () async {
                          try {
                            await bridge.invokeMethod<void>(
                              'digikala',
                              'https://www.digikala.com/product/dkp-${pick.id}/',
                            );
                          } catch (_) {}
                        },
                      );
                    },
                  ),
                if (guide != null && id != null && shopping == id)
                  ProductMatches(
                    productSearch(row['kind'], row['name']),
                    key: ValueKey((id, row['id'], row['name'])),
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
              : ResumeScroll(
                  busy ? "generation" : "guide",
                  ListView(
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
                            'ابتدا عکسی برای بررسی انتخاب کنید تا پیشنهادها با پوستتان هماهنگ باشند.',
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
                                    '${moment(a.time)} ${care.guides.containsKey(a.id) ? '• برنامه دارد' : ''}',
                                  ),
                                ),
                            ],
                            onChanged: (val) => setState(() {
                              analysis = val;
                              editing = false;
                              restoreAnswers();
                              error = null;
                            }),
                          )
                        else
                          Text('بررسی ${moment(analysis!.time)}', style: hint),
                        gap,
                        if (ready) ...[
                          content(stored!.data, id: analysis!.id),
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
                          Questions(
                            answers,
                            key: ValueKey(analysis!.id),
                            onChange: remember,
                          ),
                          gap,
                          panel([const AiLink()], pad: 4),
                          gap,
                          ListenableBuilder(
                            listenable: ai,
                            builder: (_, child) => ai.ready
                                ? Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      if (canSendPhoto)
                                        CheckboxListTile(
                                          contentPadding: EdgeInsets.zero,
                                          title: const Text(
                                            'ارسال اصل عکس برای همین درخواست',
                                          ),
                                          subtitle: const Text(
                                            'فقط برای مدل تصویری با پشتیبانی از gzip. فایل اصلی تا ۸ مگابایت، همراه با چهره و اطلاعات احتمالی مکان دوربین ارسال می‌شود.',
                                            style: hint,
                                          ),
                                          value: sharePhoto,
                                          onChanged: (v) => setState(
                                            () => sharePhoto = v == true,
                                          ),
                                        ),
                                      if (profile.isNotEmpty)
                                        CheckboxListTile(
                                          contentPadding: EdgeInsets.zero,
                                          title: const Text(
                                            'ارسال مشخصات و شرایط پوستی برای همین درخواست',
                                          ),
                                          subtitle: Text(
                                            profile.keys.join('، '),
                                            style: hint,
                                          ),
                                          value: shareProfile,
                                          onChanged: (v) => setState(
                                            () => shareProfile = v == true,
                                          ),
                                        ),
                                      catalogToggle(analysis!.id),
                                      Text(
                                        'با تأیید شما، اندازه‌گیری‌ها، پاسخ‌های اختیاری و موارد انتخاب‌شده به ${ai.mode.title} ارسال می‌شوند. ممکن است سرویس اطلاعات را نگه دارد و هزینه دریافت کند.',
                                        style: hint,
                                      ),
                                      gap,
                                      const Text(
                                        'برنامه‌ی تازه جایگزین روتین امروز می‌شود و علامت‌های امروز را پاک می‌کند. ساعت یادآورها تغییر نمی‌کند. این راهنما تشخیص پزشکی نیست.',
                                        style: hint,
                                      ),
                                      gap,
                                      FilledButton(
                                        onPressed: run,
                                        child: const Text(
                                          'تأیید و ساخت برنامه',
                                        ),
                                      ),
                                    ],
                                  )
                                : const Text(
                                    'برای دریافت برنامه، سرویس و کلید خود را در تنظیمات هوش مصنوعی ثبت کنید.',
                                    style: hint,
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
                            saving
                                ? 'ذخیره روی گوشی'
                                : '${fa(parts.length)} از ۳ بخش آماده است',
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
                  key: ValueKey((busy, analysis?.id)),
                ),
        ),
      ),
    );
  }
}
