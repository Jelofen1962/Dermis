import 'dart:async';
import 'package:flutter/material.dart';
import 'care.dart';

typedef Pack = Map<String, dynamic>;
final _modelChanges = ValueNotifier<int>(0);

Future<Pack> modelStatus() async =>
    (await bridge.invokeMapMethod<String, dynamic>('modelStatus'))!;

Future<ScanMode?> prepareScan(BuildContext context) async {
  final care = Care.shared;
  if (care.mode == ScanMode.online) return ScanMode.online;
  final pack = await modelStatus();
  if (pack['installed'] && pack['enabled']) return care.mode;
  return offerModels(context, pack);
}

Future<ScanMode?> offerModels(
  BuildContext context,
  Pack pack, {
  bool upgrade = false,
  bool fromSelector = false,
}) async {
  if (!context.mounted) return null;
  return showModalBottomSheet<ScanMode>(
    context: context,
    isDismissible: false,
    enableDrag: false,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ModelControl(
          initial: pack,
          upgrade: upgrade,
          fromSelector: fromSelector,
        ),
      ),
    ),
  );
}

class ModelControl extends StatefulWidget {
  const ModelControl({
    this.initial,
    this.upgrade = false,
    this.fromSelector = false,
    super.key,
  });
  final Pack? initial;
  final bool upgrade, fromSelector;

  @override
  State<ModelControl> createState() => _ModelControlState();
}

class _ModelControlState extends State<ModelControl> {
  Pack? pack;
  Timer? timer;
  bool busy = false;
  bool remember = true;
  void skip() {
    final care = Care.shared;
    if (widget.upgrade) {
      Navigator.pop(context);
      return;
    }
    care.skipOffer = remember;
    if (remember) care.mode = ScanMode.online;
    care.save(context);
    Navigator.pop(context, ScanMode.online);
  }

  String? error;
  bool get sheet => widget.initial != null;

  @override
  void initState() {
    super.initState();
    pack = widget.initial;
    if (pack == null || (pack!['progress'] as int) >= 0) refresh();
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> refresh() async {
    try {
      final data = await modelStatus();
      if (!mounted) return;
      setState(() => pack = data);
      if (data['progress'] >= 0) {
        timer ??= Timer.periodic(
          const Duration(milliseconds: 400),
          (_) => refresh(),
        );
      } else {
        timer?.cancel();
        timer = null;
      }
    } catch (_) {
      if (mounted) setState(() => error = 'وضعیت مدل‌ها در دسترس نیست.');
    }
  }

  Future<void> change(bool value) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (pack!['installed']) {
        await bridge.invokeMethod('enableModels', value);
      } else {
        final task = bridge.invokeMethod<String>('downloadModels');
        timer ??= Timer.periodic(
          const Duration(milliseconds: 400),
          (_) => refresh(),
        );
        final result = await task;
        if (result == 'space') {
          error = 'فضای گوشی کافی نیست. کمی فضا آزاد کنید.';
        } else if (result != 'ok' && result != 'cancel') {
          error = 'دانلود کامل نشد. اتصال اینترنت را بررسی کنید.';
        }
      }
      await refresh();
      _modelChanges.value++;
      if (mounted && !sheet && pack!['installed']) {
        Care.shared.mode = pack!['enabled'] ? ScanMode.smart : ScanMode.online;
        Care.shared.save(context);
      }
      if (mounted && sheet && pack!['installed'] && pack!['enabled']) {
        Care.shared.mode = ScanMode.smart;
        Care.shared.skipOffer = false;
        Care.shared.save(context);
        Navigator.pop(context, ScanMode.smart);
      }
    } catch (_) {
      error = 'دوباره تلاش کنید.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String size(int bytes) => '${fa((bytes / 1000000).ceil())} مگابایت';

  @override
  Widget build(BuildContext context) {
    final data = pack;
    if (data == null) {
      if (error == null) return const Text('مدل‌های بررسی عکس', style: sub);
      return TextButton(onPressed: refresh, child: Text(error!));
    }
    final installed = data['installed'] == true;
    final enabled = installed && data['enabled'] == true;
    final progress = data['progress'] as int;
    return PopScope(
      canPop: !busy,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (installed && !sheet && !widget.upgrade)
            SwitchListTile.adaptive(
              title: const Text('مدل‌های بررسی عکس'),
              subtitle: Text(
                enabled ? 'فعال روی گوشی' : 'خاموش · فایل‌ها حفظ شده‌اند',
              ),
              value: enabled,
              onChanged: busy ? null : change,
            )
          else ...[
            Text(
              widget.upgrade && !widget.fromSelector
                  ? 'لایه‌های هوشمند'
                  : 'اسکن عمیق',
              style: sub,
            ),
            const SizedBox(height: 6),
            Text(
              widget.upgrade && !widget.fromSelector && !installed
                  ? 'برای دیدن نقشه‌های رنگ و بافت، مدل‌ها را دانلود کنید و عکس را دوباره بررسی کنید.'
                  : enabled
                  ? 'برای دیدن لایه‌ها باید عکس با مدل‌های هوشمند بررسی شود.'
                  : installed
                  ? 'برای اسکن عمیق مدل‌ها را روشن کنید.'
                  : 'این مدل‌ها با جدا کردن نواحی صورت می‌توانند دقت بررسی رنگ و بافت پوست را بهتر کنند.',
              style: hint,
            ),
            if (!installed)
              Text(
                'دانلود ${size(data['bytes'])} · فضای لازم ${size(data['space'] + 33554432)}',
                style: hint,
              ),
            gap,
            if (busy || progress >= 0) ...[
              LinearProgressIndicator(
                value: progress < 0 ? null : progress / 100,
                borderRadius: BorderRadius.circular(8),
              ),
              TextButton(
                onPressed: () => bridge.invokeMethod('cancelModels'),
                child: Text('لغو دانلود ${fa(progress < 0 ? 0 : progress)}٪'),
              ),
            ] else ...[
              FilledButton(
                onPressed: () => change(true),
                child: Text(
                  enabled
                      ? 'انتخاب حالت هوشمند'
                      : installed
                      ? 'روشن کردن مدل‌ها'
                      : 'دانلود مدل‌ها',
                ),
              ),
              if (sheet && !widget.upgrade) ...[
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: remember,
                  onChanged: (v) => setState(() => remember = v == true),
                  title: const Text('دیگر این پیام را نشان نده'),
                ),
                const Text(
                  'با «فعلاً نه» بررسی آنلاین را ادامه می‌دهید.',
                  style: hint,
                ),
              ],
              if (sheet)
                TextButton(
                  onPressed: skip,
                  child: Text(widget.upgrade ? 'بازگشت' : 'فعلاً نه'),
                ),
            ],
          ],
          if (error != null) Text(error!, style: hint),
        ],
      ),
    );
  }
}

Future<void> selectMode(BuildContext context, ScanMode mode) async {
  final care = Care.shared;
  try {
    final pack = await modelStatus();
    if (!context.mounted) return;
    if (mode == ScanMode.smart && pack['installed'] != true) {
      await offerModels(context, pack, upgrade: true, fromSelector: true);
      return;
    }
    if (pack['installed'] == true &&
        pack['enabled'] != (mode == ScanMode.smart)) {
      await bridge.invokeMethod('enableModels', mode == ScanMode.smart);
    }
    if (!context.mounted) return;
    _modelChanges.value++;
    care.mode = mode;
    care.skipOffer = mode == ScanMode.online;
    await care.save(context);
  } catch (_) {
    if (context.mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تغییر روش بررسی انجام نشد.')),
      );
  }
}

class ScanSelector extends StatefulWidget {
  const ScanSelector({super.key, this.message});
  final String? message;
  @override
  State<ScanSelector> createState() => _ScanSelectorState();
}

class _ScanSelectorState extends State<ScanSelector> {
  late Future<Pack> status = modelStatus();
  bool updating = false;
  @override
  void initState() {
    super.initState();
    _modelChanges.addListener(refresh);
  }

  void refresh() {
    if (!mounted) return;
    final next = modelStatus();
    setState(() {
      status = next;
    });
  }

  @override
  void dispose() {
    _modelChanges.removeListener(refresh);
    super.dispose();
  }

  Future<void> select(ScanMode mode) async {
    if (updating) return;
    updating = true;
    try {
      await selectMode(context, mode);
    } finally {
      updating = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final care = Care.shared;
    return ListenableBuilder(
      listenable: care,
      builder: (context, _) => Container(
        decoration: BoxDecoration(
          color: card,
          borderRadius: BorderRadius.circular(26),
        ),
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            Row(
              children: [
                for (final mode in ScanMode.values)
                  Expanded(
                    child: Semantics(
                      selected: mode == care.mode,
                      child: AnimatedContainer(
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 210),
                        decoration: BoxDecoration(
                          color: mode == care.mode ? lilac : Colors.transparent,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: TextButton.icon(
                          icon: Icon(
                            mode == ScanMode.online
                                ? Icons.cloud_outlined
                                : Icons.layers_outlined,
                            size: 20,
                            color: heading,
                          ),
                          label: Text(
                            mode == ScanMode.online ? 'آنلاین' : 'هوشمند',
                            style: sub.copyWith(color: heading),
                          ),
                          onPressed: () => select(mode),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
              child: FutureBuilder<Pack>(
                future: status,
                builder: (_, snapshot) {
                  final data = snapshot.data;
                  final ready = data?['installed'] == true;
                  final active = ready && data?['enabled'] == true;
                  final label = care.mode == ScanMode.online
                      ? 'فقط عکس و هوش مصنوعی · جزئیات کمتر'
                      : active
                      ? 'اسکن عمیق تا پنج ناحیه · مدل‌ها آماده‌اند'
                      : ready
                      ? 'اسکن عمیق · برای روشن کردن مدل‌ها بزنید'
                      : snapshot.hasError
                      ? 'وضعیت مدل‌ها در دسترس نیست'
                      : data == null
                      ? 'اسکن عمیق تا پنج ناحیه'
                      : 'اسکن عمیق · نیاز به دانلود مدل‌ها';
                  return Text(
                    widget.message ?? label,
                    textAlign: TextAlign.center,
                    style: hint.copyWith(color: quiet),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
