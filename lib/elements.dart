import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'care.dart';
import 'advice.dart';

Duration motion(BuildContext context, [int ms = 240]) =>
    Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : ms);

// Rasterize fixed artwork once per size and pixel density.
class Baked extends StatefulWidget {
  const Baked(
    this.painter, {
    super.key,
    this.tint,
    this.maskSide,
    this.cache,
    this.cacheKey,
  });
  final Map<Object, ui.Image>? cache;
  final Object? cacheKey;
  final Color? tint;
  final int? maskSide;
  final CustomPainter painter;

  @override
  State<Baked> createState() => _BakedState();
}

final artCache = <Object, ui.Image>{};

class _BakedState extends State<Baked> {
  ui.Image? image;
  Size? size;
  double? ratio;

  @override
  void didUpdateWidget(Baked oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget.painter;
    if (oldWidget.cacheKey != widget.cacheKey ||
        oldWidget.cache != widget.cache ||
        oldWidget.maskSide != widget.maskSide ||
        old.runtimeType != widget.painter.runtimeType ||
        widget.painter.shouldRepaint(old))
      size = null;
  }

  @override
  void dispose() {
    image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (_, constraints) {
        final next = constraints.biggest;
        if (next.isEmpty) return const SizedBox.shrink();
        if (size != next || ratio != dpr) {
          // Mask paths have a fixed raster size. Art also depends on layout.
          final key = widget.cacheKey is ui.Path || widget.cacheKey == null
              ? widget.cacheKey
              : (widget.cacheKey, next, dpr);
          var raster = key == null ? null : widget.cache?[key]?.clone();
          if (raster == null) {
            final recorder = ui.PictureRecorder();
            final width = widget.maskSide ?? (next.width * dpr).ceil();
            final height = widget.maskSide ?? (next.height * dpr).ceil();
            final canvas = Canvas(recorder)
              ..scale(width / next.width, height / next.height);
            widget.painter.paint(canvas, next);
            final picture = recorder.endRecording();
            try {
              raster = picture.toImageSync(width, height);
              final cache = widget.cache;
              if (key != null && cache != null) {
                if (cache.length >= 24) {
                  for (final old in cache.values) {
                    old.dispose();
                  }
                  cache.clear();
                }
                cache[key] = raster.clone();
              }
            } finally {
              picture.dispose();
            }
          }
          image?.dispose();
          image = raster;
          size = next;
          ratio = dpr;
        }
        return RawImage(
          image: image,
          fit: BoxFit.fill,
          color: widget.tint,
          colorBlendMode: BlendMode.srcIn,
        );
      },
    );
  }
}

class CanvasPage extends StatefulWidget {
  const CanvasPage(this.child, {super.key});
  final Widget child;
  @override
  State<CanvasPage> createState() => _CanvasPageState();
}

class _CanvasPageState extends State<CanvasPage> {
  final clock = Stopwatch()..start();
  late final Timer timer;

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 6), (_) => setState(() {}));
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  // -5 to +5 degrees in ten minutes, then ten minutes back.
  Color shifted(Color color) {
    final t = (clock.elapsed.inSeconds % 1200) / 600;
    final degrees = -5 + 10 * (t <= 1 ? t : 2 - t);
    final hsl = HSLColor.fromColor(color);
    return hsl.withHue((hsl.hue + degrees) % 360).toColor();
  }

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: paper,
      gradient: LinearGradient(
        begin: const Alignment(-1, -1),
        end: const Alignment(1, 1),
        stops: const [0, .84],
        colors: [
          shifted(night ? const Color(0xff241e30) : const Color(0xffe4dcf1)),
          shifted(night ? const Color(0xff121116) : const Color(0xfff7f2f3)),
        ],
      ),
    ),
    child: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700),
        child: RepaintBoundary(child: widget.child),
      ),
    ),
  );
}

class Questions extends StatefulWidget {
  final Map<int, String> answers;
  final VoidCallback? onChange;
  const Questions(this.answers, {this.onChange, super.key});
  @override
  State<Questions> createState() => _QuestionsState();
}

class _QuestionsState extends State<Questions> {
  final resume = Care.shared.resume;
  int? index;
  bool waiting = false, error = false;
  @override
  void initState() {
    super.initState();
    next();
  }

  Future<void> next([String? answer]) async {
    if (waiting) return;
    if (answer != null && index != null) {
      widget.answers[index!] = answer;
      widget.onChange?.call();
    }
    setState(() {
      waiting = true;
      error = false;
    });
    try {
      final id = await resume.draw();
      if (mounted)
        setState(() {
          index = id;
          waiting = false;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          waiting = false;
          error = true;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final i = index;
    return panel([
      Row(
        children: [
          const Expanded(child: Text('شناخت بهتر پوست شما', style: sub)),
          Text(
            '${fa(resume.position)} از ${fa(questions.length)}',
            style: hint,
          ),
        ],
      ),
      const Text('پاسخ به این پرسش‌ها اختیاری است.', style: hint),
      if (error)
        TextButton(onPressed: next, child: const Text('ذخیره نشد. تلاش دوباره'))
      else if (i != null)
        AnimatedSize(
          duration: motion(context),
          alignment: Alignment.topCenter,
          child: Column(
            key: ValueKey(i),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              gap,
              Text(questions.keys.elementAt(i)),
              Wrap(
                spacing: 6,
                children: [
                  for (final a in questions.values.elementAt(i))
                    ChoiceChip(
                      label: Text(a),
                      selected: false,
                      onSelected: waiting ? null : (_) => next(a),
                    ),
                ],
              ),
              TextButton(
                onPressed: waiting ? null : next,
                child: const Text('پرسش بعدی'),
              ),
            ],
          ),
        ),
      if (widget.answers.isNotEmpty)
        ExpansionTile(
          title: Text('مرور پاسخ‌ها (${fa(widget.answers.length)})'),
          tilePadding: EdgeInsets.zero,
          children: [
            for (final e in widget.answers.entries)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(questions.keys.elementAt(e.key)),
                subtitle: Text(e.value),
                trailing: IconButton(
                  tooltip: 'حذف پاسخ',
                  icon: const Icon(CupertinoIcons.xmark_circle),
                  onPressed: () {
                    setState(() => widget.answers.remove(e.key));
                    widget.onChange?.call();
                  },
                ),
              ),
          ],
        ),
    ]);
  }
}

// Use independent offsets per destination, including after a process restart.
class ResumeScroll extends StatefulWidget {
  final String name;
  final Widget child;
  const ResumeScroll(this.name, this.child, {super.key});
  @override
  State<ResumeScroll> createState() => _ResumeScrollState();
}

class _ResumeScrollState extends State<ResumeScroll> {
  final resume = Care.shared.resume;
  late final controller = ScrollController(
    initialScrollOffset: resume.offsets[widget.name] ?? 0,
    keepScrollOffset: false,
  );
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollEndNotification>(
        onNotification: (n) {
          if (n.depth == 0 && n.metrics.axis == Axis.vertical) {
            resume.offsets[widget.name] = n.metrics.pixels.clamp(
              0.0,
              n.metrics.maxScrollExtent,
            );
            resume.checkpoint();
          }
          return false;
        },
        child: PrimaryScrollController(
          controller: controller,
          child: widget.child,
        ),
      );
}

class Orbit extends StatefulWidget {
  const Orbit({super.key});
  @override
  State<Orbit> createState() => _OrbitState();
}

class _OrbitState extends State<Orbit> with SingleTickerProviderStateMixin {
  late final AnimationController pulse = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 5),
  );
  Timer? timer;
  int tip = 0;
  static const tips = [
    'نور ملایم کنار پنجره کمک می‌کند تغییرات را بهتر ببینید.',
    'برای مقایسه، هر بار از یک زاویه عکس بگیرید.',
    'محصول جدید را ابتدا روی بخش کوچکی از پوست امتحان کنید.',
    'برای خشک کردن صورت، حوله را به‌آرامی روی پوست بگذارید.',
  ];
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    timer?.cancel();
    if (MediaQuery.disableAnimationsOf(context)) {
      pulse.stop();
      return;
    }
    pulse.repeat();
    timer = Timer.periodic(const Duration(seconds: 5), (_) => next());
  }

  void next() => setState(() => tip = (tip + 1) % tips.length);
  @override
  void dispose() {
    timer?.cancel();
    pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: next,
    child: Column(
      children: [
        RepaintBoundary(
          child: AnimatedBuilder(
            animation: pulse,
            builder: (_, c) => SizedBox.square(
              dimension: 96,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  for (int i = 0; i < 3; i++)
                    Transform.rotate(
                      angle: math.pi * (pulse.value * 2 + i / 3),
                      child: Container(
                        height: 54,
                        width: 90,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(50),
                          color: violet.withAlpha(76),
                        ),
                      ),
                    ),
                  const Icon(CupertinoIcons.wand_stars, size: 27),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        AnimatedSwitcher(
          duration: motion(context),
          child: Text(
            tips[tip],
            key: ValueKey(tip),
            style: hint,
            textAlign: TextAlign.center,
          ),
        ),
        const Text('نکته‌ی بعدی'),
      ],
    ),
  );
}

// Render product types locally. Model responses never control external URLs.
class Bottle extends StatelessWidget {
  final String kind;
  const Bottle(this.kind, {super.key});
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 48,
    height: 68,
    child: Baked(_BottlePaint(kind), cache: artCache, cacheKey: kind),
  );
}

class _BottlePaint extends CustomPainter {
  final String kind;
  _BottlePaint(this.kind);
  @override
  void paint(Canvas c, Size size) {
    drawProduct(c, size.center(const Offset(0, 5)), kind, 12);
  }

  @override
  bool shouldRepaint(_BottlePaint old) => kind != old.kind;
}

// Product dimensions are in em, shared by the 12 px thumbnails and the stage.
void drawProduct(
  Canvas canvas,
  Offset center,
  String kind,
  double em, {
  double angle = 0,
}) {
  final jar = kind == 'cream', sun = kind == 'spf', serum = kind == 'serum';
  final w = jar ? 3.0 : 2.0,
      h = jar
          ? 1.7
          : serum
          ? 2.5
          : 3.3;
  final (tint, shade) = switch (kind) {
    'cream' => (const Color(0xfff6f2fa), const Color(0xffb9a9c9)),
    'spf' => (const Color(0xfff8e8cd), const Color(0xffc7aa8a)),
    'cleanser' => (const Color(0xfff6f3f1), const Color(0xffbcb2ba)),
    _ => (const Color(0xffddd4ee), const Color(0xff9c89b4)),
  };
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.rotate(angle);
  canvas.scale(em);
  canvas.translate(-w / 2, -h / 2);
  void shape(Rect rect, double top, double bottom, Gradient gradient) {
    final r = RRect.fromRectAndCorners(
      rect,
      topLeft: Radius.circular(top),
      topRight: Radius.circular(top),
      bottomLeft: Radius.circular(bottom),
      bottomRight: Radius.circular(bottom),
    );
    canvas.drawRRect(
      r.shift(const Offset(0, .12)),
      Paint()
        ..color = const Color(0x222d1b3c)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, .09),
    );
    canvas.drawRRect(r, Paint()..shader = gradient.createShader(rect));
  }

  shape(
    Rect.fromLTWH(0, 0, w, h),
    sun ? 0.1 : .45,
    sun ? 0.4 : .3,
    LinearGradient(
      colors: [shade, tint, Colors.white, tint, shade],
      stops: const [0, .13, .27, .52, .98],
    ),
  );
  final inset = jar
      ? 0.0
      : sun
      ? 0.1
      : .18;
  final cap = jar
      ? 0.62
      : sun
      ? 0.6
      : serum
      ? 1.2
      : .96;
  shape(
    Rect.fromLTWH(
      w * inset,
      sun ? h * .92 : h * .04 - cap,
      w * (1 - 2 * inset),
      cap,
    ),
    serum ? 1 : .16,
    .08,
    const LinearGradient(
      colors: [
        Color(0xff2c2633),
        Color(0xff726879),
        Color(0xff393240),
        Color(0xff241e2b),
      ],
      stops: [0, .3, .72, 1],
    ),
  );
  if (!jar)
    canvas.drawCircle(
      Offset(w * .5, h * .28 + w * .08),
      w * .08,
      Paint()..color = const Color(0xff65566d),
    );
  for (int i = 0; i < 2; i++)
    canvas.drawRect(
      Rect.fromLTWH(w * .25, h * .52 + i * .28, w * .5, .15),
      Paint()..color = Color(i == 0 ? 0xff574963 : 0x8065566d),
    );
  canvas.restore();
}

class ProductStage extends CustomPainter {
  const ProductStage(this.small);
  final bool small;
  @override
  void paint(Canvas c, Size size) {
    final sx = size.width / 358, sy = size.height / (small ? 120 : 240);
    c.save();
    c.scale(sx, sy);
    final bounds = Rect.fromLTWH(0, 0, 358, small ? 120 : 240);
    c.drawRect(
      bounds,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment(-.6, -1),
          end: Alignment(.6, 1),
          colors: [Color(0xffe1d3ef), Color(0xffeee7f7), Color(0xffcfbfdf)],
          stops: [0, .62, 1],
        ).createShader(bounds),
    );
    c.drawRect(
      bounds,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(86, bounds.height * .45),
          145,
          const [Color(0xfffff9f6), Color(0x00fff9f6)],
        ),
    );
    if (small) {
      c.translate(0, 120);
      c.scale(.59);
      c.translate(0, -236);
    }
    const base = Rect.fromLTWH(-41, 160, 220, 60);
    c.drawOval(
      base.shift(const Offset(0, 25)),
      Paint()
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12)
        ..color = const Color(0x3663516a),
    );
    c.drawOval(
      base.shift(const Offset(0, 12)),
      Paint()..color = const Color(0xffd2c2df),
    );
    c.drawOval(
      base,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xffcfc0de), Color(0xfffffbff)],
        ).createShader(base),
    );
    c.drawOval(
      const Rect.fromLTWH(-42, 177, 220, 26),
      Paint()
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8)
        ..color = const Color(0x61715687),
    );
    drawProduct(c, const Offset(60, 109), 'spf', 35, angle: -math.pi / 18);
    drawProduct(c, const Offset(118, 146), 'serum', 32, angle: math.pi / 22.5);
    drawProduct(c, const Offset(80, 182), 'cream', 27);
    c.restore();
  }

  @override
  bool shouldRepaint(ProductStage old) => small != old.small;
}
