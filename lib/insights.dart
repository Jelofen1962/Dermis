part of 'main.dart';

class ScanFacts extends StatelessWidget {
  final Map<Zone, Reading> data;
  const ScanFacts(this.data, {super.key});
  @override
  Widget build(BuildContext context) {
    final items = data.values;
    int count(PatternKind k) =>
        items.expand((r) => r.marks).where((m) => m.kind == k).length;
    return panel([
      const Text('نشانه‌های قابل مشاهده', style: sub),
      gap,
      Wrap(
        spacing: 6,
        runSpacing: 10,
        alignment: WrapAlignment.spaceAround,
        children: [
          for (final pair in const [
            (PatternKind.fused, CupertinoIcons.scope, 'نقاط'),
            (PatternKind.red, CupertinoIcons.drop, 'قرمزی'),
            (PatternKind.pigment, CupertinoIcons.sun_max, 'رنگ'),
            (PatternKind.texture, CupertinoIcons.waveform, 'بافت'),
            (PatternKind.line, CupertinoIcons.wind, 'خطوط'),
          ])
            SizedBox(
              width: 54,
              child: Column(
                children: [
                  Icon(pair.$2, size: 21),
                  const SizedBox(height: 6),
                  Text(pair.$3, style: const TextStyle(fontSize: 12)),
                  Text(
                    items.any((r) => r.available(pair.$1))
                        ? fa(count(pair.$1))
                        : '—',
                    style: sub,
                  ),
                ],
              ),
            ),
        ],
      ),
    ], pad: 12);
  }
}

class Callouts extends StatelessWidget {
  final SkinMap map;
  final Map<Zone, Reading> data;
  final ValueChanged<Zone> select;
  const Callouts(this.map, this.data, this.select, {super.key});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) {
      final size = box.biggest;
      final scale = math.min(
        size.width / map.size.width,
        size.height / map.size.height,
      );
      final origin =
          size.center(Offset.zero) - map.size.center(Offset.zero) * scale;
      final positions = <Zone, (Offset, Offset)>{};
      final zones = [
        Zone.forehead,
        Zone.left,
        Zone.right,
        Zone.nose,
        Zone.chin,
      ].where((z) => data.containsKey(z) && map.paths.containsKey(z)).toList();
      if (size.height < 275 ||
          size.width < 300 ||
          MediaQuery.textScalerOf(context).scale(14) > 19)
        return const SizedBox.shrink();
      for (final (i, z) in zones.indexed) {
        final pt = origin + map.paths[z]!.getBounds().center * scale;
        final y = 96 + (size.height - 136) * (i + .5) / zones.length;
        positions[z] = (
          pt,
          Offset((z == Zone.left || z == Zone.chin) ? 92 : size.width - 92, y),
        );
      }
      return Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _Leaders(positions)),
            ),
          ),
          for (final e in positions.entries)
            Positioned(
              top: e.value.$2.dy - 22,
              left: e.value.$2.dx < size.width / 2 ? 8 : size.width - 94,
              width: 86,
              child: TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: ink.withAlpha(202),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  minimumSize: const Size(80, 44),
                ),
                onPressed: () => select(e.key),
                child: Text(
                  '${zonesFa[e.key.index]}\n${fa(data[e.key]!.combined.length)} نقطه',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11, height: 1.45),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _Leaders extends CustomPainter {
  final Map<Zone, (Offset, Offset)> positions;
  _Leaders(this.positions);
  @override
  void paint(Canvas c, Size size) {
    final p = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final (a, b) in positions.values) {
      c.drawLine(a, b, p);
      c.drawCircle(a, 6, p);
      c.drawCircle(a, 2, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_Leaders old) => old.positions != positions;
}
