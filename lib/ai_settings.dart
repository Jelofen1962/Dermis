import 'dart:async';
import 'dart:convert';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'care.dart';
import 'gap_api.dart';

enum AssistantMode {
  offline('فقط روی گوشی', 'بررسی عکس بدون ارسال اطلاعات'),
  gap('گپ‌جی‌پی‌تی', gapModel),
  gemini('جمینای • توسعه', geminiModel);

  const AssistantMode(this.title, this.subtitle);
  final String title, subtitle;
  static Iterable<AssistantMode> get available =>
      values.where((mode) => mode != gemini || devMode);
}

// Credentials never enter Care, scan files, or model prompts.
class AiPreferences extends ChangeNotifier {
  static final shared = AiPreferences();
  static const _vault = FlutterSecureStorage();
  static const _slot = 'dermis.ai.v1';
  AssistantMode _mode = AssistantMode.gap;
  String _model = gapModel;
  final customModels = <String>{};
  String get model => _model;
  AssistantMode get mode => _mode;
  final _keys = <AssistantMode, String>{};
  final _saved = <AssistantMode>{};
  bool unreadable = false;
  bool remembers(AssistantMode mode) => _saved.contains(mode);
  String? keyFor(AssistantMode mode) => _keys[mode];
  bool get ready => keyFor(_mode) != null;
  String get status => _mode == AssistantMode.offline
      ? _mode.title
      : '${_mode.title} • ${ready ? 'کلید وارد شده' : 'نیاز به کلید'}';

  Future<void> restore() async {
    customModels.clear();
    try {
      final raw = await _vault.read(key: _slot);
      final data = raw == null
          ? {'provider': AssistantMode.gap.name}
          : jsonDecode(raw) as Map<String, dynamic>;
      final mode = AssistantMode.available
          .where((e) => e.name == data['provider'])
          .firstOrNull;
      final keys = <AssistantMode, String>{};
      for (final p in AssistantMode.available) {
        final key = data[p.name];
        if (p != AssistantMode.offline && key is String && key.isNotEmpty)
          keys[p] = key;
      }
      final stored = data['gapModel'];
      _model = stored is String && validGapModel(stored) ? stored : gapModel;
      final ids = data['customModels'];
      if (ids is List)
        customModels.addAll(ids.whereType<String>().where(validGapModel));
      customModels.add(_model);
      customModels.removeAll([gapModel, gemmaModel]);
      _mode = mode ?? AssistantMode.offline;
      _keys
        ..clear()
        ..addAll(keys);
      _saved
        ..clear()
        ..addAll(keys.keys);
      unreadable = false;
    } catch (_) {
      _keys.clear();
      _saved.clear();
      _model = gapModel;
      _mode = AssistantMode.offline;
      unreadable = true;
    }
    notifyListeners();
  }

  Future<void> apply(
    AssistantMode mode, {
    String? key,
    String? model,
    Set<String>? models,
    bool remember = false,
  }) async {
    if (!AssistantMode.available.contains(mode))
      throw StateError('Unavailable');
    final nextModel = mode == AssistantMode.gap ? model ?? _model : _model;
    if (!validGapModel(nextModel) || (key != null && !validApiKey(key))) {
      throw const FormatException();
    }
    final updated = {...(models ?? customModels), nextModel}
      ..removeAll([gapModel, gemmaModel]);
    if (!updated.every(validGapModel)) throw const FormatException();
    final keys = {..._keys};
    final saved = {..._saved};
    if (mode != AssistantMode.offline) {
      if (key == null) {
        keys.remove(mode);
      } else {
        keys[mode] = key;
      }
      if (remember && key != null) {
        saved.add(mode);
      } else {
        saved.remove(mode);
      }
    }
    final next = key == null && mode != AssistantMode.offline
        ? (mode == _mode ? AssistantMode.offline : _mode)
        : mode;
    await _vault.write(
      key: _slot,
      value: jsonEncode({
        'provider': next.name,
        'gapModel': nextModel,
        'customModels': updated.toList(),
        for (final p in saved) p.name: keys[p],
      }),
    );
    customModels
      ..clear()
      ..addAll(updated);
    _model = nextModel;
    _mode = next;
    _keys
      ..clear()
      ..addAll(keys);
    _saved
      ..clear()
      ..addAll(saved);
    unreadable = false;
    notifyListeners();
  }
}

class AiLink extends StatelessWidget {
  const AiLink({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AiPreferences.shared,
    builder: (_, child) => ListTile(
      leading: const CircleAvatar(
        backgroundColor: lilac,
        foregroundColor: ink,
        child: Icon(CupertinoIcons.wand_stars),
      ),
      title: const Text('تنظیمات هوش مصنوعی', style: sub),
      subtitle: Text(AiPreferences.shared.status, style: hint),
      trailing: const Icon(CupertinoIcons.chevron_left),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => const AiSettings()),
      ),
    ),
  );
}

class AiSettings extends StatefulWidget {
  const AiSettings({super.key});
  @override
  State<AiSettings> createState() => _AiSettingsState();
}

class _AiSettingsState extends State<AiSettings> {
  final settings = AiPreferences.shared;
  late final model = TextEditingController(text: settings.model);
  late final models = {...settings.customModels};
  final input = TextEditingController();
  late AssistantMode choice = settings.mode;
  late bool remember = settings.remembers(choice);
  bool busy = false;
  String? error;
  String? get existing => settings.keyFor(choice);
  bool get offline => choice == AssistantMode.offline;

  @override
  void dispose() {
    model.dispose();
    input.dispose();
    super.dispose();
  }

  void select(AssistantMode mode) {
    if (mode == choice || busy) return;
    setState(() {
      choice = mode;
      input.clear();
      remember = settings.remembers(mode);
      error = null;
    });
  }

  bool get needsTest =>
      !offline &&
      (choice == AssistantMode.gemini ||
          existing == null ||
          input.text.trim().isNotEmpty ||
          model.text.trim() != settings.model);

  Future<void> save({bool remove = false, bool test = false}) async {
    if (busy) return;
    final typed = input.text.trim();
    final key = offline || remove
        ? null
        : typed.isEmpty
        ? existing
        : typed;
    if (!offline && !remove && key == null) {
      setState(() => error = 'لطفاً کلید را وارد کنید.');
      return;
    }
    final id = choice == AssistantMode.gap && !remove
        ? model.text.trim()
        : settings.model;
    if (!validGapModel(id)) {
      setState(() => error = 'شناسه‌ی مدل را بررسی کنید.');
      return;
    }
    if (key != null && !validApiKey(key)) {
      setState(() => error = 'کلید دسترسی را بررسی کنید.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    FocusManager.instance.primaryFocus?.unfocus();
    bool checking = key != null && test;
    try {
      if (checking) {
        final client = http.Client();
        try {
          await GuideApi(
            client,
            model: id,
            gemini: choice == AssistantMode.gemini,
          ).testConnection(key).timeout(const Duration(seconds: 40));
        } finally {
          client.close();
        }
      }
      checking = false;
      if (!mounted) return;
      await settings.apply(
        choice,
        key: key,
        remember: remember,
        model: id,
        models: choice == AssistantMode.gap ? models : null,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            remove ? 'کلید پاک شد.' : 'تنظیمات هوش مصنوعی به‌روز شد.',
          ),
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      if (mounted)
        setState(() {
          busy = false;
          error = e is ProviderError
              ? e.message
              : checking
              ? 'اتصال تأیید نشد. کلید قبلی تغییری نکرد.'
              : 'ذخیره انجام نشد. تنظیمات امنیتی گوشی را بررسی کنید.';
        });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('هوش مصنوعی'),
        automaticallyImplyLeading: !busy,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 34),
          children: [
            const Text('انتخاب راهنمای شما', style: titleStyle),
            gap,
            if (settings.unreadable)
              const Text(
                'دسترسی به کلیدها ممکن نشد. ذخیره‌ی دوباره، جایگزین تنظیمات قبلی می‌شود.',
              ),
            panel([
              for (final mode in AssistantMode.available)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  onTap: busy ? null : () => select(mode),
                  selected: choice == mode,
                  leading: Icon(
                    mode == choice
                        ? CupertinoIcons.check_mark_circled_solid
                        : CupertinoIcons.circle,
                    color: mode == choice ? ink : quiet,
                  ),
                  title: Text(mode.title, style: sub),
                  subtitle: Text(
                    mode == AssistantMode.gap ? settings.model : mode.subtitle,
                    style: hint,
                    textDirection: mode == AssistantMode.offline
                        ? TextDirection.rtl
                        : TextDirection.ltr,
                    textAlign: mode == AssistantMode.offline
                        ? TextAlign.start
                        : TextAlign.end,
                    softWrap: true,
                  ),
                ),
            ], pad: 8),
            gap,
            if (choice == AssistantMode.gap) ...[
              panel([
                const Text('مدل گپ‌جی‌پی‌تی', style: sub),
                const Text(
                  'یک مدل انتخاب کنید یا شناسه‌ی مدل دلخواهتان را وارد کنید.',
                  style: hint,
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final entry in {
                      gapModel: 'DeepSeek Flash',
                      gemmaModel: 'Gemma',
                      for (final id in models) id: id,
                    }.entries)
                      ChoiceChip(
                        label: Text(entry.value),
                        selected: model.text.trim() == entry.key,
                        onSelected: busy
                            ? null
                            : (_) => setState(() {
                                model.text = entry.key;
                                error = null;
                              }),
                      ),
                  ],
                ),
                TextField(
                  controller: model,
                  enabled: !busy,
                  autocorrect: false,
                  enableSuggestions: false,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(labelText: 'شناسه‌ی مدل'),
                  onChanged: (_) => setState(() => error = null),
                ),
                Wrap(
                  children: [
                    TextButton(
                      onPressed:
                          busy ||
                              !validGapModel(model.text.trim()) ||
                              {
                                gapModel,
                                gemmaModel,
                                ...models,
                              }.contains(model.text.trim())
                          ? null
                          : () => setState(() => models.add(model.text.trim())),
                      child: const Text('افزودن به فهرست'),
                    ),
                    if (models.contains(model.text.trim()))
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => setState(() {
                                models.remove(model.text.trim());
                                model.text = gapModel;
                              }),
                        child: const Text('حذف مدل'),
                      ),
                  ],
                ),
                const Text(
                  'برای نگهداری فهرست، تنظیمات را ذخیره کنید.',
                  style: hint,
                ),
              ]),
              gap,
            ],
            if (!offline)
              panel([
                Text(
                  existing == null ? 'کلید دسترسی' : 'تغییر کلید دسترسی',
                  style: sub,
                ),
                if (existing != null)
                  const Text(
                    'برای حفظ کلید قبلی، این بخش را خالی بگذارید.',
                    style: hint,
                  ),
                gap,
                TextField(
                  key: ValueKey(choice),
                  controller: input,
                  enabled: !busy,
                  obscureText: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  enableIMEPersonalizedLearning: false,
                  autofillHints: null,
                  keyboardType: TextInputType.visiblePassword,
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(
                    labelText: existing == null ? 'کلید شخصی' : 'کلید جدید',
                    prefixIcon: const Icon(CupertinoIcons.lock),
                  ),
                  onChanged: (_) => setState(() => error = null),
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('ذخیره‌ی کلید روی این گوشی'),
                  subtitle: Text(
                    remember
                        ? 'ذخیره‌ی رمزگذاری‌شده روی گوشی'
                        : 'فقط تا زمانی که برنامه باز است',
                    style: hint,
                  ),
                  value: remember,
                  onChanged: busy ? null : (v) => setState(() => remember = v),
                ),
                if (existing != null)
                  TextButton(
                    onPressed: busy
                        ? null
                        : () async {
                            final ok = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: Text('کلید ${choice.title} حذف شود؟'),
                                content: const Text(
                                  'برنامه‌های ذخیره‌شده باقی می‌مانند.',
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
                            if (mounted && ok == true) await save(remove: true);
                          },
                    child: const Text('حذف کلید'),
                  ),
              ])
            else
              panel([
                const Text(
                  'بررسی عکس، تاریخچه و تقویم همچنان در دسترس‌اند. درخواستی به راهنمای آنلاین ارسال نمی‌شود. می‌توانید کلیدهای قبلی را در بخش هر سرویس حذف کنید.',
                  style: hint,
                ),
              ]),
            gap,
            if (!offline) ...[
              const Text(
                'برای آزمایش اتصال فقط یک پیام کوتاه می‌فرستیم. عکس و نتیجه‌ی بررسی ارسال نمی‌شوند. آزمایش ممکن است هزینه داشته باشد.',
                style: hint,
              ),
              gap,
            ],
            if (error != null) ...[
              Semantics(liveRegion: true, child: Text(error!, style: sub)),
              gap,
            ],
            FilledButton(
              onPressed: busy ? null : () => save(test: needsTest),
              child: Text(
                busy
                    ? 'لطفاً کمی صبر کنید…'
                    : !needsTest
                    ? 'ذخیره‌ی تنظیمات'
                    : 'آزمایش اتصال و ذخیره',
              ),
            ),
            if (choice == AssistantMode.gap && !needsTest)
              TextButton(
                onPressed: busy ? null : () => save(test: true),
                child: const Text('آزمایش اتصال و ذخیره'),
              ),
            if (choice == AssistantMode.gap && needsTest)
              TextButton(
                onPressed: busy ? null : () => save(test: false),
                child: const Text('ذخیره بدون آزمایش اتصال'),
              ),
          ],
        ),
      ),
    ),
  );
}
