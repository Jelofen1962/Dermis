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
  final scheme =
      ColorScheme.fromSeed(
        seedColor: violet,
        brightness: night ? Brightness.dark : Brightness.light,
      ).copyWith(
        primary: ink,
        onPrimary: inverseInk,
        primaryContainer: lilac,
        onPrimaryContainer: ink,
        secondaryContainer: lilac,
        onSecondaryContainer: ink,
        surface: card,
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
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      centerTitle: true,
      foregroundColor: heading,
      titleTextStyle: titleStyle.copyWith(color: heading),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: card,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: card,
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
    chipTheme: ChipThemeData(
      side: BorderSide.none,
      shape: StadiumBorder(),
      showCheckmark: false,
      backgroundColor: card,
      selectedColor: lilac,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: glass,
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
    // The outgoing page fades before the incoming text becomes visible.
    return FadeTransition(
      opacity: animation.drive(CurveTween(curve: const Interval(.28, 1))),
      child: SlideTransition(
        position: animation
            .drive(CurveTween(curve: Curves.easeOutCubic))
            .drive(Tween(begin: const Offset(0, .035), end: Offset.zero)),
        child: FadeTransition(
          opacity: secondaryAnimation
              .drive(CurveTween(curve: const Interval(0, .28)))
              .drive(Tween(begin: 1.0, end: 0.0)),
          child: child,
        ),
      ),
    );
  }
}

// Keep the incoming page full-size during startup and section changes.
Widget pageReveal(BuildContext context, Widget child, Object page) {
  return AnimatedSwitcher(
    duration: motion(context, 300),
    layoutBuilder: (current, previous) => SizedBox.expand(child: current),
    transitionBuilder: (child, animation) => FadeTransition(
      opacity: animation.drive(CurveTween(curve: Curves.easeOutCubic)),
      child: child,
    ),
    child: KeyedSubtree(key: ValueKey(page), child: child),
  );
}

class Rise extends StatelessWidget {
  final Widget child;
  final int delay;
  const Rise(this.child, {this.delay = 0, super.key});
  @override
  Widget build(BuildContext context) => child;
}

class BloomSplash extends StatelessWidget {
  const BloomSplash({super.key});

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final background = Theme.of(context).brightness == Brightness.dark
        ? paper
        : const Color(0xffeee8f3);
    return SizedBox.expand(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: reduce ? 1 : 0, end: 1),
        duration: reduce ? Duration.zero : const Duration(milliseconds: 940),
        builder: (context, t, child) {
          final rise = Curves.easeOutCubic.transform(t);
          final reveal = const Interval(
            .32,
            .92,
            curve: Curves.easeOut,
          ).transform(t);
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                radius: .16 + .64 * rise,
                colors: [
                  Color.lerp(
                    background,
                    night ? lilac : Colors.white,
                    .78 * rise,
                  )!,
                  background,
                ],
              ),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Opacity(
                    opacity: rise,
                    child: Transform.scale(
                      scale: .86 + .14 * rise,
                      child: child,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Opacity(
                    opacity: reveal,
                    child: Transform.translate(
                      offset: Offset(0, 10 * (1 - reveal)),
                      child: Text('درمیس', style: type(24, 800)),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
        child: Image.asset(
          'icon.png',
          width: 86,
          height: 86,
          cacheWidth: 258,
          excludeFromSemantics: true,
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
  int phase = 0;
  @override
  void initState() {
    super.initState();
    start();
  }

  Future<void> start() async {
    try {
      final reduce = WidgetsBinding
          .instance
          .platformDispatcher
          .accessibilityFeatures
          .disableAnimations;
      await Future.wait([
        Care.shared.load(),
        if (!reduce) Future<void>.delayed(const Duration(milliseconds: 1000)),
      ]);
    } catch (_) {
      if (mounted) setState(() => phase = -1);
      return;
    }
    if (mounted) setState(() => phase = Care.shared.name.isEmpty ? 1 : 3);
  }

  @override
  Widget build(BuildContext context) {
    final page = switch (phase) {
      -1 => Center(
        child: TextButton(
          onPressed: start,
          child: const Text('باز کردن پروفایل · تلاش دوباره'),
        ),
      ),
      1 => _IntroPreview(onDone: () => setState(() => phase = 2)),
      2 => ProfileEditor(first: true, finish: () => setState(() => phase = 3)),
      3 => const PhotoPage(loadLatest: true),
      _ => const BloomSplash(),
    };
    return Scaffold(body: pageReveal(context, page, phase));
  }
}

class _IntroPreview extends StatefulWidget {
  const _IntroPreview({required this.onDone});
  final VoidCallback onDone;

  @override
  State<_IntroPreview> createState() => _IntroPreviewState();
}

class _IntroPreviewState extends State<_IntroPreview> {
  final controller = PageController();
  int page = 0;
  static const slides = [
    (
      CupertinoIcons.viewfinder,
      'یک عکس، یک شروع',
      'ظاهر پوستتان را در نور ملایم بررسی کنید.',
    ),
    (
      CupertinoIcons.calendar,
      'مراقبت در چند قدم',
      'برنامه‌ی صبح و شب را در تقویم دنبال کنید.',
    ),
    (
      CupertinoIcons.slider_horizontal_3,
      'انتخاب روش بررسی',
      'بررسی آنلاین یا اسکن عمیق هوشمند را انتخاب کنید.',
    ),
  ];

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(22, 12, 22, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('درمیس', style: type(21, 800)),
          Expanded(
            child: PageView.builder(
              controller: controller,
              onPageChanged: (index) => setState(() => page = index),
              itemCount: slides.length,
              itemBuilder: (context, index) {
                final (icon, title, description) = slides[index];
                return Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: panel(
                      [
                        if (index == 0)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(22),
                            child: Image.asset(
                              'art/portrait.png',
                              height: 160,
                              fit: BoxFit.cover,
                              alignment: const Alignment(0, -.3),
                              cacheWidth: 700,
                            ),
                          )
                        else
                          Icon(icon, size: 54, color: ink),
                        gap,
                        Text(title, style: type(23, 780)),
                        const SizedBox(height: 6),
                        Text(description, style: hint),
                      ],
                      color: glass,
                      pad: 18,
                    ),
                  ),
                );
              },
            ),
          ),
          Center(
            child: Text(
              '${fa(page + 1)} از ${fa(slides.length)}',
              style: small,
            ),
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: () {
              if (page == slides.length - 1) {
                widget.onDone();
              } else if (MediaQuery.disableAnimationsOf(context)) {
                controller.jumpToPage(page + 1);
              } else {
                controller.nextPage(
                  duration: motion(context, 320),
                  curve: Curves.easeOutCubic,
                );
              }
            },
            child: Text(page == slides.length - 1 ? 'ساخت پروفایل' : 'ادامه'),
          ),
        ],
      ),
    ),
  );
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
        if (mounted && widget.first) {
          await Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => const SkinProfilePage()),
          );
        }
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
                child: Text(widget.first ? 'ادامه' : 'ذخیره'),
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
        initialTime: value[p] < 0
            ? TimeOfDay(hour: p == 0 ? 8 : 21, minute: 0)
            : TimeOfDay(hour: value[p] ~/ 60, minute: value[p] % 60),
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
    final selected = await showModalBottomSheet<DateTime>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (_) => PersianMonth(day),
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
                            color: active ? glass : Colors.transparent,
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
                  color: lilac,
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
                            decoration: surface(color: glass, radius: 40),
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
              AnimatedSize(
                duration: motion(context, 230),
                alignment: Alignment.topCenter,
                child: Column(
                  children: [
                    if (rows.isEmpty)
                      const Text('برنامه‌ای برای این نوبت نیست.', style: hint),
                    for (final (index, step) in rows)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Container(
                          decoration: surface(radius: 24),
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            8,
                            6,
                            8,
                            6,
                          ),
                          child: Row(
                            children: [
                              Column(
                                children: [
                                  IconButton(
                                    tooltip: done.contains(index)
                                        ? 'برداشتن علامت'
                                        : 'انجام شد',
                                    isSelected: done.contains(index),
                                    onPressed: future
                                        ? null
                                        : () =>
                                              care.toggle(context, day, index),
                                    icon: const Icon(CupertinoIcons.circle),
                                    selectedIcon: const Icon(
                                      CupertinoIcons.check_mark_circled_solid,
                                    ),
                                  ),
                                  Text(
                                    clock(stepMinute(steps, step)),
                                    style: small,
                                  ),
                                ],
                              ),
                              space6,
                              Expanded(
                                child: ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(
                                    fa(step.product),
                                    style: sub,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: const Text(
                                    'روش استفاده',
                                    style: hint,
                                  ),
                                  trailing: const Icon(
                                    CupertinoIcons.chevron_left,
                                    size: 15,
                                  ),
                                  onTap: () => showStepDetails(context, step),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

Future<void> showStepDetails(BuildContext context, StepItem step) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(fa(step.product), style: titleStyle),
              const SizedBox(height: 8),
              Text(fa(step.detail), style: hint),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('بستن'),
              ),
            ],
          ),
        ),
      ),
    );

class PersianMonth extends StatefulWidget {
  const PersianMonth(this.day, {super.key});
  final DateTime day;
  @override
  State<PersianMonth> createState() => _PersianMonthState();
}

class _PersianMonthState extends State<PersianMonth> {
  late final selected = Jalali.fromDateTime(widget.day);
  late Jalali month = Jalali(selected.year, selected.month);
  void shift(int n) {
    final m = month.year * 12 + month.month - 1 + n;
    if (m < 1398 * 12 + 9 || m > 1479 * 12 + 9) return;
    setState(() => month = Jalali(m ~/ 12, m % 12 + 1));
  }

  @override
  Widget build(BuildContext context) {
    final offset = (month.toDateTime().weekday + 1) % 7;
    final today = DateTime.now();
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'ماه قبل',
                  onPressed: () => shift(-1),
                  icon: const Icon(CupertinoIcons.chevron_right),
                ),
                Expanded(
                  child: TextButton(
                    onPressed: () async {
                      final scroll = ScrollController(
                        initialScrollOffset: math.max(
                          0.0,
                          (month.year - 1400) * 52.0,
                        ),
                      );
                      final year = await showModalBottomSheet<int>(
                        context: context,
                        builder: (ctx) => SafeArea(
                          child: ListView.builder(
                            itemCount: 82,
                            controller: scroll,
                            itemExtent: 52,
                            itemBuilder: (_, i) => TextButton(
                              onPressed: () => Navigator.pop(ctx, 1398 + i),
                              child: Text(fa(1398 + i)),
                            ),
                          ),
                        ),
                      );
                      scroll.dispose();
                      if (mounted && year != null) {
                        final target = (year * 12 + month.month - 1)
                            .clamp(1398 * 12 + 9, 1479 * 12 + 9)
                            .toInt();
                        shift(target - (month.year * 12 + month.month - 1));
                      }
                    },
                    child: Text(
                      '${month.formatter.mN} ${fa(month.year)}',
                      style: sub.copyWith(color: heading),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'ماه بعد',
                  onPressed: () => shift(1),
                  icon: const Icon(CupertinoIcons.chevron_left),
                ),
              ],
            ),
            Row(
              children: [
                for (final label in 'شیدسچپج'.split(''))
                  Expanded(
                    child: Center(child: Text(label, style: small)),
                  ),
              ],
            ),
            for (int row = 0; row * 7 < month.monthLength + offset; row++)
              Row(
                children: [
                  for (int col = 0; col < 7; col++)
                    Expanded(
                      child: Builder(
                        builder: (_) {
                          final d = row * 7 + col + 1 - offset;
                          if (d < 1 || d > month.monthLength)
                            return const SizedBox.shrink();
                          final date = Jalali(
                            month.year,
                            month.month,
                            d,
                          ).toDateTime();
                          final active = DateUtils.isSameDay(widget.day, date);
                          return Semantics(
                            selected: active,
                            label: persianDate(date, weekday: true),
                            child: TextButton(
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(44, 46),
                                backgroundColor: active
                                    ? lilac
                                    : DateUtils.isSameDay(today, date)
                                    ? sand
                                    : null,
                              ),
                              onPressed: date.year < 2020 || date.year > 2100
                                  ? null
                                  : () => Navigator.pop(context, date),
                              child: Text(fa(d)),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            TextButton(
              onPressed: () =>
                  Navigator.pop(context, DateUtils.dateOnly(today)),
              child: const Text('امروز'),
            ),
          ],
        ),
      ),
    );
  }
}
