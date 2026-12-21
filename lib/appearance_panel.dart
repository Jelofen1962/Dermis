import 'package:flutter/material.dart';

import 'appearance.dart';
import 'regions.dart';

class AppearancePanel extends StatelessWidget {
  const AppearancePanel(this.values, this.selected, {super.key});

  final Map<Zone, Reading> values;
  final Zone? selected;

  String percent(double v) => '${(v * 100).toStringAsFixed(1)}%';
  String number(double v) => v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final left = values[Zone.left];
    final right = values[Zone.right];
    final mean = values.isEmpty
        ? 0.0
        : values.values.fold<double>(0, (v, r) => v + r.color.a) /
              values.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: 32),
        Text('Skin appearance', style: theme.headlineSmall),
        const SizedBox(height: 8),
        if (values.isEmpty)
          const Text(
            'Results withheld. Retake in soft, even light with a steady camera.',
          )
        else ...[
          Text('${values.length} of 5 regions have enough usable skin.'),
          if (left != null && right != null)
            Text(
              'Cheek color difference  ${number(distance(left.color, right.color))} ΔE76',
            ),
          if (unevenLight(values))
            const Text('Uneven lighting limits cheek color comparisons.'),
          const SizedBox(height: 8),
          const Text(
            'Lighting, makeup and camera settings affect these estimates. Compare regions within this photo only.',
          ),
          for (final zone in Zone.values)
            if (selected == null || selected == zone)
              region(zone, values[zone], mean),
          ExpansionTile(
            title: const Text('How to read these measurements'),
            tilePadding: EdgeInsets.zero,
            children: const [
              Text(
                'L* measures lightness. Higher a* means more red and higher b* more yellow. Redness is relative to the average of measured regions. Lower color spread and smaller cheek differences mean more similar colors.\n\n'
                'Tone variation measures local lightness differences after adjusting for lighting. Dark areas are locally darker pixels. These measures cannot identify pigmentation causes.\n\n'
                'Texture counts irregular patterns. Roughness is the average lightness change between neighboring pixels. Highlights and very dark pixels are excluded. Moderate shadows retain lower sampling support.\n\n'
                'Sample quality uses lighting, sharpness and usable area. It is a heuristic. These measurements do not diagnose skin conditions.',
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget region(Zone zone, Reading? r, double mean) {
    if (r == null) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(zone.label),
        subtitle: const Text('Insufficient usable skin'),
      );
    }
    final c = r.color;
    return ExpansionTile(
      key: ValueKey((zone, selected)),
      initiallyExpanded: selected == zone,
      tilePadding: EdgeInsets.zero,
      leading: CircleAvatar(radius: 8, backgroundColor: zone.color),
      title: Text(zone.label),
      subtitle: Text(
        '${percent(r.coverage)} usable parsed skin · ${r.strong ? "Good" : "Limited"} sample quality',
      ),
      children: [
        if (r.windowRatio != null)
          metric('Skin / geometric window', percent(r.windowRatio!)),
        if (r.coreRatio != null)
          metric('Skin / landmark core', percent(r.coreRatio!)),
        metric(
          'Color L* / a* / b*',
          '${number(c.l)} / ${number(c.a)} / ${number(c.b)}',
        ),
        metric('Relative redness', '${number(c.a - mean)} a*'),
        metric('Color spread', number(r.spread)),
        metric('Tone variation', '${number(r.variation)} L*'),
        metric('Darker areas', percent(r.dark)),
        metric('Irregular texture', percent(r.texture)),
        metric('Roughness', '${number(r.roughness)} L*'),
        metric('Possible shine', percent(r.shine)),
        metric('Possible shadow', percent(r.shadow)),
      ],
    );
  }

  Widget metric(String name, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Expanded(child: Text(name)),
        Flexible(child: Text(value, textAlign: TextAlign.end)),
      ],
    ),
  );
}
