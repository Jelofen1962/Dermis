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
        begin: Alignment(-.42, 1),
        end: Alignment(.42, -1),
        stops: [0, .49, 1],
        colors: [Color(0xfff3ecee), Color(0xfff6f4f6), Color(0xffeee9f5)],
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
    final rand = math.Random(42);
    final brush = Paint()
      ..strokeWidth = .8
      ..color = const Color(0x0e0e0d10);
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

class Ring extends StatelessWidget {
  final double value;
  final double size;
  const Ring(this.value, {this.size = 94, super.key});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: value),
    duration: motion(context, 300),
    curve: Curves.easeOut,
    builder: (_, v, child) => SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _Arc(v),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: FittedBox(
              child: Text('${fa((v * 100).round())}٪', style: titleStyle),
            ),
          ),
        ),
      ),
    ),
  );
}

class _Arc extends CustomPainter {
  final double value;
  _Arc(this.value);
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xffeae7ee);
    final r = (Offset.zero & s).deflate(5);
    c.drawOval(
      r,
      p
        ..color = ink.withAlpha(22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    c.drawOval(
      r,
      p
        ..maskFilter = null
        ..color = const Color(0xffeae7ee),
    );
    if (value > 0)
      c.drawArc(
        r,
        -math.pi / 2,
        -2 * math.pi * value,
        false,
        p
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xffc8b7ee), Color(0xff967cbe)],
          ).createShader(r),
      );
  }

  @override
  bool shouldRepaint(_Arc old) => old.value != value;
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
  void paint(Canvas c, Size s) {
    final p = Paint();
    void rect(double x, double y, double w, double h, double r, Color color) {
      c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
        p
          ..color = color
          ..shader = w < 6 || h < 5
              ? null
              : LinearGradient(
                  colors: [
                    Color.lerp(color, ink, .18)!,
                    Color.lerp(color, Colors.white, .45)!,
                    color,
                    Color.lerp(color, ink, .32)!,
                  ],
                  stops: const [0, .28, .6, 1],
                ).createShader(Rect.fromLTWH(x, y, w, h)),
      );
    }

    final jar = kind == 'cream';
    final tone = switch (kind) {
      'spf' => const Color(0xffecdbbe),
      'serum' => const Color(0xffc9b4df),
      'cleanser' => const Color(0xffddd9df),
      _ => const Color(0xfff3eff9),
    };
    c.drawOval(const Rect.fromLTWH(4, 58, 40, 6), p..color = ink.withAlpha(18));
    if (jar) {
      rect(3, 31, 42, 29, 9, tone);
      rect(3, 25, 42, 10, 4, ink);
    } else {
      rect(17, 10, 14, 12, 3, ink);
      if (kind == 'serum') rect(20, 2, 8, 11, 4, ink);
      if (kind == 'cleanser') {
        rect(21, 5, 6, 9, 1, ink);
        rect(13, 3, 16, 4, 2, ink);
      }
      rect(10, 18, 28, 42, 7, tone);
      rect(13, 22, 3, 30, 2, Colors.white60);
    }
    rect(16, 40, 16, 2, 1, ink);
    rect(19, 44, 10, 1, 1, quiet);
  }

  @override
  bool shouldRepaint(_BottlePaint old) => old.kind != kind;
}

IconData careIcon(String kind) => switch (kind) {
  'cleanser' => CupertinoIcons.drop,
  'serum' => CupertinoIcons.eyedropper,
  'cream' => CupertinoIcons.circle,
  'spf' => CupertinoIcons.sun_max,
  _ => CupertinoIcons.moon,
};
