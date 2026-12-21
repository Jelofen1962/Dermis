part of 'main.dart';

TextTheme studioText() {
  TextStyle at(double size, double weight) => TextStyle(
    fontFamily: 'Vazirmatn',
    fontVariations: [ui.FontVariation('wght', weight)],
    letterSpacing: 0,
    fontSize: size,
    height: size <= 16 ? 1.7 : 1.4,
    color: ink,
  );
  return TextTheme(
    displayLarge: at(38, 800),
    displayMedium: at(34, 800),
    displaySmall: at(30, 800),
    headlineLarge: at(27, 760),
    headlineMedium: at(24, 740),
    headlineSmall: at(22, 710),
    titleLarge: at(20, 720),
    titleMedium: at(16, 690),
    titleSmall: at(14, 650),
    bodyLarge: at(16, 450),
    bodyMedium: at(14, 440),
    bodySmall: at(12, 430),
    labelLarge: at(15, 650),
    labelMedium: at(13, 620),
    labelSmall: at(12, 560),
  );
}

ThemeData studioTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: violet).copyWith(
    primary: ink,
    onPrimary: Colors.white,
    primaryContainer: lilac,
    onPrimaryContainer: ink,
    secondaryContainer: lilac,
    onSecondaryContainer: ink,
    surface: Colors.white,
    onSurface: ink,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Vazirmatn',
    scaffoldBackgroundColor: Colors.transparent,
    textTheme: studioText(),
    dividerColor: Colors.transparent,
    dividerTheme: const DividerThemeData(color: Colors.transparent),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      centerTitle: true,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    chipTheme: const ChipThemeData(
      side: BorderSide.none,
      shape: StadiumBorder(),
      showCheckmark: false,
      backgroundColor: Colors.white,
      selectedColor: lilac,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(24),
        borderSide: BorderSide.none,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        textStyle: const TextStyle(
          fontFamily: 'Vazirmatn',
          fontVariations: [ui.FontVariation('wght', 700)],
          fontSize: 16,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: lilac,
        side: BorderSide.none,
        minimumSize: const Size(64, 50),
      ),
    ),
    segmentedButtonTheme: const SegmentedButtonThemeData(
      style: ButtonStyle(side: WidgetStatePropertyAll(BorderSide.none)),
    ),
    checkboxTheme: CheckboxThemeData(
      side: BorderSide.none,
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? ink : lilac,
      ),
      shape: const CircleBorder(),
    ),
    switchTheme: const SwitchThemeData(
      trackOutlineColor: WidgetStatePropertyAll(Colors.transparent),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: CupertinoPageTransitionsBuilder()},
    ),
  );
}

class Rise extends StatelessWidget {
  final Widget child;
  final int delay;
  const Rise(this.child, {this.delay = 0, super.key});
  @override
  Widget build(BuildContext context) => MediaQuery.disableAnimationsOf(context)
      ? child
      : TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: Duration(milliseconds: delay + 260),
          builder: (_, v, c) {
            final t = Curves.easeOut.transform(
              ((v * (delay + 260) - delay) / 260).clamp(0.0, 1.0),
            );
            return Opacity(
              opacity: t,
              child: Transform.translate(
                offset: Offset(0, 24 * (1 - t)),
                child: c,
              ),
            );
          },
          child: child,
        );
}

class Welcome extends StatefulWidget {
  const Welcome({super.key});
  @override
  State<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<Welcome> {
  int phase = -1;
  @override
  void initState() {
    super.initState();
    start();
  }

  Future<void> start() async {
    try {
      await Future.wait([Care.shared.load(), AiPreferences.shared.restore()]);
    } catch (_) {
      if (mounted) setState(() => phase = -2);
      return;
    }
    if (!mounted) return;
    setState(() => phase = Care.shared.name.isEmpty ? 0 : 3);
    if (phase != 0) return;
    await Future.delayed(const Duration(milliseconds: 2600));
    if (mounted) setState(() => phase = 1);
    await Future.delayed(const Duration(milliseconds: 6500));
    if (mounted && phase == 1) setState(() => phase = 2);
  }

  @override
  Widget build(BuildContext context) {
    final page = switch (phase) {
      -2 => Center(
        child: TextButton(
          onPressed: start,
          child: const Text('باز کردن پروفایل ممکن نشد؛ تلاش دوباره'),
        ),
      ),
      0 => Center(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 12, end: 0),
          duration: motion(context, 300),
          curve: Curves.easeOutCubic,
          builder: (_, blur, c) => ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
            child: c,
          ),
          child: const Padding(
            padding: EdgeInsets.all(25),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: 'به درمیس خوش اومدی '),
                  TextSpan(
                    text: '🙌',
                    style: TextStyle(fontFamily: 'WelcomeEmoji'),
                  ),
                ],
              ),
              textAlign: TextAlign.center,
              style: titleStyle,
            ),
          ),
        ),
      ),
      1 => SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Rise(Text('برای تو و پوستت', style: titleStyle)),
                gap,
                for (final (i, e) in const [
                  (
                    CupertinoIcons.viewfinder,
                    'پوستت رو بهتر بشناس',
                    'با یک عکس، از نزدیک به بافت و رنگ پوستت نگاه کن.',
                  ),
                  (
                    CupertinoIcons.calendar,
                    'قدم به قدم پیش برو',
                    'مراقبت صبح و شبت رو توی تقویم دنبال کن.',
                  ),
                  (
                    CupertinoIcons.lock,
                    'انتخاب با خودته',
                    'بررسی عکس روی گوشیته. فقط با اجازه‌ی تو چیزی فرستاده می‌شه.',
                  ),
                ].indexed)
                  Rise(
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: panel([
                        Icon(e.$1, size: 31),
                        gap,
                        Text(e.$2, style: sub),
                        Text(e.$3, style: hint),
                      ], color: i == 1 ? lilac : Colors.white),
                    ),
                    delay: 300 + i * 900,
                  ),
              ],
            ),
          ),
        ),
      ),
      2 => ProfileEditor(first: true, finish: () => setState(() => phase = 3)),
      3 => const PhotoPage(),
      _ => const SizedBox.shrink(),
    };
    return Scaffold(
      body: AnimatedSwitcher(
        duration: motion(context, 290),
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0, .17),
              end: Offset.zero,
            ).animate(CurvedAnimation(parent: a, curve: Curves.easeOut)),
            child: child,
          ),
        ),
        child: KeyedSubtree(key: ValueKey(phase), child: page),
      ),
    );
  }
}

class ProfileEditor extends StatefulWidget {
  final bool first;
  final VoidCallback finish;
  const ProfileEditor({super.key, required this.finish, this.first = false});
  @override
  State<ProfileEditor> createState() => _ProfileEditorState();
}

class _ProfileEditorState extends State<ProfileEditor> {
  final care = Care.shared;
  late String name = care.name;
  late Uint8List? avatar = care.avatar;
  bool waiting = false;
  Future<void> act(bool pick) async {
    setState(() => waiting = true);
    try {
      if (pick) {
        avatar = await bridge.invokeMethod<Uint8List>('avatar') ?? avatar;
      } else {
        care.name = name.trim();
        care.avatar = avatar;
        await care.persist();
        if (mounted) widget.finish();
      }
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('انجام نشد. دوباره امتحان کن.')),
        );
    } finally {
      if (mounted) setState(() => waiting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: widget.first ? null : AppBar(title: const Text('ویرایش پروفایل')),
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.first) ...[
                const Text(
                  'اسمت رو بنویس تا مسیر مراقبت و بهبود رو شروع کنیم ;)',
                  style: titleStyle,
                ),
                gap,
              ],
              Center(
                child: IconButton(
                  onPressed: waiting ? null : () => act(true),
                  tooltip: 'انتخاب عکس پروفایل',
                  icon: CircleAvatar(
                    radius: 55,
                    backgroundColor: lilac,
                    backgroundImage: avatar == null
                        ? null
                        : MemoryImage(avatar!),
                    child: avatar == null
                        ? const Icon(CupertinoIcons.camera, size: 36)
                        : null,
                  ),
                ),
              ),
              TextButton(
                onPressed: waiting
                    ? null
                    : () => avatar == null
                          ? act(true)
                          : setState(() => avatar = null),
                child: Text(
                  avatar == null ? 'عکس پروفایل (اختیاری)' : 'حذف عکس',
                ),
              ),
              gap,
              TextFormField(
                initialValue: name,
                maxLength: 32,
                decoration: const InputDecoration(
                  labelText: 'دوست داری چی صدات کنیم؟',
                ),
                onChanged: (v) => setState(() => name = v),
              ),
              const Text(
                'اسم، عکس پروفایل و تاریخچه‌ات فقط روی همین گوشی می‌مونن. هر وقت بخوای می‌تونی پاکشون کنی.',
                style: hint,
              ),
              gap,
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('ذخیره‌ی خودکار عکس و نتیجه در تاریخچه'),
                value: care.autoSave,
                onChanged: (v) => setState(() => care.autoSave = v),
              ),
              gap,
              FilledButton(
                onPressed: waiting || name.trim().isEmpty
                    ? null
                    : () => act(false),
                child: Text(widget.first ? 'بریم شروع کنیم' : 'ذخیره'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class Routine extends StatefulWidget {
  final int? initial;
  const Routine({super.key, this.initial});
  @override
  State<Routine> createState() => _RoutineState();
}

class _RoutineState extends State<Routine> {
  final care = Care.shared;
  DateTime day = DateUtils.dateOnly(DateTime.now());
  late int period = widget.initial ?? (DateTime.now().hour >= 17 ? 1 : 0);
  Future<void> reminder(bool on) async {
    final p = period;
    final value = List.of(care.reminders);
    if (on) {
      final t = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(hour: p == 0 ? 8 : 21, minute: 0),
      );
      if (t == null) return;
      value[p] = t.hour * 60 + t.minute;
    } else {
      value[p] = -1;
    }
    try {
      if (await bridge.invokeMethod<bool>('reminders', value) != true)
        throw StateError('permission');
      care.reminders = value;
      await care.persist();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('یادآور تنظیم نشد. اجازه‌ی اعلان‌ها رو بررسی کن.'),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = care
        .onDay(dayKey(day))
        .indexed
        .where((e) => e.$2.period == period)
        .toList();
    final key = dayKey(day);
    final done = care.done[key] ?? <int>{};
    final count = rows.where((e) => done.contains(e.$1)).length;
    final alarm = care.reminders[period];
    final start = day.subtract(Duration(days: (day.weekday + 1) % 7));
    final future = day.isAfter(DateTime.now());
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 130),
      children: [
        Row(
          children: [
            const Expanded(child: Text('تقویم مراقبت', style: titleStyle)),
            IconButton.filledTonal(
              icon: const Icon(CupertinoIcons.calendar),
              onPressed: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: day,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                );
                if (d != null && mounted) setState(() => day = d);
              },
            ),
          ],
        ),
        Text(fa(key), style: hint),
        gap,
        Row(
          children: [
            for (int i = 0; i < 7; i++)
              Expanded(
                child: Builder(
                  builder: (_) {
                    final d = DateTime(start.year, start.month, start.day + i);
                    final active = DateUtils.isSameDay(day, d);
                    return GestureDetector(
                      onTap: () => setState(() => day = d),
                      child: AnimatedContainer(
                        duration: motion(context),
                        margin: const EdgeInsets.all(2),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: active ? ink : Colors.white,
                          borderRadius: BorderRadius.circular(26),
                        ),
                        child: Text(
                          '${'شیدسچپج'[i]}\n${fa(d.day)}',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            height: 1.8,
                            color: active ? Colors.white : ink,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
        gap,
        panel([
          Row(
            children: [
              for (int i = 0; i < 2; i++)
                Expanded(
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      backgroundColor: period == i
                          ? (i == 0 ? sand : lilac)
                          : Colors.white,
                    ),
                    onPressed: () => setState(() => period = i),
                    icon: Icon(
                      i == 0 ? CupertinoIcons.sun_max : CupertinoIcons.moon,
                    ),
                    label: Text(times[i]),
                  ),
                ),
            ],
          ),
        ], pad: 4),
        gap,
        Text('${fa(count)} از ${fa(rows.length)} قدم', style: sub),
        gap,
        LinearProgressIndicator(
          value: rows.isEmpty ? 0 : count / rows.length,
          color: violet,
          backgroundColor: Colors.white,
          borderRadius: BorderRadius.circular(20),
          minHeight: 8,
        ),
        gap,
        if (rows.isEmpty)
          const Text(
            'برای این بخش هنوز مرحله‌ای نداری. از بخش هوش مصنوعی برنامه‌ات رو اضافه کن.',
          ),
        for (final (index, s) in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: panel([
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: done.contains(index) ? ink : lilac,
                  child: done.contains(index)
                      ? const Icon(
                          CupertinoIcons.check_mark,
                          color: Colors.white,
                        )
                      : Text(fa(rows.indexWhere((e) => e.$1 == index) + 1)),
                ),
                onTap: future
                    ? null
                    : () {
                        if (!done.remove(index)) done.add(index);
                        care.done[key] = done;
                        HapticFeedback.selectionClick();
                        care.save(context);
                      },
                title: Text(fa(s.product), style: sub),
                trailing: Bottle(s.kind),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      clock(
                        s.minute >= 0
                            ? s.minute
                            : (period == 0 ? 480 : 1260) +
                                  rows.indexWhere((r) => r.$1 == index) * 2,
                      ),
                    ),
                    Text(fa(s.detail), style: hint),
                  ],
                ),
              ),
            ], pad: 13),
          ),
        if (future) const Text('وقتی این روز رسید، قدم‌هات رو تیک بزن.'),
        gap,
        panel([
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('یادآور هر ${times[period]}'),
            subtitle: Text(alarm < 0 ? 'خاموش' : clock(alarm)),
            value: alarm >= 0,
            onChanged: reminder,
          ),
          if (alarm >= 0)
            TextButton(
              onPressed: () => reminder(true),
              child: const Text('تغییر ساعت'),
            ),
        ], color: card),
      ],
    );
  }
}
