import 'dart:async';
import 'package:flutter/material.dart';
import 'care.dart';

typedef Pack = Map<String, dynamic>;

Future<Pack> modelStatus() async =>
    (await bridge.invokeMapMethod<String, dynamic>('modelStatus'))!;

Future<bool> prepareScan(BuildContext context) async {
  final pack = await modelStatus();
  if (pack['installed'] && pack['enabled']) return true;
  if (!context.mounted) return false;
  return await showModalBottomSheet<bool>(
        context: context,
        isDismissible: false,
        enableDrag: false,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ModelControl(initial: pack),
          ),
        ),
      ) ??
      false;
}

class ModelControl extends StatefulWidget {
  const ModelControl({this.initial, this.guide = false, super.key});
  final Pack? initial;
  final bool guide;

  @override
  State<ModelControl> createState() => _ModelControlState();
}

class _ModelControlState extends State<ModelControl> {
  Pack? pack;
  Timer? timer;
  bool busy = false;
  String? error;
  bool get sheet => widget.initial != null;

  @override
  void initState() {
    super.initState();
    pack = widget.initial;
    if (pack == null) refresh();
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
      if (mounted && sheet && pack!['installed'] && pack!['enabled']) {
        Navigator.pop(context, true);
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
    if (widget.guide && enabled) {
      return const Text(
        'برای بررسی دقیق‌تر، از صفحه‌ی عکس شروع کنید.',
        style: hint,
      );
    }
    return PopScope(
      canPop: !busy,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (installed && !sheet && !widget.guide)
            SwitchListTile.adaptive(
              title: const Text('مدل‌های بررسی عکس'),
              subtitle: Text(
                enabled ? 'فعال روی گوشی' : 'خاموش · فایل‌ها حفظ شده‌اند',
              ),
              value: enabled,
              onChanged: busy ? null : change,
            )
          else ...[
            const Text('بررسی دقیق‌تر عکس', style: sub),
            const SizedBox(height: 6),
            Text(
              installed
                  ? 'مدل‌ها خاموش‌اند. برای بررسی این عکس آن‌ها را روشن کنید.'
                  : 'با این مدل‌ها، درمیس رنگ و بافت پوست را در بخش‌های مختلف صورت روی گوشی بررسی می‌کند. برای برنامه‌ی پایه نیازی به دانلود نیست.',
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
                child: Text(installed ? 'روشن کردن مدل‌ها' : 'دانلود مدل‌ها'),
              ),
              if (sheet)
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('فعلاً نه'),
                ),
            ],
          ],
          if (error != null) Text(error!, style: hint),
        ],
      ),
    );
  }
}
