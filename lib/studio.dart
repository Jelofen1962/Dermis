part of 'main.dart';

TextTheme studioText() {
  TextStyle at(double size, double weight) => TextStyle(
    fontFamily: 'SFArabic',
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
    fontFamily: 'SFArabic',
    scaffoldBackgroundColor: Colors.transparent,
    textTheme: studioText(),
    dividerColor: Colors.transparent,
    dividerTheme: const DividerThemeData(color: Colors.transparent),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      centerTitle: true,
      titleTextStyle: titleStyle,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Color(0xfff8f6fa),
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: const Color(0xfff8f6fa),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
    ),
    listTileTheme: ListTileThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: glass,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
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
          fontFamily: 'SFArabic',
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
      builders: {TargetPlatform.android: _BloomRoute()},
    ),
  );
}

class _BloomRoute extends PageTransitionsBuilder {
  const _BloomRoute();
  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final eased = animation.drive(CurveTween(curve: Curves.easeOutCubic));
    return FadeTransition(
      opacity: eased,
      child: SlideTransition(
        textDirection: Directionality.of(context),
        position: Tween(
          begin: const Offset(.12, 0),
          end: Offset.zero,
        ).animate(eased),
        child: child,
      ),
    );
  }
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
                offset: Offset(0, 9 * (1 - t)),
                child: c,
              ),
            );
          },
          child: child,
        );
}

class BloomSplash extends StatelessWidget {
  const BloomSplash({super.key});

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return SafeArea(
      child: LayoutBuilder(
        builder: (_, box) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(height: box.maxHeight * .10),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: reduce ? 1.0 : 0.0, end: 1),
                    duration: motion(context, 300),
                    curve: Curves.easeOutCubic,
                    builder: (_, t, child) => Transform.scale(
                      scale: .88 + .12 * t,
                      child: Opacity(opacity: t, child: child),
                    ),
                    child: Container(
                      width: 112,
                      height: 112,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.white, Color(0xffeee7f7)],
                        ),
                        boxShadow: lift,
                      ),
                      child: Image.asset(
                        'icon.png',
                        width: 90,
                        cacheWidth: 300,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Rise(
                    Text(
                      'درمیس',
                      style: TextStyle(
                        fontFamily: 'Sepahbod',
                        fontSize: 36,
                        height: 1.4,
                        color: ink,
                      ),
                    ),
                    delay: 65,
                  ),
                  const SizedBox(height: 8),
                  const Rise(
                    Text(
                      'هر روز، چند دقیقه برای خودتان',
                      textAlign: TextAlign.center,
                      style: hint,
                    ),
                    delay: 140,
                  ),
                  SizedBox(height: box.maxHeight * .22),
                  const Rise(
                    Column(
                      children: [
                        Text('با مهر، برای شما', style: hint),
                        SizedBox(height: 4),
                        Text(
                          '<JelofenTheDev./>',
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                            fontFamily: 'Roboto',
                            fontSize: 13,
                            color: ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    delay: 210,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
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
      await Future.wait([
        Care.shared.load(),
        AiPreferences.shared.restore(),
        Future<void>.delayed(
          WidgetsBinding
                  .instance
                  .platformDispatcher
                  .accessibilityFeatures
                  .disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 680),
        ),
      ]);
    } catch (_) {
      if (mounted) setState(() => phase = -2);
      return;
    }
    if (!mounted) return;
    setState(() => phase = Care.shared.name.isEmpty ? 0 : 3);
    if (phase != 0) return;
    await Future.delayed(const Duration(milliseconds: 1350));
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
      1 => SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Rise(Text('برای شما و پوستتان', style: titleStyle)),
                gap,
                for (final (i, e) in const [
                  (
                    CupertinoIcons.viewfinder,
                    'شناخت بهتر پوست',
                    'با یک عکس، رنگ و بافت پوستتان را از نزدیک ببینید.',
                  ),
                  (
                    CupertinoIcons.calendar,
                    'مراقبت گام‌به‌گام',
                    'برنامه‌ی صبح و شب خود را در تقویم دنبال کنید.',
                  ),
                  (
                    CupertinoIcons.lock,
                    'انتخاب با شماست',
                    'بررسی عکس روی گوشی شما انجام می‌شود. ارسال نتیجه فقط با اجازه‌ی شماست.',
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
      3 => const PhotoPage(loadLatest: true),
      _ => const BloomSplash(),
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
        child: KeyedSubtree(
          key: ValueKey(phase == -1 ? 0 : phase),
          child: page,
        ),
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
          const SnackBar(content: Text('انجام نشد. دوباره امتحان کنید.')),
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
                  'با نام شما، مسیر مراقبت را آغاز می‌کنیم.',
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
                  labelText: 'دوست دارید شما را چه صدا کنیم؟',
                ),
                onChanged: (v) => setState(() => name = v),
              ),
              const Text(
                'نام، عکس پروفایل و تاریخچه‌ی شما فقط روی این گوشی می‌مانند. هر زمان بخواهید می‌توانید آن‌ها را تغییر دهید یا حذف کنید.',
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
                child: Text(widget.first ? 'شروع مراقبت' : 'ذخیره'),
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
  final bool showReminders;
  final DateTime? today;
  const Routine({
    super.key,
    this.initial,
    this.showReminders = false,
    this.today,
  });
  @override
  State<Routine> createState() => _RoutineState();
}

class _RoutineState extends State<Routine> {
  final care = Care.shared;
  late DateTime day = DateUtils.dateOnly(
    widget.today ??
        (widget.initial == null ? care.resume.day : null) ??
        DateTime.now(),
  );
  late int period =
      widget.initial ??
      care.resume.period ??
      (DateTime.now().hour >= 17 ? 1 : 0);
  void selectDate(DateTime d, int p) {
    setState(() {
      day = d;
      period = p;
    });
    care.resume.day = d;
    care.resume.period = p;
    care.resume.checkpoint();
  }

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
            content: Text('یادآور تنظیم نشد. اجازه‌ی اعلان‌ها را بررسی کنید.'),
          ),
        );
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.showReminders)
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) openReminder();
      });
  }

  Future<void> openReminder() async {
    final alarm = care.reminders[period];
    final action = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                title: Text('یادآور هر ${times[period]}'),
                subtitle: Text(alarm < 0 ? 'خاموش' : clock(alarm)),
                value: alarm >= 0,
                onChanged: (v) => Navigator.pop(ctx, v),
              ),
              if (alarm >= 0)
                TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('تغییر ساعت'),
                ),
            ],
          ),
        ),
      ),
    );
    if (action != null && mounted) await reminder(action);
  }

  Future<void> pickDay() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: day,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (selected != null && mounted) selectDate(selected, period);
  }

  @override
  Widget build(BuildContext context) {
    final key = dayKey(day);
    final steps = care.onDay(key);
    final rows = steps.indexed.where((e) => e.$2.period == period).toList();
    final done = care.done[key] ?? <int>{};
    final start = DateTime(
      day.year,
      day.month,
      day.day - (day.weekday + 1) % 7,
    );
    final future = day.isAfter(DateTime.now());
    final tight = compact(context);
    final narrow = MediaQuery.sizeOf(context).width < 365;
    return ListView(
      padding: EdgeInsets.only(top: tight ? 14 : 26, bottom: 12),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Press(
                      label: 'انتخاب تاریخ',
                      onTap: pickDay,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(persianDate(day, year: true), style: small),
                          Text(
                            'تقویم مراقبت',
                            style: titleStyle.copyWith(
                              fontSize: narrow ? 19 : 21,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  roundAction(
                    'bell',
                    'یادآور ${times[period]}',
                    openReminder,
                    active: care.reminders[period] >= 0,
                  ),
                ],
              ),
              SizedBox(height: tight ? 8 : 22),
              Rise(
                Stage(
                  mini: true,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${persianDate(day)}، مجموع صبح و شب', style: small),
                      Text(
                        '${fa(done.length)} قدم از ${fa(steps.length)} قدم',
                        style: type(17, 740),
                      ),
                      const SizedBox(height: 12),
                      TweenAnimationBuilder<double>(
                        tween: Tween(
                          begin: 0,
                          end: steps.isEmpty ? 0 : done.length / steps.length,
                        ),
                        duration: motion(context, 260),
                        curve: Curves.easeOutCubic,
                        builder: (_, v, child) => LinearProgressIndicator(
                          value: v,
                          minHeight: 5,
                          borderRadius: BorderRadius.circular(8),
                          color: const Color(0xffa48ac4),
                          backgroundColor: const Color(0xffe8e4eb),
                        ),
                      ),
                    ],
                  ),
                ),
                delay: 40,
              ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: narrow ? 6 : 16,
            vertical: tight ? 8 : 16,
          ),
          child: Row(
            children: [
              for (int i = 0; i < 7; i++)
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final d = DateTime(
                        start.year,
                        start.month,
                        start.day + i,
                      );
                      final active = DateUtils.isSameDay(day, d);
                      return Press(
                        selected: active,
                        label: persianDate(d, weekday: true),
                        onTap: () => selectDate(d, period),
                        child: AnimatedContainer(
                          duration: motion(context, 220),
                          padding: EdgeInsets.symmetric(
                            vertical: tight ? 4 : 9,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(40),
                            color: active ? Colors.white : Colors.transparent,
                            boxShadow: active ? lift : null,
                          ),
                          child: Column(
                            children: [
                              Text(
                                'شیدسچپج'[i],
                                style: type(11, 550, active ? ink : quiet),
                              ),
                              Text(
                                fa(Jalali.fromDateTime(d).day),
                                style: type(16, 700),
                              ),
                              const SizedBox(height: 2),
                              Container(
                                width: 5,
                                height: 5,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color:
                                      care.done[dayKey(d)]?.isNotEmpty == true
                                      ? const Color(0xff89709f)
                                      : Colors.transparent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              SizedBox(height: tight ? 2 : 4),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0x70ddd3eb),
                  borderRadius: BorderRadius.circular(40),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: AnimatedAlign(
                        duration: motion(context, 220),
                        curve: Curves.easeOutCubic,
                        alignment: period == 0
                            ? AlignmentDirectional.centerStart
                            : AlignmentDirectional.centerEnd,
                        child: FractionallySizedBox(
                          widthFactor: .5,
                          child: Container(
                            decoration: surface(
                              color: const Color(0xccffffff),
                              radius: 40,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (int i = 0; i < 2; i++)
                          Expanded(
                            child: Press(
                              selected: period == i,
                              onTap: () => selectDate(day, i),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  glyph(i == 0 ? 'sun' : 'moon'),
                                  space6,
                                  Text(times[i], style: type(14)),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(height: tight ? 10 : 12),
              AnimatedSwitcher(
                duration: motion(context, 200),
                layoutBuilder: (current, old) => Stack(
                  alignment: Alignment.topCenter,
                  children: [
                    for (final item in old)
                      IgnorePointer(child: ExcludeSemantics(child: item)),
                    if (current != null) current,
                  ],
                ),
                child: Column(
                  key: ValueKey((key, period)),
                  children: [
                    if (rows.isEmpty)
                      const Text('برای این بخش هنوز مرحله‌ای ثبت نشده است.'),
                    for (final (n, (index, step)) in rows.indexed)
                      Padding(
                        padding: EdgeInsets.only(bottom: tight ? 6 : 10),
                        child: Press(
                          selected: done.contains(index),
                          onTap: future
                              ? null
                              : () => care.toggle(context, day, index),
                          child: Container(
                            decoration: surface(),
                            constraints: BoxConstraints(
                              minHeight: tight ? 74 : 94,
                            ),
                            padding: EdgeInsets.symmetric(
                              horizontal: narrow ? 9 : 16,
                              vertical: tight ? 3 : 10,
                            ),
                            child: Row(
                              children: [
                                AnimatedContainer(
                                  duration: motion(context, 180),
                                  width: 28,
                                  height: 28,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: done.contains(index)
                                        ? violet
                                        : const Color(0xffedeaf0),
                                  ),
                                  child: AnimatedSwitcher(
                                    duration: motion(context, 180),
                                    child: done.contains(index)
                                        ? glyph('check', size: 17)
                                        : null,
                                  ),
                                ),
                                narrow ? space6 : space10,
                                CircleAvatar(
                                  radius: 12,
                                  backgroundColor: lilac,
                                  child: Text(
                                    fa(n + 1),
                                    style: type(14, 500, quiet),
                                  ),
                                ),
                                narrow ? space6 : space10,
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        fa(step.product),
                                        style: type(narrow ? 13 : 15, 680),
                                      ),
                                      Text(fa(step.detail), style: small),
                                    ],
                                  ),
                                ),
                                space6,
                                Text(
                                  clock(stepMinute(steps, step)),
                                  style: small,
                                ),
                                Bottle(step.kind),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (future)
                const Text(
                  'در این روز می‌توانید قدم‌های انجام‌شده را علامت بزنید.',
                ),
            ],
          ),
        ),
      ],
    );
  }
}
