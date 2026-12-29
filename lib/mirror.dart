import 'dart:async';
import 'package:flutter/services.dart' show HapticFeedback;
import 'models.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import 'advice.dart';
import 'care.dart';
import 'elements.dart';
import 'main.dart' show showStepDetails, BloomPhoto;

class ScanWait extends StatefulWidget {
  const ScanWait({
    super.key,
    required this.stage,
    this.photo,
    this.progress,
    this.cancel,
    this.questions,
  });
  final ImageProvider? photo;
  final String stage;
  final double? progress;
  final VoidCallback? cancel;
  final Widget? questions;

  @override
  State<ScanWait> createState() => _ScanWaitState();
}

class _ScanWaitState extends State<ScanWait>
    with SingleTickerProviderStateMixin {
  late final sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2900),
  );
  int tip = 0;
  bool paused = false;
  static const tips = [
    'برای مقایسه‌ی بهتر، هر بار در نور یکسان عکس بگیرید.',
    'مرطوب‌کننده را روی پوست کمی نم‌دار بزنید.',
    'هر بار فقط یک محصول تازه به روتینتان اضافه کنید.',
    'صورت را با ضربه‌های آرام حوله خشک کنید.',
  ];

  void syncMotion() {
    if (MediaQuery.disableAnimationsOf(context) ||
        paused ||
        widget.photo == null) {
      sweep.stop();
    } else if (!sweep.isAnimating) {
      sweep.repeat(reverse: true);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncMotion();
  }

  @override
  void didUpdateWidget(ScanWait oldWidget) {
    super.didUpdateWidget(oldWidget);
    syncMotion();
  }

  @override
  void dispose() {
    sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final value = widget.progress;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              if (widget.photo case final photo?)
                Stack(
                  children: [
                    _Portrait(photo: photo),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: RepaintBoundary(
                          child: CustomPaint(painter: _Sweep(sweep, reduce)),
                        ),
                      ),
                    ),
                    if (!reduce)
                      PositionedDirectional(
                        top: 14,
                        end: 16,
                        child: IconButton.filledTonal(
                          style: IconButton.styleFrom(
                            backgroundColor: card,
                            foregroundColor: heading,
                          ),
                          tooltip: paused
                              ? 'ادامه‌ی پویانمایی'
                              : 'توقف پویانمایی',
                          icon: Icon(
                            paused
                                ? CupertinoIcons.play_fill
                                : CupertinoIcons.pause_fill,
                            size: 19,
                          ),
                          onPressed: () {
                            setState(() => paused = !paused);
                            syncMotion();
                          },
                        ),
                      ),
                  ],
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 54),
                  child: Icon(
                    CupertinoIcons.viewfinder,
                    size: 68,
                    color: heading,
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        widget.stage,
                        style: hint.copyWith(color: quiet),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.photo != null
                          ? 'پوست شما از نزدیک'
                          : 'راهنمای مراقبت',
                      style: titleStyle.copyWith(color: heading, fontSize: 25),
                    ),
                    gap,
                    Row(
                      children: [
                        Expanded(
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: value ?? 0),
                            duration: motion(context),
                            builder: (_, v, child) => LinearProgressIndicator(
                              value: value == null ? null : v,
                              minHeight: 6,
                              borderRadius: BorderRadius.circular(8),
                              color: night ? violet : const Color(0xff9469c0),
                              backgroundColor: lilac,
                            ),
                          ),
                        ),
                        if (value != null) ...[
                          const SizedBox(width: 14),
                          Text('${fa((value * 100).round())}٪', style: sub),
                        ],
                      ],
                    ),
                    gap,
                    TextButton(
                      onPressed: () =>
                          setState(() => tip = (tip + 1) % tips.length),
                      child: Row(
                        children: [
                          Icon(CupertinoIcons.wand_stars, color: heading),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              tips[tip],
                              style: hint,
                              textAlign: TextAlign.start,
                            ),
                          ),
                          const Icon(CupertinoIcons.chevron_left, size: 16),
                        ],
                      ),
                    ),
                    gap,
                    if (widget.questions case final questions?) questions,
                    gap,
                  ],
                ),
              ),
            ],
          ),
        ),
        if (widget.cancel != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
            child: SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: widget.cancel,
                child: const Text('لغو و پاک کردن این بررسی'),
              ),
            ),
          ),
      ],
    );
  }
}

class _Sweep extends CustomPainter {
  _Sweep(this.animation, this.still) : super(repaint: animation);
  final Animation<double> animation;
  final bool still;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTRB(
      size.width * .09,
      size.height * .12,
      size.width * .91,
      size.height * .82,
    );
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (final p in [
      rect.topLeft,
      rect.topRight,
      rect.bottomLeft,
      rect.bottomRight,
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(p.dx + (p.dx < rect.center.dx ? 22 : -22), p.dy)
          ..lineTo(p.dx, p.dy)
          ..lineTo(p.dx, p.dy + (p.dy < rect.center.dy ? 22 : -22)),
        paint,
      );
    }
    final y =
        rect.top +
        rect.height *
            (still ? .5 : Curves.easeInOut.transform(animation.value));
    final light = Rect.fromLTRB(
      rect.left,
      y,
      rect.right,
      y + size.height * .12,
    );
    canvas.drawRect(
      light,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x78f7ebff), Color(0x00f7ebff)],
        ).createShader(light),
    );
    canvas.drawLine(light.topLeft, light.topRight, paint);
  }

  @override
  bool shouldRepaint(_Sweep old) =>
      old.still != still || old.animation != animation;
}

// Position markers in the image's own box, before cropping the hero vertically.
class _Portrait extends StatelessWidget {
  const _Portrait({
    required this.photo,
    this.points = const {},
    this.selected = '',
    this.select,
    this.framed = false,
  });
  final ImageProvider photo;
  final Map<String, Offset> points;
  final String selected;
  final ValueChanged<String>? select;
  final bool framed;
  @override
  Widget build(BuildContext context) {
    final height = (MediaQuery.sizeOf(context).height * .47).clamp(
      245.0,
      445.0,
    );
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRect(
            child: OverflowBox(
              minHeight: 0,
              maxHeight: double.infinity,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Image(
                    image: ResizeImage.resizeIfNeeded(900, null, photo),
                    width: double.infinity,
                    fit: BoxFit.fitWidth,
                    excludeFromSemantics: true,
                    errorBuilder: (_, _, _) => SizedBox(
                      height: height,
                      child: const Center(child: Text('عکس باز نشد')),
                    ),
                  ),
                  if (points.isNotEmpty)
                    Positioned.fill(
                      child: LayoutBuilder(
                        builder: (context, box) {
                          return Stack(
                            children: [
                              for (final e in points.entries)
                                Positioned(
                                  left: box.maxWidth * e.value.dx - 24,
                                  top: box.maxHeight * e.value.dy - 24,
                                  child: Semantics(
                                    selected: e.key == selected,
                                    button: true,
                                    label: RegionNote.labels[e.key],
                                    child: GestureDetector(
                                      key: ValueKey('mirror-${e.key}'),
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () => select?.call(e.key),
                                      child: SizedBox.square(
                                        dimension: 48,
                                        child: Center(
                                          child: AnimatedContainer(
                                            duration: motion(context),
                                            width: e.key == selected ? 21 : 13,
                                            height: e.key == selected ? 21 : 13,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: e.key == selected
                                                  ? plum
                                                  : Colors.white,
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.white.withAlpha(
                                                    e.key == selected
                                                        ? 210
                                                        : 105,
                                                  ),
                                                  spreadRadius: 6,
                                                ),
                                                const BoxShadow(
                                                  color: Color(0x361a0e26),
                                                  blurRadius: 10,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              if (points[selected] case final pos?)
                                Positioned(
                                  left: (box.maxWidth * pos.dx - 42).clamp(
                                    0.0,
                                    (box.maxWidth - 84).clamp(
                                      0.0,
                                      double.infinity,
                                    ),
                                  ),
                                  top: box.maxHeight * pos.dy - 56,
                                  width: 84,
                                  child: IgnorePointer(
                                    child: Center(
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          color: card,
                                          borderRadius: BorderRadius.circular(
                                            24,
                                          ),
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 4,
                                          ),
                                          child: Text(
                                            RegionNote.labels[selected]!,
                                            style: sub.copyWith(
                                              fontSize: 12,
                                              color: heading,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (!framed)
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0, .80, 1],
                    colors: [paper.withAlpha(0), paper.withAlpha(0), paper],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class MirrorResult extends StatefulWidget {
  const MirrorResult({
    super.key,
    required this.guide,
    this.photo,
    this.anchors = const {},
    this.online = false,
    this.date,
    this.onSmart,
    this.onLayers,
  });
  final Guide guide;
  final ImageProvider? photo;
  final Map<String, Offset> anchors;
  final bool online;
  final DateTime? date;
  final VoidCallback? onSmart, onLayers;
  @override
  State<MirrorResult> createState() => _MirrorResultState();
}

class _MirrorResultState extends State<MirrorResult> {
  int index = 0;
  bool original = false;
  bool opening = false;
  void pick(String zone) {
    final n = widget.guide.regions.indexWhere((r) => r.zone == zone);
    setState(() => index = n + 1);
  }

  Future<void> unlock() async {
    if (opening) return;
    opening = true;
    try {
      final pack = await modelStatus();
      if (!mounted) return;
      final mode = await offerModels(context, pack, upgrade: true);
      if (!mounted || mode != ScanMode.smart) return;
      if (widget.onSmart != null) {
        widget.onSmart!();
        Navigator.pop(context);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'برای دیدن لایه‌ها، عکس را در حالت هوشمند دوباره بررسی کنید.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('مدل‌ها در دسترس نیستند.')),
        );
    } finally {
      opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final guide = widget.guide;
    final regions = guide.regions;
    final current = index > 0 && index <= regions.length
        ? regions[index - 1]
        : null;
    final selected = current?.zone ?? '';
    final points = <String, Offset>{
      for (final r in regions)
        if (widget.online && r.x != null && r.y != null)
          r.zone: Offset(r.x!, r.y!)
        else if (widget.anchors[r.zone] case final anchor?)
          r.zone: anchor,
    };
    final labels = [
      'خلاصه',
      for (final region in regions) region.label,
      'روتین صبح',
      'روتین شب',
      'محصولات',
    ];
    final period = index - regions.length - 1;
    final routine = period == 0 || period == 1;
    final products = period == 2;
    final canOpen = widget.online || widget.onLayers != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.photo case final photo?)
          BloomPhoto(
            image: photo,
            date: widget.date ?? DateTime.now(),
            points: const {},
            selected: null,
            metrics: const [],
            metric: 0,
            original: original,
            back: () => Navigator.maybePop(context),
            modeLabel: widget.online ? 'آنلاین' : 'هوشمند',
            toggle: () => setState(() => original = !original),
            selectZone: (_) {},
            selectMetric: (_) {},
            portrait: _Portrait(
              photo: photo,
              points: original ? const {} : points,
              selected: selected,
              select: pick,
              framed: true,
            ),
            controls: !canOpen
                ? null
                : Align(
                    alignment: AlignmentDirectional.topStart,
                    child: Material(
                      color: const Color(0xdf24202a),
                      borderRadius: BorderRadius.circular(19),
                      child: IconButton(
                        tooltip: widget.online
                            ? 'باز کردن لایه‌های هوشمند'
                            : 'دیدن لایه‌ها',
                        onPressed: widget.online ? unlock : widget.onLayers,
                        icon: Badge(
                          isLabelVisible: widget.online,
                          backgroundColor: violet,
                          label: const Icon(
                            Icons.lock_rounded,
                            size: 11,
                            color: plum,
                          ),
                          child: const Icon(
                            Icons.layers_outlined,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.center,
                children: [
                  for (final (i, label) in labels.indexed)
                    Semantics(
                      selected: i == index,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: heading,
                          backgroundColor: i == index
                              ? lilac
                              : Colors.transparent,
                          minimumSize: const Size(52, 44),
                        ),
                        onPressed: () => setState(() => index = i),
                        child: Text(label),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              GuideDeck(
                index: index,
                count: labels.length,
                onChange: (v) => setState(() => index = v),
                tint: period == 0
                    ? sand
                    : period == 1
                    ? lilac
                    : card,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          products
                              ? Icons.spa_outlined
                              : routine
                              ? (period == 0
                                    ? CupertinoIcons.sun_max
                                    : CupertinoIcons.moon)
                              : CupertinoIcons.wand_stars,
                          size: 21,
                          color: heading,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            products
                                ? 'محصولات پیشنهادی'
                                : routine
                                ? labels[index]
                                : current?.title ?? 'نگاهی به پوست شما',
                            style: sub.copyWith(color: heading),
                          ),
                        ),
                        Text(
                          fa('${index + 1} / ${labels.length}'),
                          style: hint.copyWith(color: quiet),
                        ),
                      ],
                    ),
                    gap,
                    if (products)
                      for (final p in guide.products.values)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Bottle(p.kind),
                          title: Text(fa(p.name), style: sub),
                          subtitle: Text(fa(p.reason), style: hint),
                          onTap: () => showStepDetails(
                            context,
                            guide.steps[(guide.data['routine'] as List)
                                .indexWhere((r) => r['product'] == p.id)],
                          ),
                        )
                    else if (routine)
                      for (final step in guide.steps.where(
                        (s) => s.period == period,
                      ))
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Bottle(step.kind),
                          title: Text(fa(step.product), style: sub),
                          subtitle: Text(clock(step.minute)),
                          onTap: () => showStepDetails(context, step),
                        )
                    else if (current != null)
                      Text(fa(current.note), style: hint.copyWith(fontSize: 16))
                    else ...[
                      Text(
                        fa(guide.summary),
                        style: sub.copyWith(fontSize: 18),
                      ),
                      const SizedBox(height: 6),
                      Text(fa(guide.why), style: hint),
                      gap,
                      Text(
                        fa(guide.caution),
                        style: hint.copyWith(color: quiet),
                      ),
                    ],
                  ],
                ),
              ),
              FilledButton.icon(
                icon: const Icon(CupertinoIcons.sun_max),
                label: const Text('برنامه‌ی مراقبت'),
                onPressed: () => details(context, false),
              ),
              if (!products)
                TextButton.icon(
                  icon: const Icon(CupertinoIcons.chevron_left, size: 16),
                  label: const Text('محصولات پیشنهادی'),
                  onPressed: () => details(context, true),
                ),
            ],
          ),
        ),
      ],
    );
  }

  void details(BuildContext context, bool products) {
    final guide = widget.guide;
    int period = 0;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => StatefulBuilder(
        builder: (ctx, update) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        products ? 'محصولات پیشنهادی' : 'روتین روزانه',
                        style: titleStyle.copyWith(color: heading),
                      ),
                    ),
                    IconButton(
                      tooltip: 'بستن',
                      onPressed: () => Navigator.pop(sheet),
                      icon: const Icon(CupertinoIcons.xmark),
                    ),
                  ],
                ),
                if (!products) ...[
                  gap,
                  SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: 0,
                        label: Text('صبح'),
                        icon: Icon(CupertinoIcons.sun_max),
                      ),
                      ButtonSegment(
                        value: 1,
                        label: Text('شب'),
                        icon: Icon(CupertinoIcons.moon),
                      ),
                    ],
                    selected: {period},
                    onSelectionChanged: (v) => update(() => period = v.first),
                  ),
                ],
                gap,
                if (products)
                  for (final p in guide.products.values)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Bottle(p.kind),
                      title: Text(fa(p.name), style: sub),
                      subtitle: Text(fa(p.reason), style: hint),
                      trailing: const Icon(
                        CupertinoIcons.chevron_left,
                        size: 16,
                      ),
                      onTap: () => showStepDetails(
                        sheet,
                        guide.steps[(guide.data['routine'] as List).indexWhere(
                          (r) => r['product'] == p.id,
                        )],
                      ),
                    )
                else
                  for (final step in guide.steps.where(
                    (s) => s.period == period,
                  ))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Bottle(step.kind),
                      title: Text(fa(step.product), style: sub),
                      subtitle: Text(clock(step.minute), style: hint),
                      trailing: const Icon(
                        CupertinoIcons.chevron_left,
                        size: 16,
                      ),
                      onTap: () => showStepDetails(sheet, step),
                    ),
                gap,
                TextButton(
                  onPressed: () => update(() => products = !products),
                  child: Text(
                    products ? 'برنامه‌ی مراقبت' : 'محصولات پیشنهادی',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class GuideDeck extends StatefulWidget {
  const GuideDeck({
    super.key,
    required this.index,
    required this.count,
    required this.onChange,
    required this.child,
    required this.tint,
  });
  final int index, count;
  final ValueChanged<int> onChange;
  final Widget child;
  final Color tint;
  @override
  State<GuideDeck> createState() => _GuideDeckState();
}

class _GuideDeckState extends State<GuideDeck>
    with SingleTickerProviderStateMixin {
  late final slide = AnimationController(
    vsync: this,
    lowerBound: -1,
    upperBound: 1,
    value: 0,
  );
  Timer? hintTimer;
  bool moving = false;
  double drag = 0;
  bool interacted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    hintTimer?.cancel();
    if (interacted || motion(context) == Duration.zero) return;
    hintTimer = Timer(const Duration(seconds: 5), () async {
      if (ModalRoute.of(context)?.isCurrent == false) return;
      await slide.animateTo(
        .13,
        duration: motion(context, 260),
        curve: Curves.easeOutCubic,
      );
      if (mounted) restore();
    });
  }

  void restore() => slide.animateTo(
    0,
    duration: motion(context, 210),
    curve: Curves.easeOutCubic,
  );
  void interrupt() {
    interacted = true;
    hintTimer?.cancel();
    slide.stop();
  }

  @override
  void didUpdateWidget(GuideDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.index != oldWidget.index) {
      interrupt();
      moving = false;
      slide.value = 0;
    }
  }

  @override
  void dispose() {
    hintTimer?.cancel();
    slide.dispose();
    super.dispose();
  }

  Future<void> advance(int delta) async {
    if (moving) return;
    interrupt();
    moving = true;
    HapticFeedback.selectionClick();
    await slide.animateTo(
      delta.toDouble(),
      duration: motion(context, 180),
      curve: Curves.easeInCubic,
    );
    if (!mounted) return;
    widget.onChange((widget.index + delta) % widget.count);
    moving = false;
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(26);
    return Column(
      children: [
        GestureDetector(
          key: const ValueKey('guideDeck'),
          onHorizontalDragStart: (_) {
            if (!moving) {
              interrupt();
              drag = 0;
            }
          },
          onHorizontalDragUpdate: (d) {
            if (moving) return;
            drag += d.delta.dx / context.size!.width;
            if (motion(context) != Duration.zero) slide.value = drag;
          },
          onHorizontalDragCancel: () {
            if (!moving) restore();
          },
          onHorizontalDragEnd: (d) {
            if (moving) return;
            final speed = d.primaryVelocity ?? 0;
            if (drag.abs() > .16 || speed.abs() > 280) {
              advance((speed.abs() > 280 ? speed : drag) > 0 ? 1 : -1);
            } else {
              restore();
            }
          },
          child: AnimatedSize(
            duration: motion(context, 230),
            alignment: Alignment.topCenter,
            curve: Curves.easeOutCubic,
            child: Stack(
              children: [
                for (final i in [2, 1])
                  PositionedDirectional(
                    start: 11.0 * i,
                    end: 11.0 * i,
                    top: 16,
                    bottom: 16.0 - 8 * i,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Color.lerp(violet, paper, i == 1 ? 0.36 : 0.62),
                        borderRadius: radius,
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: AnimatedBuilder(
                    animation: slide,
                    builder: (_, child) => FractionalTranslation(
                      translation: Offset(slide.value, 0),
                      child: Transform.rotate(
                        angle: slide.value * .095,
                        alignment: Alignment.bottomCenter,
                        child: Opacity(
                          opacity: (1 - slide.value.abs() * slide.value.abs())
                              .clamp(0, 1)
                              .toDouble(),
                          child: child,
                        ),
                      ),
                    ),
                    child: TweenAnimationBuilder<double>(
                      key: ValueKey(widget.index),
                      tween: Tween(begin: 0, end: 1),
                      duration: motion(context, 210),
                      curve: Curves.easeOutCubic,
                      builder: (_, t, child) => Transform.scale(
                        scale: .94 + .06 * t,
                        child: Opacity(opacity: t, child: child),
                      ),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 172),
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: widget.tint,
                          borderRadius: radius,
                        ),
                        child: widget.child,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              tooltip: 'کارت قبلی',
              icon: const Icon(CupertinoIcons.chevron_right, size: 17),
              onPressed: () => advance(-1),
            ),
            for (int i = 0; i < widget.count; i++)
              AnimatedContainer(
                duration: motion(context, 180),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                height: 6,
                width: i == widget.index ? 20 : 6,
                decoration: BoxDecoration(
                  color: i == widget.index ? heading : quiet.withAlpha(85),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            IconButton(
              tooltip: 'کارت بعدی',
              icon: const Icon(CupertinoIcons.chevron_left, size: 17),
              onPressed: () => advance(1),
            ),
          ],
        ),
      ],
    );
  }
}
