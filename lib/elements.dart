import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'care.dart';
import 'advice.dart';

Duration motion(BuildContext context, [int ms = 240]) =>
    Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : ms);

class CanvasPage extends StatelessWidget {
  const CanvasPage(this.child, {super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: paper,
      gradient: LinearGradient(
        begin: Alignment(-1, -1),
        end: Alignment(1, 1),
        stops: [0, .84],
        colors: [Color(0xffe4dcf1), Color(0xfff7f2f3)],
      ),
    ),
    child: Stack(
      fit: StackFit.expand,
      children: [
        const RepaintBoundary(child: CustomPaint(painter: _Grain())),
        Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: child,
          ),
        ),
      ],
    ),
  );
}

class _Grain extends CustomPainter {
  const _Grain();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width, size.height);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 1, 1),
      Paint()
        ..shader = ui.Gradient.radial(const Offset(.25, .2), .34, const [
          Color(0xfffaf7fd),
          Color(0x00faf7fd),
        ]),
    );
    canvas.restore();
    final rand = math.Random(42);
    final brush = Paint()
      ..strokeWidth = .8
      ..color = const Color(0x060e0d10);
    canvas.drawPoints(
      ui.PointMode.points,
      List.generate(
        math.min(30000, (size.width * size.height / 14).round()),
        (_) => Offset(
          rand.nextDouble() * size.width,
          rand.nextDouble() * size.height,
        ),
      ),
      brush,
    );
  }

  @override
  bool shouldRepaint(_Grain old) => false;
}

class Questions extends StatefulWidget {
  final Map<int, String> answers;
  const Questions(this.answers, {super.key});
  @override
  State<Questions> createState() => _QuestionsState();
}

class _QuestionsState extends State<Questions> {
  int index = 0;
  @override
  Widget build(BuildContext context) {
    final q = questions.keys.elementAt(index);
    return panel([
      Row(
        children: [
          Expanded(child: Text('چند سؤال اختیاری', style: sub)),
          Text('${fa(index + 1)} از ${fa(questions.length)}', style: hint),
        ],
      ),
      gap,
      AnimatedSize(
        duration: motion(context),
        alignment: Alignment.topCenter,
        child: AnimatedSwitcher(
          duration: motion(context),
          child: Column(
            key: ValueKey(index),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(q),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: [
                  for (final a in questions[q]!)
                    ChoiceChip(
                      label: Text(a),
                      selected: widget.answers[index] == a,
                      onSelected: (on) => setState(() {
                        if (on) {
                          widget.answers[index] = a;
                          if (index < questions.length - 1) index++;
                        } else {
                          widget.answers.remove(index);
                        }
                      }),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          TextButton(
            onPressed: index == 0 ? null : () => setState(() => index--),
            child: const Text('قبلی'),
          ),
          if (index < questions.length - 1)
            TextButton(
              onPressed: () => setState(() => index++),
              child: const Text('بعدی'),
            )
          else
            Text('پاسخ‌ها قابل ویرایشن', style: hint),
        ],
      ),
    ]);
  }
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
    'نور یکدست کنار پنجره بهت کمک می‌کنه تغییرها رو بهتر ببینی.',
    'برای مقایسه، هر بار از یک زاویه عکس بگیر.',
    'قبل از شروع محصول تازه، اول روی بخش کوچکی از پوست امتحانش کن.',
    'برای خشک کردن صورت، حوله رو به‌آرومی روی پوست بذار.',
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
    child: CustomPaint(painter: _BottlePaint(kind)),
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
