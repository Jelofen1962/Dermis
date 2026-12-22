import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'care.dart';

// This record is separate from history, exported reports and provider credentials.
class SkinProfile {
  static const vault = FlutterSecureStorage();
  static const slot = 'dermis.skin.v1';
  static const age = 'سن',
      gender = 'جنسیت',
      tone = 'رنگ طبیعی پوست',
      blood = 'گروه خون',
      conditions = 'شرایط پزشکی مرتبط و داروها',
      allergies = 'حساسیت‌ها و ترکیبات نامناسب',
      concerns = 'ویژگی‌های پوست',
      pregnancy = 'بارداری یا شیردهی';
  static const choices = {
    gender: ['زن', 'مرد', 'سایر'],
    tone: ['بسیار روشن', 'روشن', 'میانه', 'گندمی', 'تیره', 'بسیار تیره'],
    blood: ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'],
    pregnancy: ['بله', 'خیر'],
    concerns: [
      'اگزما (تشخیص پزشک)',
      'روزاسه (تشخیص پزشک)',
      'خشکی',
      'چربی',
      'قرمزی',
      'واکنش به عطر',
      'سوزش',
      'لک',
      'جوش',
      'پوسته‌ریزی',
      'حساسیت به آفتاب',
    ],
  };
  static Future<Map<String, String>> read() async {
    final raw = await vault.read(key: slot);
    return raw == null ? {} : Map<String, String>.from(jsonDecode(raw));
  }

  static Map<String, String> forGuide(Map<String, String> data) => {
        for (final key in [
      age,
      gender,
      tone,
      concerns,
      conditions,
      allergies,
      pregnancy,
    ])
      if (data[key]?.isNotEmpty == true) key: data[key]!,
  };
}

class SkinProfilePage extends StatefulWidget {
  const SkinProfilePage({super.key});
  @override
  State<SkinProfilePage> createState() => _SkinProfilePageState();
}

class _SkinProfilePageState extends State<SkinProfilePage> {
  final values = <String, String>{};
  bool loading = true, saving = false;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final stored = await SkinProfile.read();
      if (mounted)
        setState(() {
          values.addAll(stored);
          loading = false;
        });
    } catch (_) {
      if (mounted)
        setState(
          () => error =
              'خواندن اطلاعات ممکن نشد. می‌توانید بدون این بخش ادامه دهید.',
        );
    }
  }

  Future<void> save() async {
    if (saving) return;
    final age = values[SkinProfile.age] ?? '';
    if (age.isNotEmpty &&
        ((int.tryParse(age) ?? 0) < 1 || int.parse(age) > 120)) {
      setState(() => error = 'سن را به سال وارد کنید.');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      values.removeWhere((k, v) => v.isEmpty);
      if (values.isEmpty) {
        await SkinProfile.vault.delete(key: SkinProfile.slot);
      } else {
        await SkinProfile.vault.write(
          key: SkinProfile.slot,
          value: jsonEncode(values),
        );
      }
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted)
        setState(() {
          saving = false;
          error = 'ذخیره نشد. لطفاً دوباره تلاش کنید.';
        });
    }
  }

  Widget field(String key) {
    final age = key == SkinProfile.age;
    return TextFormField(
      initialValue: age ? fa(values[key] ?? '') : values[key],
      decoration: InputDecoration(labelText: key),
      enabled: !saving,
      maxLength: age ? 3 : 240,
      maxLines: age ? 1 : 3,
      minLines: 1,
      keyboardType: age ? TextInputType.number : TextInputType.multiline,
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      onChanged: (v) => values[key] = age
          ? v.trim().replaceAllMapped(
              RegExp('[۰-۹٠-٩]'),
              (m) => (m[0]!.codeUnitAt(0) & 15).toString(),
            )
          : v.trim(),
    );
  }

  Widget options(String key) {
    final selected = (values[key] ?? '')
        .split('، ')
        .where((s) => s.isNotEmpty)
        .toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(key, style: sub),
        if (key == SkinProfile.blood)
          const Text(
            'فقط برای یادداشت شخصی است و به هوش مصنوعی ارسال نمی‌شود.',
            style: hint,
          ),
        Wrap(
          spacing: 6,
          children: [
            for (final value in SkinProfile.choices[key]!)
              ChoiceChip(
                label: Text(
                  value,
                  textDirection: key == SkinProfile.blood
                      ? TextDirection.ltr
                      : null,
                ),
                selected: selected.contains(value),
                onSelected: saving
                    ? null
                    : (on) => setState(() {
                        if (key != SkinProfile.concerns) selected.clear();
                        if (on) {
                          selected.add(value);
                        } else {
                          selected.remove(value);
                        }
                        values[key] = selected.join('، ');
                      }),
              ),
          ],
        ),
        gap,
      ],
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: Scaffold(
      appBar: AppBar(title: const Text('درباره‌ی پوست شما')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'همه‌ی پرسش‌ها اختیاری‌اند. اطلاعات شما به‌صورت رمزگذاری‌شده روی همین گوشی می‌ماند. برای ارسال به راهنمای آنلاین هر بار اجازه می‌گیریم.',
              style: hint,
            ),
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(context),
              child: const Text('ادامه بدون تغییر'),
            ),
            if (loading && error == null) const LinearProgressIndicator(),
            if (!loading) ...[
              panel([
                field(SkinProfile.age),
                options(SkinProfile.gender),
                options(SkinProfile.tone),
              ]),
              gap,
              panel([
                options(SkinProfile.concerns),
                field(SkinProfile.allergies),
                field(SkinProfile.conditions),
                options(SkinProfile.pregnancy),
                options(SkinProfile.blood),
              ]),
              gap,
            ],
            if (error != null) Text(error!, style: hint),
            if (!loading)
              FilledButton(
                onPressed: saving ? null : save,
                child: const Text('ذخیره و ادامه'),
              ),
          ],
        ),
      ),
    ),
  );
}
