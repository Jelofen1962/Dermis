import 'dart:async';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'advice.dart';
import 'gap_api.dart';

class GapPage extends StatefulWidget {
  const GapPage(this.input, {super.key});

  final AdviceInput input;

  @override
  State<GapPage> createState() => _GapPageState();
}

class _GapPageState extends State<GapPage> {
  final token = TextEditingController();
  final model = TextEditingController();
  List<String> models = [];
  http.Client? client;
  String? error;
  bool busy = false;
  bool lookup = false;

  @override
  void dispose() {
    client?.close();
    token.clear();
    token.dispose();
    model.dispose();
    super.dispose();
  }

  Future<void> run(bool send) async {
    if (busy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    lookup = !send;
    final key = token.text.trim();
    final id = model.text.trim();
    if (key.isEmpty || (send && (!validModel(id) || id.contains(key)))) {
      setState(() => error = 'کلید و نام مدل رو بررسی کن.');
      return;
    }
    setState(() {
      busy = !send;
      error = null;
    });
    try {
      if (send) {
        final approved = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            scrollable: true,
            title: const Text('برای GapGPT بفرستم؟'),
            content: Text(
              'متن و نتیجه برای $id از طریق api.gapgpt.ir فرستاده می‌شه. '
              'شامل ${widget.input.history.length} بررسی قبلی، '
              '${widget.input.profile.length} مورد از پروفایل و '
              '${widget.input.images.length} عکس. '
              'سرویس و ارائه‌دهنده‌ی مدل ممکنه اطلاعات رو نگه دارن. '
              'ممکنه از اعتبار حسابت کم بشه.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('برگشت'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('تأیید و ارسال'),
              ),
            ],
          ),
        );
        if (!mounted || approved != true) return;
        setState(() => busy = true);
      }
      final connection = http.Client();
      client = connection;
      final api = GapApi(connection);
      if (send) {
        final text = await api.recommend(key, id, widget.input);
        if (!mounted) return;
        final result = Advice(
          DateTime.now(),
          widget.input.analysis.time,
          'GapGPT · $id',
          text,
        );
        Navigator.pop(context, result);
      } else {
        models = await api.models(key);
      }
    } on GapError catch (e) {
      error = e.message;
    } on TimeoutException {
      error = 'زمان تمام شد. قبل از تلاش دوباره هزینه رو بررسی کن.';
    } catch (_) {
      error = send
          ? 'پاسخ دریافت نشد. قبل از تلاش دوباره هزینه رو بررسی کن.'
          : 'مدل‌ها پیدا نشدن. نام دقیق مدل رو وارد کن.';
    } finally {
      client?.close();
      client = null;
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('ارسال با GapGPT')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'کلید فقط در همین صفحه استفاده می‌شه. برای دیدن مدل‌ها فقط کلید به api.gapgpt.ir می‌ره.',
          ),
          TextField(
            controller: token,
            enabled: !busy,
            obscureText: true,
            enableSuggestions: false,
            autocorrect: false,
            keyboardType: TextInputType.visiblePassword,
            decoration: const InputDecoration(labelText: 'کلید GapGPT'),
            onChanged: (_) {
              if (models.isNotEmpty) setState(() => models = []);
            },
          ),
          OutlinedButton(
            onPressed: busy ? null : () => run(false),
            child: const Text('دیدن مدل‌ها'),
          ),
          if (lookup && error != null)
            Semantics(liveRegion: true, child: Text(error!)),
          if (busy && lookup) const LinearProgressIndicator(),
          if (models.isNotEmpty)
            DropdownButton<String>(
              isExpanded: true,
              hint: Text('انتخاب از ${models.length} مدل'),
              items: [
                for (final id in models)
                  DropdownMenuItem(value: id, child: Text(id)),
              ],
              onChanged: busy ? null : (id) => model.text = id!,
            ),
          TextField(
            enabled: !busy,
            controller: model,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(labelText: 'نام دقیق مدل'),
          ),
          const SizedBox(height: 12),
          const Text(
            'برای عکس‌ها مدلی انتخاب کن که تصویر رو بخونه. دسترسی به جست‌وجو به مدل بستگی داره. منابع رو بررسی کن.',
          ),
          const Divider(height: 32),
          Text(
            'پیش‌نمایش درخواست',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          SelectableText(widget.input.prompt),
          ExpansionTile(
            title: const Text('بررسی داده‌های ارسالی'),
            children: [
              for (final value in widget.input.documents.values)
                SelectableText(value),
            ],
          ),
          for (final e in widget.input.images.entries) ...[
            Text(e.key),
            Image.memory(e.value, height: 200),
          ],
          if (!lookup && error != null)
            Semantics(liveRegion: true, child: Text(error!)),
          if (busy && !lookup) const LinearProgressIndicator(),
          FilledButton(
            onPressed: busy ? null : () => run(true),
            child: const Text('بررسی هزینه و تأیید'),
          ),
        ],
      ),
    ),
  );
}
