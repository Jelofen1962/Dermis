import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import 'advice.dart';
import 'care.dart';
import 'elements.dart';
import 'main.dart' show showStepDetails;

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
  });
  final ImageProvider photo;
  final Map<String, Offset> points;
  final String selected;
  final ValueChanged<String>? select;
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
  });
  final Guide guide;
  final ImageProvider? photo;
  final Map<String, Offset> anchors;
  final bool online;
  @override
  State<MirrorResult> createState() => _MirrorResultState();
}

class _MirrorResultState extends State<MirrorResult> {
  String selected = '';
  void pick(String key) => setState(() => selected = key);
  @override
  Widget build(BuildContext context) {
    final guide = widget.guide;
    final regions = guide.regions;
    final current = regions.where((r) => r.zone == selected).firstOrNull;
    final points = <String, Offset>{
      for (final r in regions)
        if (widget.online && r.x != null && r.y != null)
          r.zone: Offset(r.x!, r.y!)
        else if (widget.anchors[r.zone] case final anchor?)
          r.zone: anchor,
    };
    final labels = {'': 'خلاصه', for (final r in regions) r.zone: r.label};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.photo case final photo?)
          _Portrait(
            photo: photo,
            points: points,
            selected: selected,
            select: pick,
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (regions.isNotEmpty) ...[
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: lilac,
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Wrap(
                      alignment: WrapAlignment.spaceEvenly,
                      children: [
                        for (final e in labels.entries)
                          Semantics(
                            selected: selected == e.key,
                            child: TextButton(
                              style: TextButton.styleFrom(
                                minimumSize: const Size(48, 44),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                foregroundColor: heading,
                                backgroundColor: selected == e.key
                                    ? card
                                    : Colors.transparent,
                              ),
                              onPressed: () => pick(e.key),
                              child: Text(e.value),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                gap,
              ],
              AnimatedSize(
                duration: motion(context),
                alignment: Alignment.topRight,
                child: SizedBox(
                  width: double.infinity,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        fa(current?.title ?? guide.summary),
                        style: sub.copyWith(color: heading, fontSize: 18),
                      ),
                      const SizedBox(height: 6),
                      Text(fa(current?.note ?? guide.why), style: hint),
                      if (current == null) ...[
                        const SizedBox(height: 8),
                        Text(
                          fa(guide.caution),
                          style: hint.copyWith(color: quiet),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              gap,
              FilledButton.icon(
                icon: const Icon(CupertinoIcons.sun_max),
                label: const Text('برنامه‌ی مراقبت'),
                onPressed: () => details(context, false),
              ),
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
