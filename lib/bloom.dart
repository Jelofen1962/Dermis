part of 'main.dart';

const _paths = {
  'home': 'M3 10 12 3l9 7v9q0 2-2 2h-5v-7h-4v7H5q-2 0-2-2Z',
  'day':
      'M5 5h14q2 0 2 2v12q0 2-2 2H5q-2 0-2-2V7q0-2 2-2ZM7 3v4m10-4v4M3 10h18m-14 4h1m4 0h1m4 0h.1m-10 4h1m4 0h1',
  'scan':
      'M3 8V5q0-2 2-2h3m8 0h3q2 0 2 2v3m0 8v3q0 2-2 2h-3m-8 0H5q-2 0-2-2v-3M3 12h18M9 16q3 3 6 0M9 8v1m6-1v1',
  'sun':
      'M17 12a5 5 0 1 0-10 0 5 5 0 0 0 10 0ZM12 1v2m0 18v2M1 12h2m18 0h2M4 4l2 2m12 12 2 2M4 20l2-2M18 6l2-2',
  'moon': 'M21 14A9.5 9.5 0 0 1 10 3a9.4 9.4 0 1 0 11 11Z',
  'check': 'M4 12l5 5L20 6',
  'arrow': 'm14 6-6 6 6 6',
  'back': 'm10 6 6 6-6 6',
  'bell': 'M5 11a7 7 0 0 1 14 0l2 6H3ZM10 20q2 2 4 0M12 2v2',
  'clean': 'M15 12c5 9-10 12-10 3 0-3 3-6 5-10Zm1-7h6m-3-3v6',
  'cream': 'M3 10h18v7q0 3-3 3H6q-3 0-3-3ZM4 6h16v4H4ZM9 15h6',
  'serum': 'm5 15 11-11q3-3 5 1 1 1-1 3L9 19l-5 1ZM12 6l6 6M8 12l4 4',
  'eye': 'M2 12q10-15 20 0-10 15-20 0ZM15 12a3 3 0 1 1-6 0 3 3 0 0 1 6 0Z',
  'layers': 'M2 7l10-5 10 5-10 5Z M2 12l10 5 10-5 M2 17l10 5 10-5',
  'sparkle': 'M10 4q0 8 8 8-8 0-8 9 0-9-8-9 8 0 8-8ZM19 2v6m-3-3h6',
};

class _Stroke extends CustomPainter {
  static final paths = _paths.map((k, v) => MapEntry(k, parseSvgPathData(v)));
  final String name;
  final Color color;
  const _Stroke(this.name, this.color);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24);
    canvas.drawPath(
      paths[name]!,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 1.65
        ..color = color,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Stroke old) => name != old.name || color != old.color;
}

Widget glyph(String name, {double size = 22, Color? color}) =>
    CustomPaint(size: Size.square(size), painter: _Stroke(name, color ?? ink));
TextStyle type(double size, [double weight = 550, Color? color]) => TextStyle(
  fontFamily: 'Vazirmatn',
  fontVariations: [ui.FontVariation('wght', weight)],
  fontSize: size,
  height: 1.7,
  letterSpacing: 0,
  color: color ?? ink,
);
TextStyle get small => type(12, 470, quiet);
const space10 = SizedBox(width: 10, height: 10);
const space6 = SizedBox(width: 6, height: 6);
bool compact(BuildContext context) => MediaQuery.sizeOf(context).height < 780;

class Press extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap, onLongPress;
  final String? label;
  final bool? selected;
  const Press({
    required this.onTap,
    this.onLongPress,
    required this.child,
    this.label,
    this.selected,
    super.key,
  });
  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> {
  bool down = false;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: widget.selected,
    enabled: widget.onTap != null,
    label: widget.label,
    child: InkWell(
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      onHighlightChanged: (v) {
        if (mounted) setState(() => down = v);
      },
      borderRadius: BorderRadius.circular(30),
      highlightColor: Colors.transparent,
      splashFactory: NoSplash.splashFactory,
      child: AnimatedScale(
        scale: down ? 0.95 : 1,
        duration: motion(context, 150),
        curve: Curves.easeOut,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          child: widget.child,
        ),
      ),
    ),
  );
}

Widget roundAction(
  String icon,
  String label,
  VoidCallback onTap, {
  bool onPhoto = false,
  bool active = false,
}) => Press(
  label: label,
  onTap: onTap,
  child: Container(
    height: 44,
    width: 44,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: onPhoto
          ? const Color(0x7321182c)
          : active
          ? violet
          : glass,
    ),
    child: glyph(icon, color: onPhoto ? Colors.white : ink),
  ),
);

class BloomNav extends StatelessWidget {
  final int index;
  final ValueChanged<int> select;
  const BloomNav(this.index, this.select, {super.key});
  static const labels = ['خانه', 'تقویم', 'بررسی عکس'];
  static const icons = ['home', 'day', 'scan'];
  @override
  Widget build(BuildContext context) {
    final duration = motion(context, 280);
    const curve = Curves.easeOutCubic;
    final textStyle = type(14, 550, inverseInk);
    final measure = TextPainter(
      text: TextSpan(text: labels[index], style: textStyle),
      textDirection: TextDirection.rtl,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final active = math.min(
      MediaQuery.sizeOf(context).width - 150,
      80 + measure.width,
    );
    measure.dispose();
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(56),
        boxShadow: const [
          BoxShadow(
            color: Color(0x16241438),
            blurRadius: 24,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(56),
        child: RepaintBoundary(
          child: ColoredBox(
            color: glass,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Stack(
                children: [
                  AnimatedPositionedDirectional(
                    start: index * 58.0,
                    top: 0,
                    bottom: 0,
                    width: active,
                    duration: duration,
                    curve: curve,
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        shape: StadiumBorder(),
                        color: ink,
                      ),
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final (i, label) in labels.indexed) ...[
                        if (i != 0) const SizedBox(width: 8),
                        AnimatedContainer(
                          width: i == index ? active : 50,
                          duration: duration,
                          curve: curve,
                          child: Press(
                            label: label,
                            selected: index == i,
                            onTap: () => select(i),
                            child: ExcludeSemantics(
                              child: Center(
                                child: TweenAnimationBuilder<double>(
                                  tween: Tween(end: i == index ? 1 : 0),
                                  duration: duration,
                                  curve: curve,
                                  builder: (_, v, child) => Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      glyph(
                                        icons[i],
                                        color: Color.lerp(ink, inverseInk, v)!,
                                      ),
                                      Flexible(
                                        child: ClipRect(
                                          child: Align(
                                            widthFactor: v,
                                            alignment: AlignmentDirectional
                                                .centerStart,
                                            child: Opacity(
                                              opacity: v,
                                              child: Padding(
                                                padding:
                                                    const EdgeInsetsDirectional.only(
                                                      start: 6,
                                                    ),
                                                child: Text(
                                                  label,
                                                  maxLines: 1,
                                                  softWrap: false,
                                                  overflow: TextOverflow.clip,
                                                  style: textStyle,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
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

class Stage extends StatelessWidget {
  final bool mini;
  final Widget child;
  const Stage({required this.child, this.mini = false, super.key});
  @override
  Widget build(BuildContext context) {
    final tight = compact(context);
    return DecoratedBox(
      decoration: surface(),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: Stack(
          alignment: AlignmentDirectional.centerStart,
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: Baked(
                  ProductStage(mini),
                  cache: artCache,
                  cacheKey: mini,
                ),
              ),
            ),
            Container(
              width: double.infinity,
              constraints: BoxConstraints(
                minHeight: mini ? (tight ? 86 : 120) : (tight ? 208 : 240),
              ),
              padding: EdgeInsets.symmetric(
                horizontal: mini && tight ? 16 : 20,
                vertical: mini ? 10 : 24,
              ),
              alignment: AlignmentDirectional.centerStart,
              child: FractionallySizedBox(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: mini ? 0.52 : .5,
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class Today extends StatelessWidget {
  final DateTime date;
  final VoidCallback calendar, profile, photo, reminders;
  final Widget portrait;
  final DateTime? last;
  final String? problem;
  final Widget? actions;
  const Today({
    required this.date,
    required this.calendar,
    required this.profile,
    required this.photo,
    required this.reminders,
    required this.portrait,
    this.last,
    this.problem,
    this.actions,
    super.key,
  });
  @override
  Widget build(BuildContext context) {
    final care = Care.shared;
    final done = care.done[dayKey(date)] ?? <int>{};
    final steps = care.steps;
    final next = steps.indexed
        .where((e) => !done.contains(e.$1))
        .firstOrNull
        ?.$2;
    final progress = steps.isEmpty ? 0.0 : done.length / steps.length;
    final tight = compact(context);
    final narrow = MediaQuery.sizeOf(context).width < 365;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 26, 16, 12),
      children: [
        Rise(
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(persianDate(date, weekday: true), style: small),
                    Text(
                      'سلام، ${fa(care.name)} جان',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: titleStyle.copyWith(
                        color: heading,
                        fontSize: narrow ? 19 : 21,
                      ),
                    ),
                  ],
                ),
              ),
              space10,
              roundAction(
                'bell',
                'یادآورها',
                reminders,
                active: care.reminders.any((v) => v >= 0),
              ),
              space10,
              Press(
                label: 'فضای من',
                onTap: profile,
                child: CircleAvatar(
                  radius: 22,
                  backgroundColor: lilac,
                  backgroundImage: care.avatar == null
                      ? null
                      : MemoryImage(care.avatar!),
                  child: care.avatar == null
                      ? Icon(CupertinoIcons.person, color: ink)
                      : null,
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: tight ? 14 : 22),
        if (problem != null) ...[
          panel([Text(problem!, style: sub)]),
          space10,
        ],
        Rise(
          Container(
            decoration: surface(color: glass, radius: 26),
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('مراقبت امروز', style: type(17, 740)),
                      Text(
                        fa('${done.length} از ${steps.length} قدم'),
                        style: small,
                      ),
                      space10,
                      FilledButton(
                        onPressed: calendar,
                        child: const Text('روتین من'),
                      ),
                    ],
                  ),
                ),
                space10,
                SizedBox.square(
                  dimension: narrow ? 96 : 116,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: progress),
                    duration: motion(context, 300),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, _) => Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned.fill(
                          child: Padding(
                            padding: const EdgeInsets.all(5),
                            child: Transform.flip(
                              flipX: true,
                              child: CircularProgressIndicator(
                                value: v,
                                strokeWidth: 9,
                                strokeCap: StrokeCap.round,
                                color: night ? violet : const Color(0xffad91ce),
                                backgroundColor: paper,
                              ),
                            ),
                          ),
                        ),
                        FittedBox(
                          child: Text(
                            fa('${(100 * v).round()}٪'),
                            style: type(narrow ? 22 : 26, 780, heading),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          delay: 40,
        ),
        SizedBox(height: tight ? 8 : 16),
        Row(
          children: [
            Expanded(child: Text('قدم‌های امروز', style: type(17, 740))),
            Press(
              onTap: calendar,
              child: Row(
                children: [
                  Text('تقویم', style: type(13, 550, quiet)),
                  space6,
                  glyph('arrow', size: 17, color: quiet),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Rise(
          Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: surface(color: glass, radius: 26),
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final (i, s) in steps.indexed)
                      SizedBox(
                        width: math.max(
                          MediaQuery.textScalerOf(context).scale(56),
                          box.maxWidth / math.max(1, math.min(5, steps.length)),
                        ),
                        child: Press(
                          selected: done.contains(i),
                          label:
                              '${fa(s.product)}، ${times[s.period]}، ${clock(stepMinute(steps, s))}',
                          onLongPress: () => showStepDetails(context, s),
                          onTap: () => care.toggle(context, date, i),
                          child: Column(
                            children: [
                              AnimatedContainer(
                                duration: motion(context, 200),
                                width: 46,
                                height: 46,
                                alignment: Alignment.center,
                                decoration: surface(
                                  radius: 18,
                                  color: done.contains(i)
                                      ? (night ? lilac : violet)
                                      : glass,
                                ),
                                child: AnimatedSwitcher(
                                  duration: motion(context, 180),
                                  child: KeyedSubtree(
                                    key: ValueKey(done.contains(i)),
                                    child: done.contains(i)
                                        ? glyph('check')
                                        : Stack(
                                            alignment: Alignment.center,
                                            children: [
                                              Transform.rotate(
                                                angle: (i % 3 - 1) * .15,
                                                child: SizedBox.square(
                                                  dimension: 40,
                                                  child: FittedBox(
                                                    child: Bottle(s.kind),
                                                  ),
                                                ),
                                              ),
                                              PositionedDirectional(
                                                top: 2,
                                                end: 0,
                                                child: glyph(
                                                  s.period == 0
                                                      ? 'sun'
                                                      : 'moon',
                                                  size: 12,
                                                  color: heading,
                                                ),
                                              ),
                                            ],
                                          ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          delay: 40,
        ),
        SizedBox(height: tight ? 14 : 22),
        if (actions != null) ...[const ScanSelector(), space10],
        Rise(
          SizedBox(
            height: math.max(
              tight ? 144.0 : 160.0,
              MediaQuery.textScalerOf(context).scale(138),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Press(
                    onTap: photo,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(30),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          portrait,
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                stops: [.22, 1],
                                colors: [Colors.transparent, Color(0xcc130b18)],
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.all(narrow ? 10 : 14),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  last == null
                                      ? 'شروعی دلنشین'
                                      : 'آخرین بررسی، ${persianDate(last!)}',
                                  style: small.copyWith(color: Colors.white),
                                ),
                                Text(
                                  last == null ? 'بررسی عکس' : 'پوست از نزدیک',
                                  style: titleStyle.copyWith(
                                    fontSize: 14,
                                    height: 1.6,
                                    color: Colors.white,
                                    fontVariations: const [
                                      ui.FontVariation('wght', 650),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                space10,
                if (actions != null)
                  Expanded(
                    child: Container(
                      decoration: surface(
                        gradient: LinearGradient(
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                          colors: [card, sand],
                        ),
                      ),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: actions,
                    ),
                  )
                else
                  Expanded(
                    child: Press(
                      onTap: calendar,
                      child: Container(
                        decoration: surface(
                          gradient: LinearGradient(
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                            colors: [card, sand],
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        alignment: Alignment.center,
                        child: AnimatedSwitcher(
                          duration: motion(context, 220),
                          child: Column(
                            key: ValueKey(next),
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (next != null)
                                Bottle(next.kind)
                              else
                                glyph('check'),
                              const SizedBox(height: 6),
                              Text(
                                next == null
                                    ? 'امروز'
                                    : 'قدم بعدی، ${clock(stepMinute(steps, next))}',
                                style: small,
                              ),
                              Text(
                                next == null
                                    ? 'مراقبت امروز کامل شد'
                                    : fa(next.product),
                                style: type(15, 680),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          delay: 40,
        ),
      ],
    );
  }
}

int stepMinute(List<StepItem> steps, StepItem item) => item.minute >= 0
    ? item.minute
    : (item.period == 0 ? 480 : 1260) +
          steps.where((s) => s.period == item.period).toList().indexOf(item) *
              5;

class ZoneOverlay extends StatelessWidget {
  const ZoneOverlay(this.map, this.selected, {super.key, this.cache});
  final Map<ui.Path, ui.Image>? cache;
  final SkinMap map;
  final Zone? selected;
  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      for (final e in map.paths.entries)
        Baked(
          RegionMask(e.value),
          key: ValueKey(e.key),
          maskSide: 512,
          cache: cache,
          cacheKey: e.value,
          tint: e.key.color.withAlpha(
            selected == null
                ? 145
                : selected == e.key
                ? 182
                : 52,
          ),
        ),
    ],
  );
}
