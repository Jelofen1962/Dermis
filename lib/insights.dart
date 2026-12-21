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
      note: 'این عدد یکدستی رنگ رو در $area نشون می‌ده.',
    ),
    (
      label: 'بافت',
      value: percent(values['Texture regularity (%)']),
      note: 'این عدد یکدستی بافت رو در $area نشون می‌ده.',
    ),
    (
      label: 'درخشندگی',
      value: percent(regional('Possible shine (%)')),
      note: 'سهم نقاط روشن در $area رو می‌بینی.',
    ),
    (
      label: 'سرخی',
      value: percent(red == null ? null : 100 - red),
      note: 'سهم سرخی موضعی در $area رو می‌بینی.',
    ),
    (
      label: 'لکه‌ها',
      value: spots == null ? '—' : '${fa(spots.toInt())} نقطه',
      note: 'تعداد نقاط تیره‌تر از اطراف در $area.',
    ),
  ];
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
  final Widget? overlay;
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
    super.key,
  });
  @override
  Widget build(BuildContext context) {
    final value = metrics[metric];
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
                  Image(
                    image: image,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const ColoredBox(
                      color: ink,
                      child: Center(
                        child: Text(
                          'عکس باز نشد',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                  if (!original && overlay != null) overlay!,
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xda1e1325), Color(0x001e1325)],
                        stops: [0, .36],
                      ),
                    ),
                  ),
                  if (!original && overlay == null)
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
                          final caption = math.min(150.0, size.width);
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
                                  left: (pos.dx * size.width - caption / 2)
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
                                            '${value.label} ‌·‌ ${value.value}',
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
                            'برگشت به خانه',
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
                                      persianDate(date),
                                      style: small.copyWith(
                                        color: Colors.white,
                                      ),
                                    ),
                                    Text(
                                      'پوستت از نزدیک',
                                      style: titleStyle.copyWith(
                                        color: Colors.white,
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
        Rise(
          Transform.translate(
            offset: const Offset(0, -24),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: DecoratedBox(
                decoration: surface(color: Colors.transparent),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(30),
                  child: BackdropFilter(
                    filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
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
                                  'برآورد از روی عکس',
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
                                            color: i == metric
                                                ? lilac
                                                : Colors.white,
                                            radius: 50,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 10,
                                          ),
                                          child: Column(
                                            children: [
                                              Text(
                                                m.value,
                                                style: type(
                                                  narrow ? 13 : 14,
                                                  680,
                                                ),
                                              ),
                                              const SizedBox(height: 3),
                                              Text(m.label, style: type(11)),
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
                            'نور و زاویه روی این برآورد اثر دارن.',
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
