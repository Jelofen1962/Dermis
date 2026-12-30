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
    this.ai = false,
    this.phase = 0,
  });
  final ImageProvider? photo;
  final String stage;
  final double? progress;
  final VoidCallback? cancel;
  final Widget? questions;
  final bool ai;
  final int phase;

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
  static const tips = [
    'برای مقایسه‌ی بهتر، هر بار در نور یکسان عکس بگیرید.',
    'مرطوب‌کننده را روی پوست کمی نم‌دار بزنید.',
    'هر بار فقط یک محصول تازه به روتینتان اضافه کنید.',
    'صورت را با ضربه‌های آرام حوله خشک کنید.',
  ];

  void syncMotion() {
    if (MediaQuery.disableAnimationsOf(context) ||
        widget.progress == 1 ||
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
    final value = widget.progress;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            children: [
              if (widget.photo case final photo?) ...[
                ScanPortrait(
                  photo: photo,
                  sweep: sweep,
                  complete: value == 1,
                  label: widget.ai ? 'راهنمای مراقبت' : 'اسکن هوشمند',
                ),
                gap,
              ] else
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 36),
                  child: Center(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: motion(context, 300),
                      curve: Curves.easeOutBack,
                      builder: (_, v, child) =>
                          Transform.scale(scale: .72 + .28 * v, child: child),
                      child: Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: card,
                          boxShadow: [
                            BoxShadow(
                              color: violet.withAlpha(64),
                              blurRadius: 28,
                              spreadRadius: 5,
                            ),
                          ],
                        ),
                        child: Image.asset(
                          'icon.png',
                          height: 62,
                          width: 62,
                          errorBuilder: (_, _, _) =>
                              Icon(CupertinoIcons.wand_stars, color: heading),
                        ),
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      liveRegion: true,
                      child: AnimatedSwitcher(
                        duration: motion(context, 210),
                        layoutBuilder: (child, _) =>
                            child ?? const SizedBox.shrink(),
                        child: Text(
                          widget.stage,
                          key: ValueKey(widget.stage),
                          style: titleStyle.copyWith(
                            color: heading,
                            fontSize: 19,
                          ),
                        ),
                      ),
                    ),
                    gap,
                    if (widget.ai)
                      Row(
                        children: [
                          for (final (i, label) in const [
                            'عکس',
                            'تفسیر',
                            'روتین',
                          ].indexed)
                            Expanded(
                              child: AnimatedContainer(
                                duration: motion(context, 230),
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 3,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: i == widget.phase ? lilac : card,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Column(
                                  children: [
                                    Icon(
                                      i < widget.phase
                                          ? CupertinoIcons.check_mark
                                          : i == 0
                                          ? CupertinoIcons.photo
                                          : i == 1
                                          ? CupertinoIcons.wand_stars
                                          : CupertinoIcons.calendar,
                                      color: i <= widget.phase
                                          ? heading
                                          : quiet,
                                      size: 18,
                                    ),
                                    Text(
                                      label,
                                      style: hint.copyWith(
                                        color: i <= widget.phase
                                            ? heading
                                            : quiet,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      )
                    else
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
                    if (widget.questions case final questions?) ...[
                      questions,
                      gap,
                    ],
                    TextButton(
                      style: TextButton.styleFrom(
                        backgroundColor: glass,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(22),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                      ),
                      onPressed: () =>
                          setState(() => tip = (tip + 1) % tips.length),
                      child: Row(
                        children: [
                          Icon(CupertinoIcons.wand_stars, color: heading),
                          const SizedBox(width: 12),
                          Expanded(
                            child: AnimatedSize(
                              duration: motion(context, 200),
                              alignment: AlignmentDirectional.centerStart,
                              child: AnimatedSwitcher(
                                duration: motion(context, 180),
                                layoutBuilder: (child, _) => Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: child,
                                ),
                                child: Text(
                                  tips[tip],
                                  key: ValueKey(tip),
                                  style: hint.copyWith(color: ink),
                                  textAlign: TextAlign.start,
                                ),
                              ),
                            ),
                          ),
                          const Icon(CupertinoIcons.chevron_left, size: 16),
                        ],
                      ),
                    ),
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

// Keep the scan decoration separate from the photo and result annotations.
class ScanPortrait extends StatelessWidget {
  const ScanPortrait({
    super.key,
    required this.photo,
    required this.label,
    this.sweep,
    this.complete = false,
  });
  final ImageProvider photo;
  final String label;
  final Animation<double>? sweep;
  final bool complete;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context) || complete;
    final radius = BorderRadius.circular(32);
    return LayoutBuilder(
      builder: (context, box) {
        final height = (MediaQuery.sizeOf(context).height * .43)
            .clamp(204.0, 428.0)
            .toDouble();
        final width = (box.maxWidth * MediaQuery.devicePixelRatioOf(context))
            .round()
            .clamp(480, 1440);
        return DecoratedBox(
          decoration: BoxDecoration(
            color: card,
            borderRadius: radius,
            boxShadow: lift,
          ),
          child: ClipRRect(
            key: const ValueKey('scanPortrait'),
            borderRadius: radius,
            child: SizedBox(
              height: height,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image(
                    image: ResizeImage.resizeIfNeeded(width, null, photo),
                    fit: BoxFit.cover,
                    alignment: const Alignment(0, -.22),
                    gaplessPlayback: true,
                    semanticLabel: 'عکس انتخابی',
                    errorBuilder: (_, _, _) => ColoredBox(
                      color: lilac,
                      child: Center(
                        child: Icon(
                          CupertinoIcons.photo,
                          color: heading,
                          size: 36,
                        ),
                      ),
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0, .25, .64, 1],
                        colors: [
                          Color(0x401b102a),
                          Colors.transparent,
                          Colors.transparent,
                          Color(0x991b102a),
                        ],
                      ),
                    ),
                  ),
                  RepaintBoundary(
                    child: CustomPaint(painter: _Sweep(sweep, still)),
                  ),
                  PositionedDirectional(
                    start: 16,
                    end: 16,
                    bottom: 14,
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xdf21182c),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              complete
                                  ? CupertinoIcons.check_mark
                                  : sweep == null
                                  ? CupertinoIcons.photo
                                  : CupertinoIcons.wand_stars,
                              color: violet,
                              size: 17,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                label,
                                style: sub.copyWith(
                                  color: Colors.white,
                                  fontSize: 13,
                                ),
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
        );
      },
    );
  }
}

class _Sweep extends CustomPainter {
  _Sweep(this.animation, this.still) : super(repaint: still ? null : animation);
  final Animation<double>? animation;
  final bool still;
  @override
  void paint(Canvas canvas, Size size) {
    final frame = Rect.fromLTRB(22, 22, size.width - 22, size.height - 66);
    if (frame.width < 60 || frame.height < 50) return;
    final brush = Paint()
      ..color = const Color(0xd9ffffff)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (final corner in [
      frame.topLeft,
      frame.topRight,
      frame.bottomLeft,
      frame.bottomRight,
    ]) {
      final dx = corner.dx < frame.center.dx ? 1.0 : -1.0;
      final dy = corner.dy < frame.center.dy ? 1.0 : -1.0;
      canvas.drawPath(
        Path()
          ..moveTo(corner.dx + dx * 22, corner.dy)
          ..lineTo(corner.dx + dx * 12, corner.dy)
          ..quadraticBezierTo(
            corner.dx,
            corner.dy,
            corner.dx,
            corner.dy + dy * 12,
          )
          ..lineTo(corner.dx, corner.dy + dy * 22),
        brush,
      );
    }
    if (still || animation == null) return;
    final t = Curves.easeInOutSine.transform(animation!.value);
    final y = frame.top + 16 + (frame.height - 32) * t;
    final beam = Rect.fromLTRB(frame.left + 6, y - 24, frame.right - 6, y + 24);
    canvas.drawRect(
      beam,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00e1c7ff), Color(0x66e1c7ff), Color(0x00e1c7ff)],
        ).createShader(beam),
    );
    canvas.drawLine(
      Offset(beam.left, y),
      Offset(beam.right, y),
      Paint()
        ..strokeWidth = 1.6
        ..shader = const LinearGradient(
          colors: [
            Color(0x00ffffff),
            Colors.white,
            Colors.white,
            Color(0x00ffffff),
          ],
        ).createShader(beam),
    );
    final glint = Offset(beam.left + beam.width * (.15 + .70 * t), y);
    canvas.drawCircle(glint, 8, Paint()..color = const Color(0x47ffffff));
    canvas.drawCircle(glint, 3, Paint()..color = Colors.white);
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
    this.guideId,
    this.onBack,
  });
  final Guide guide;
  final ImageProvider? photo;
  final Map<String, Offset> anchors;
  final bool online;
  final DateTime? date;
  final VoidCallback? onSmart, onLayers, onBack;
  final String? guideId;
  @override
  State<MirrorResult> createState() => _MirrorResultState();
}

class _MirrorResultState extends State<MirrorResult> {
  int index = 0;
  bool original = false;
  bool opening = false;
  bool applying = false;
  bool expanded = false;
  void change(int i) => setState(() {
    index = i;
    expanded = false;
  });
  Future<void> apply() async {
    if (applying) return;
    setState(() => applying = true);
    try {
      await Care.shared.install(widget.guideId!, widget.guide);
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('روتین به تقویم اضافه شد.')),
        );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ذخیره نشد. دوباره تلاش کنید.')),
        );
    } finally {
      if (mounted) setState(() => applying = false);
    }
  }

  void pick(String zone) {
    final n = widget.guide.regions.indexWhere((r) => r.zone == zone);
    change(n + 1);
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
        if (widget.onBack == null) Navigator.pop(context);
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
    Color tint(int i) => i == regions.length + 1
        ? sand
        : i == regions.length + 2
        ? lilac
        : card;
    Widget content(int i) {
      final period = i - regions.length - 1;
      final products = period == 2;
      final routine = period == 0 || period == 1;
      final note = i > 0 && i <= regions.length ? regions[i - 1] : null;
      final rows = <Widget>[
        if (products)
          for (final p in guide.products.values)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Bottle(p.kind),
              title: Text(fa(p.name), style: sub),
              subtitle: Text(fa(p.reason), style: hint),
              onTap: () => showStepDetails(
                context,
                guide.steps[(guide.data['routine'] as List).indexWhere(
                  (r) => r['product'] == p.id,
                )],
              ),
            )
        else if (routine)
          for (final step in guide.steps.where((s) => s.period == period))
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Bottle(step.kind),
              title: Text(fa(step.product), style: sub),
              subtitle: Text(clock(step.minute)),
              onTap: () => showStepDetails(context, step),
            )
        else if (note != null)
          Text(fa(note.note), style: hint.copyWith(fontSize: 16))
        else ...[
          Text(fa(guide.summary), style: sub.copyWith(fontSize: 18)),
          const SizedBox(height: 6),
          Text(fa(guide.why), style: hint),
          gap,
          Text(fa(guide.caution), style: hint.copyWith(color: quiet)),
        ],
      ];
      final open = i == index && expanded;
      return Column(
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
                size: 19,
                color: heading,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  note?.title ?? (i == 0 ? 'نگاهی به پوست شما' : labels[i]),
                  style: sub.copyWith(color: heading),
                ),
              ),
              Text(
                fa('${i + 1} از ${labels.length}'),
                style: hint.copyWith(color: quiet),
              ),
            ],
          ),
          gap,
          ...rows.take(
            open
                ? rows.length
                : products || routine
                ? 2
                : rows.length,
          ),
          if ((products || routine) && rows.length > 2)
            TextButton(
              onPressed: () => setState(() => expanded = !expanded),
              child: Text(
                open ? 'نمایش کمتر' : 'نمایش همه (${fa(rows.length)})',
              ),
            ),
        ],
      );
    }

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
            back: widget.onBack ?? () => Navigator.maybePop(context),
            modeLabel: widget.online ? 'آنلاین' : 'هوشمند',
            toggle: () => setState(() => original = !original),
            selectZone: (_) {},
            selectMetric: (_) {},
            portrait: _Portrait(
              photo: photo,
              points: original ? const {} : points,
              selected: selected,
              select: pick,
            ),
            controls: !canOpen
                ? null
                : Align(
                    alignment: AlignmentDirectional.topStart,
                    child: Material(
                      color: const Color(0xdf24202a),
                      borderRadius: BorderRadius.circular(19),
                      child: Tooltip(
                        message: widget.online
                            ? 'باز کردن لایه‌های هوشمند'
                            : 'دیدن لایه‌ها',
                        child: InkWell(
                          borderRadius: BorderRadius.circular(19),
                          onTap: widget.online ? unlock : widget.onLayers,
                          child: Container(
                            width: widget.online ? 78 : 48,
                            constraints: const BoxConstraints(minHeight: 48),
                            padding: const EdgeInsets.all(6),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.layers_outlined,
                                  color: Colors.white,
                                  size: 22,
                                ),
                                if (widget.online) ...[
                                  const SizedBox(height: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: violet,
                                      borderRadius: BorderRadius.circular(9),
                                    ),
                                    child: const FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.lock_rounded,
                                            size: 11,
                                            color: plum,
                                          ),
                                          Text(
                                            ' هوشمند',
                                            style: TextStyle(
                                              color: plum,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 42, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GuideDeck(
                index: index,
                count: labels.length,
                onChange: change,
                tint: tint(index),
                preview: content,
                colorAt: tint,
                labels: labels,
                child: content(index),
              ),
              if (widget.guideId case final id?)
                ListenableBuilder(
                  listenable: Care.shared,
                  builder: (_, _) => Care.shared.applied(id, guide)
                      ? Center(
                          child: Text(
                            'روتین فعلی تقویم',
                            style: sub.copyWith(color: heading),
                          ),
                        )
                      : FilledButton.icon(
                          onPressed: applying ? null : apply,
                          icon: const Icon(CupertinoIcons.calendar),
                          label: const Text('افزودن روتین به تقویم'),
                        ),
                ),
            ],
          ),
        ),
      ],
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
    this.preview,
    this.colorAt,
    this.labels,
  });
  final int index, count;
  final ValueChanged<int> onChange;
  final Widget child;
  final Color tint;
  final Widget Function(int)? preview;
  final Color Function(int)? colorAt;
  final List<String>? labels;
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

  ScrollPosition? position;
  bool allowed = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    position?.removeListener(scheduleVisibility);
    position = Scrollable.maybeOf(context)?.position;
    position?.addListener(scheduleVisibility);
    allowed =
        TickerMode.of(context) &&
        motion(context) != Duration.zero &&
        ModalRoute.isCurrentOf(context) != false;
    scheduleVisibility();
  }

  bool pendingVisibility = false;
  void scheduleVisibility() {
    if (pendingVisibility || interacted) return;
    pendingVisibility = true;
    // Scroll positions change before the viewport lays out its new children.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      pendingVisibility = false;
      if (mounted) checkVisibility();
    });
  }

  bool visible() {
    if (!mounted || !allowed || interacted) return false;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return false;
    final top = box.localToGlobal(Offset.zero).dy;
    final height = MediaQuery.sizeOf(context).height;
    return top < height - 125 && top + box.size.height > 125;
  }

  void checkVisibility() {
    if (!visible()) {
      hintTimer?.cancel();
      hintTimer = null;
      return;
    }
    hintTimer ??= Timer(const Duration(seconds: 5), () async {
      hintTimer = null;
      if (!visible()) return;
      interacted = true;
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
    position?.removeListener(scheduleVisibility);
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
    final previews = <int, Widget>{};
    return Column(
      children: [
        GestureDetector(
          key: const ValueKey('guideDeck'),
          behavior: HitTestBehavior.opaque,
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
            clipBehavior: Clip.none,
            duration: motion(context, 230),
            alignment: Alignment.topCenter,
            curve: Curves.easeOutCubic,
            child: AnimatedBuilder(
              animation: slide,
              child: Container(
                constraints: const BoxConstraints(minHeight: 236),
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: widget.tint,
                  borderRadius: radius,
                ),
                child: widget.child,
              ),
              builder: (_, front) {
                final shift = slide.value;
                final delta = shift < 0 ? -1 : 1;
                final amount = shift.abs();
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (final depth in [2, 1])
                      if (widget.preview != null)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: ExcludeSemantics(
                              child: Builder(
                                builder: (_) {
                                  final i =
                                      (widget.index + delta * depth) %
                                      widget.count;
                                  final distance = depth - amount;
                                  return Transform.translate(
                                    offset: Offset(0, -15 * distance),
                                    child: Transform.scale(
                                      alignment: Alignment.topCenter,
                                      scale: 1 - .065 * distance,
                                      child: ClipRRect(
                                        borderRadius: radius,
                                        child: ColoredBox(
                                          color: Color.lerp(
                                            widget.colorAt!(i),
                                            violet,
                                            .23 * distance,
                                          )!,
                                          child: OverflowBox(
                                            alignment: Alignment.topCenter,
                                            minHeight: 0,
                                            maxHeight: double.infinity,
                                            child: Padding(
                                              padding: const EdgeInsets.all(18),
                                              child: previews.putIfAbsent(
                                                i,
                                                () => RepaintBoundary(
                                                  child: widget.preview!(i),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                    FractionalTranslation(
                      translation: Offset(shift * 1.14, 0),
                      child: Transform.rotate(
                        angle: shift * .075,
                        alignment: Alignment.bottomCenter,
                        child: front,
                      ),
                    ),
                  ],
                );
              },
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
            if (widget.labels case final labels?)
              Flexible(
                child: PopupMenuButton<int>(
                  tooltip: 'فهرست راهنما',
                  onSelected: widget.onChange,
                  itemBuilder: (_) => [
                    for (final (i, label) in labels.indexed)
                      PopupMenuItem(value: i, child: Text(label)),
                  ],
                  child: Container(
                    alignment: Alignment.center,
                    constraints: const BoxConstraints(
                      minHeight: 48,
                      maxWidth: 154,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            labels[widget.index],
                            style: sub.copyWith(color: heading),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          CupertinoIcons.chevron_down,
                          size: 14,
                          color: heading,
                        ),
                      ],
                    ),
                  ),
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
