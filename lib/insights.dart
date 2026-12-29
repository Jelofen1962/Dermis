part of 'main.dart';

typedef SkinMetric = ({String label, String value, String note});
List<SkinMetric> skinMetrics(Analysis analysis, Zone? zone) {
  final wholeValues = analysis.values[whole]!;
  final values = zone == null ? wholeValues : analysis.values[zone.label]!;
  final regions = analysis.values.entries.where((e) => e.key != whole);
  num? regional(String name, {bool sum = false}) {
    if (zone != null) return values[name];
    final valid = regions.map((e) => e.value[name]).whereType<num>();
    if (valid.isEmpty) return null;
    return valid.reduce((a, b) => a + b) / (sum ? 1 : valid.length);
  }

  String percent(num? value) => value == null ? '—' : '${fa(value.round())}٪';
  final red = values['Low red contrast (%)'];
  final spots = regional('${PatternKind.dark.label} (count)', sum: true);
  final area = zone == null ? 'عکس' : zonesFa[zone.index];
  return [
    (
      label: 'یکنواختی',
      value: percent(values['Tone consistency (%)']),
      note: 'این عدد یکدستی رنگ را در $area نشان می‌دهد.',
    ),
    (
      label: 'بافت',
      value: percent(values['Texture regularity (%)']),
      note: 'این عدد یکدستی بافت را در $area نشان می‌دهد.',
    ),
    (
      label: 'درخشندگی',
      value: percent(regional('Possible shine (%)')),
      note: 'سهم نقاط روشن در $area را نشان می‌دهد.',
    ),
    (
      label: 'سرخی',
      value: percent(red == null ? null : 100 - red),
      note: 'سهم سرخی موضعی در $area را نشان می‌دهد.',
    ),
    (
      label: 'لکه‌ها',
      value: spots == null ? '—' : '${fa(spots.toInt())} نقطه',
      note: 'تعداد نقاط تیره‌تر از اطراف در $area.',
    ),
  ];
}

ImageProvider portraitForScreen(BuildContext context, ImageProvider source) {
  final physicalWidth =
      MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context);
  return ResizeImage(source, width: physicalWidth.round().clamp(1, 2048));
}

class BloomPhoto extends StatelessWidget {
  final ImageProvider image;
  final DateTime date;
  final Map<Zone, Offset> points;
  final Zone? selected;
  final List<SkinMetric> metrics;
  final int metric;
  final bool original;
  final VoidCallback back;
  final VoidCallback? toggle;
  final ValueChanged<Zone> selectZone;
  final ValueChanged<int> selectMetric;
  final Widget? overlay, portrait;
  final String? modeLabel;
  final Widget? controls;
  const BloomPhoto({
    required this.image,
    required this.date,
    required this.points,
    required this.selected,
    required this.metrics,
    required this.metric,
    required this.original,
    required this.back,
    required this.toggle,
    required this.selectZone,
    required this.selectMetric,
    this.overlay,
    this.portrait,
    this.modeLabel,
    this.controls,
    super.key,
  });
  @override
  Widget build(BuildContext context) {
    final value = metrics.isEmpty ? null : metrics[metric];
    final narrow = MediaQuery.sizeOf(context).width < 365;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(34),
            child: AspectRatio(
              aspectRatio: 4 / 5,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  portrait ??
                      Image(
                        image: portraitForScreen(context, image),
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const ColoredBox(
                          color: Color(0xff24202a),
                          child: Center(
                            child: Text(
                              'عکس باز نشد',
                              style: TextStyle(color: Colors.white),
                            ),
                          ),
                        ),
                      ),
                  if (overlay != null)
                    Offstage(
                      offstage: original,
                      child: RepaintBoundary(child: overlay!),
                    ),
                  IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: night
                              ? const [
                                  Color(0xf51c1625),
                                  Color(0xb31c1625),
                                  Color(0x001c1625),
                                ]
                              : const [
                                  Color(0xfffffaff),
                                  Color(0xeff7effc),
                                  Color(0x00f7effc),
                                ],
                          stops: const [0, .18, .39],
                        ),
                      ),
                    ),
                  ),
                  if (value != null &&
                      !original &&
                      (overlay == null || controls != null))
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: motion(context, 280),
                      curve: const Interval(.24, 1, curve: Curves.easeOut),
                      builder: (_, v, c) => Opacity(opacity: v, child: c),
                      child: LayoutBuilder(
                        builder: (_, box) {
                          final size = box.biggest;
                          final pos = points[selected];
                          final above =
                              pos != null &&
                              pos.dy * size.height > size.height - 92;
                          final availableWidth =
                              size.width - (controls == null ? 0 : 58);
                          final caption = math.min(132.0, availableWidth);
                          return Stack(
                            children: [
                              for (final e in points.entries)
                                Positioned(
                                  left: e.value.dx * size.width - 22,
                                  top: e.value.dy * size.height - 22,
                                  child: Press(
                                    label: zonesFa[e.key.index],
                                    selected: e.key == selected,
                                    onTap: () => selectZone(e.key),
                                    child: Center(
                                      child: AnimatedContainer(
                                        duration: motion(context, 200),
                                        width: 13,
                                        height: 13,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: e.key == selected
                                              ? violet
                                              : Colors.white,
                                          boxShadow: const [
                                            BoxShadow(
                                              color: Color(0x55ffffff),
                                              spreadRadius: 5,
                                            ),
                                            BoxShadow(
                                              color: Color(0x63322436),
                                              offset: Offset(0, 2),
                                              blurRadius: 8,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              if (pos != null) ...[
                                Positioned(
                                  left: pos.dx * size.width,
                                  top: pos.dy * size.height + (above ? -30 : 8),
                                  width: 1,
                                  height: 22,
                                  child: const IgnorePointer(
                                    child: ColoredBox(color: Colors.white),
                                  ),
                                ),
                                Positioned(
                                  left: (pos.dx * availableWidth - caption / 2)
                                      .clamp(0.0, size.width - caption),
                                  width: caption,
                                  top: above ? null : pos.dy * size.height + 30,
                                  bottom: above
                                      ? size.height - pos.dy * size.height + 30
                                      : null,
                                  child: IgnorePointer(
                                    child: Center(
                                      child: AnimatedSwitcher(
                                        duration: motion(context, 200),
                                        layoutBuilder: (current, _) =>
                                            current ?? const SizedBox.shrink(),
                                        child: Container(
                                          key: ValueKey((selected, metric)),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xdb25192e),
                                            borderRadius: BorderRadius.circular(
                                              18,
                                            ),
                                          ),
                                          child: Text(
                                            '${value.label}، ${value.value}',
                                            textAlign: TextAlign.center,
                                            style: type(12, 550, Colors.white),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          );
                        },
                      ),
                    ),
                  if (!original && controls != null)
                    PositionedDirectional(
                      start: narrow ? 0 : 4,
                      top: narrow ? 70 : 92,
                      bottom: 30,
                      width: 100,
                      child: controls!,
                    ),
                  Align(
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: narrow ? 12 : 26,
                      ),
                      child: Row(
                        children: [
                          roundAction(
                            'back',
                            modeLabel == null ? 'برگشت به خانه' : 'برگشت',
                            back,
                            onPhoto: true,
                          ),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      modeLabel ?? persianDate(date),
                                      style: small.copyWith(color: heading),
                                    ),
                                    Text(
                                      'پوست از نزدیک',
                                      style: titleStyle.copyWith(
                                        color: heading,
                                        fontSize: narrow ? 19 : 21,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          if (toggle != null)
                            roundAction(
                              'eye',
                              original ? 'نمایش نقاط' : 'عکس اصلی',
                              toggle!,
                              onPhoto: true,
                            )
                          else
                            const SizedBox(width: 44),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (value != null)
          Rise(
            Transform.translate(
              offset: const Offset(0, -24),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: DecoratedBox(
                  decoration: surface(color: Colors.transparent),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(30),
                    child: RepaintBoundary(
                      child: Container(
                        color: glass,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 20,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    selected == null
                                        ? 'تحلیل هوشمند'
                                        : 'تحلیل ${zonesFa[selected!.index]}',
                                    style: type(17, 740),
                                  ),
                                ),
                                glyph('sparkle'),
                              ],
                            ),
                            const SizedBox(height: 14),
                            LayoutBuilder(
                              builder: (context, box) => SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    for (final (i, m) in metrics.indexed) ...[
                                      if (i > 0) const SizedBox(width: 3),
                                      SizedBox(
                                        width: math.max(
                                          (box.maxWidth - 12) / 5,
                                          MediaQuery.textScalerOf(
                                            context,
                                          ).scale(48),
                                        ),
                                        child: Press(
                                          selected: i == metric,
                                          onTap: () => selectMetric(i),
                                          child: AnimatedContainer(
                                            duration: motion(context, 220),
                                            decoration: surface(
                                              color: i == metric ? lilac : card,
                                              radius: 16,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 10,
                                            ),
                                            child: Column(
                                              children: [
                                                AnimatedSwitcher(
                                                  duration: motion(
                                                    context,
                                                    200,
                                                  ),
                                                  transitionBuilder:
                                                      (
                                                        child,
                                                        animation,
                                                      ) => ScaleTransition(
                                                        scale: Tween(
                                                          begin: .88,
                                                          end: 1.0,
                                                        ).animate(animation),
                                                        child: FadeTransition(
                                                          opacity: animation,
                                                          child: child,
                                                        ),
                                                      ),
                                                  child: Text(
                                                    m.value,
                                                    key: ValueKey((
                                                      m.value,
                                                      selected,
                                                    )),
                                                    style: type(
                                                      narrow ? 14 : 16,
                                                      750,
                                                      i == metric
                                                          ? heading
                                                          : ink,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(height: 3),
                                                Text(m.label, style: type(11)),
                                                const SizedBox(height: 7),
                                                _MetricTrack(
                                                  m.value,
                                                  i == metric,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            AnimatedSwitcher(
                              duration: motion(context, 200),
                              layoutBuilder: (current, _) =>
                                  current ?? const SizedBox.shrink(),
                              child: Text(
                                value.value == '—'
                                    ? 'برای این برآورد داده‌ی کافی نداریم.'
                                    : value.note,
                                key: ValueKey((metric, selected)),
                                style: type(14, 400),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'نور و زاویه‌ی عکس بر این برآورد اثر دارند.',
                              style: small,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            delay: 40,
          ),
      ],
    );
  }
}

class LayerPicker extends StatefulWidget {
  final List<Zone> zones;
  final Zone? selected;
  final PatternKind? pattern;
  final Map<PatternKind, int?> counts;
  final ValueChanged<Zone?> selectZone;
  final ValueChanged<PatternKind?> selectPattern;
  const LayerPicker({
    super.key,
    required this.zones,
    required this.selected,
    required this.pattern,
    required this.counts,
    required this.selectZone,
    required this.selectPattern,
  });
  @override
  State<LayerPicker> createState() => _LayerPickerState();
}

class _LayerPickerState extends State<LayerPicker> {
  late bool details = widget.pattern != null;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 365;
    final base = narrow ? 44.0 : 50.0;
    final scaled = MediaQuery.textScalerOf(context).scale(11);
    final width = details
        ? 96.0
        : math.min(100.0, base + math.max(0.0, scaled - 11) * 3);
    Widget item(String label, Color color, bool active, VoidCallback? tap) {
      final dot = Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      );
      final short = label.replaceFirst('گونه‌ی ', '');
      final title = Text(
        short,
        semanticsLabel: label,
        textAlign: TextAlign.center,
        style: type(
          11,
          600,
          active
              ? const Color(0xff24202a)
              : tap == null
              ? Colors.white70
              : Colors.white,
        ),
      );
      return Press(
        onTap: tap,
        selected: active,
        child: AnimatedContainer(
          duration: motion(context, 160),
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(18),
          ),
          child: details
              ? Row(
                  children: [
                    const SizedBox(width: 4),
                    dot,
                    Expanded(child: title),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [dot, const SizedBox(height: 2), title],
                ),
        ),
      );
    }

    return Align(
      alignment: AlignmentDirectional.topStart,
      child: AnimatedSize(
        duration: motion(context, 190),
        alignment: AlignmentDirectional.topStart,
        curve: Curves.easeOutCubic,
        child: Container(
          width: width,
          padding: EdgeInsets.symmetric(
            horizontal: narrow ? 0 : 3,
            vertical: 3,
          ),
          decoration: BoxDecoration(
            color: const Color(0xd824202a),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.counts.isNotEmpty)
                Press(
                  label: details ? 'ناحیه‌ها' : 'لایه‌ها',
                  onTap: () => setState(() => details = !details),
                  child: Center(
                    child: glyph(
                      details ? 'back' : 'layers',
                      size: 20,
                      color: Colors.white,
                    ),
                  ),
                ),
              Flexible(
                child: ListView(
                  key: ValueKey(details),
                  primary: false,
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  children: details
                      ? [
                          item(
                            'رنگ ناحیه‌ها',
                            violet,
                            widget.pattern == null,
                            () => widget.selectPattern(null),
                          ),
                          for (final e in widget.counts.entries)
                            item(
                              '${patternNames[e.key.index]} ‌${e.value == null ? '—' : fa(e.value!)}',
                              e.key.color,
                              widget.pattern == e.key,
                              e.value == null
                                  ? null
                                  : () => widget.selectPattern(e.key),
                            ),
                        ]
                      : [
                          item(
                            'همه',
                            violet,
                            widget.selected == null,
                            () => widget.selectZone(null),
                          ),
                          for (final z in widget.zones)
                            item(
                              zonesFa[z.index],
                              z.color,
                              z == widget.selected,
                              () => widget.selectZone(
                                z == widget.selected ? null : z,
                              ),
                            ),
                        ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetricTrack extends StatelessWidget {
  const _MetricTrack(this.value, this.active);
  final String value;
  final bool active;
  @override
  Widget build(BuildContext context) {
    final percent = value.endsWith('٪')
        ? int.tryParse(
            value
                .replaceAllMapped(
                  RegExp('[۰-۹]'),
                  (m) => (m[0]!.codeUnitAt(0) - 0x6f0).toString(),
                )
                .replaceAll('٪', ''),
          )
        : null;
    if (percent == null)
      return Container(
        height: 4,
        width: active ? 18 : 6,
        decoration: BoxDecoration(
          color: active ? heading : quiet.withAlpha(100),
          borderRadius: BorderRadius.circular(8),
        ),
      );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: (percent / 100).clamp(0.0, 1.0)),
        duration: motion(context, 280),
        builder: (_, v, _) => LinearProgressIndicator(
          value: v,
          minHeight: 4,
          borderRadius: BorderRadius.circular(4),
          color: active ? heading : quiet,
          backgroundColor: ink.withAlpha(28),
        ),
      ),
    );
  }
}
