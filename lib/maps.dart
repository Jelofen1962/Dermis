import 'care.dart' show fa;
import 'labels.dart';
import 'dart:typed_data';
import 'dart:async';
import 'package:flutter/foundation.dart' show compute;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'appearance.dart';
import 'grid.dart';
import 'regions.dart';

enum HeatLayer {
  red('Redness', 'Local red contrast', 'a*', -8, 8),
  tone('Tone variation', 'Local lightness variation', 'L*', 0, 12),
  texture('Texture', 'Neighbor contrast', 'L*', 0, 10),
  shine('Shine', 'Brightness above face median', 'L*', 0, 25),
  support('Reliability', 'Sampling support', '%', 0, 100);

  const HeatLayer(this.label, this.title, this.unit, this.low, this.high);
  final String label;
  final String title;
  final String unit;
  final int low;
  final int high;

  double? value(Pixel p) => switch (this) {
    red => p.redness,
    tone => p.tone,
    texture => p.texture,
    shine => p.shine,
    support => 100 * p.support,
  };

  static const colors = [
    Color(0xff342680),
    Color(0xff148c99),
    Color(0xffffd648),
  ];

  Color color(double value) {
    final t = ((value - low) / (high - low)).clamp(0.0, 1.0);
    if (t <= .5) return Color.lerp(colors[0], colors[1], 2 * t)!;
    return Color.lerp(colors[1], colors[2], 2 * t - 1)!;
  }
}

enum Group {
  all('All measured skin'),
  t('T-zone'),
  u('U-zone');

  const Group(this.label);
  final String label;

  bool includes(Area area) {
    final central = switch (area) {
      Area.upper ||
      Area.central ||
      Area.bridge ||
      Area.tip ||
      Area.noseSide => true,
      _ => false,
    };
    return this == all || (this == t) == central;
  }
}

class HeatField {
  HeatField(
    SkinMap map,
    Map<Zone, Reading> readings,
    HeatLayer layer,
    Enum region,
  ) {
    for (final reading in readings.values) {
      for (final pixel in reading.pixels) {
        final area = map.partAt(pixel.index);
        if (area == null) continue;
        if (region is Group ? !region.includes(area) : region != area) continue;
        total++;
        final v = layer.value(pixel);
        if (v == null) continue;
        values[pixel.index] = v;
        sum += v;
      }
    }
  }

  final values = <int, double>{};
  int total = 0;
  double sum = 0;

  double? get mean => values.length < 20 ? null : sum / values.length;
}

// Construct once in the measurement worker. Each subsequent request copies
// only the indices and one compact channel, never the Reading object graph.
class HeatSamples {
  final Uint32List cells;
  final List<Float64List> channels;
  HeatSamples._(this.cells, this.channels);
  factory HeatSamples(Uint8List parts, Map<Zone, Reading> readings) {
    final n = readings.values.fold<int>(0, (n, r) => n + r.pixels.length);
    final cells = Uint32List(n);
    final channels = List.generate(
      HeatLayer.values.length,
      (_) => Float64List(n),
    );
    var i = 0;
    for (final r in readings.values) {
      for (final p in r.pixels) {
        cells[i] = parts[p.index] * gridCells + p.index;
        for (final layer in HeatLayer.values) {
          channels[layer.index][i] = layer.value(p) ?? double.nan;
        }
        i++;
      }
    }
    return HeatSamples._(cells, channels);
  }
  HeatRequest request(HeatLayer layer, Enum region) =>
      (cells, channels[layer.index], layer, region);
}

typedef HeatRequest = (Uint32List, Float64List, HeatLayer, Enum);
typedef HeatResult = ({Uint8List rgba, int count, int total, double? mean});

HeatResult colorize(HeatRequest request) {
  final (cells, values, layer, region) = request;
  final bytes = Uint8List(gridCells * 4);
  var count = 0, total = 0;
  double sum = 0;
  for (int i = 0; i < cells.length; i++) {
    final code = cells[i] ~/ gridCells;
    if (code == 0) continue;
    final area = Area.values[code - 1];
    if (region is Group ? !region.includes(area) : region != area) continue;
    total++;
    final v = values[i];
    if (v.isNaN) continue;
    sum += v;
    count++;
    final offset = (cells[i] % gridCells) * 4;
    final color = layer.color(v).toARGB32();
    bytes[offset] = color >> 16;
    bytes[offset + 1] = color >> 8;
    bytes[offset + 2] = color;
    bytes[offset + 3] = 255;
  }
  return (
    rgba: bytes,
    count: count,
    total: total,
    mean: count < 20 ? null : sum / count,
  );
}

class MapViewer extends StatefulWidget {
  const MapViewer(
    this.photo,
    this.map,
    this.readings, {
    this.samples,
    super.key,
  });

  final HeatSamples? samples;
  final Uint8List photo;
  final SkinMap map;
  final Map<Zone, Reading> readings;

  @override
  State<MapViewer> createState() => _MapViewerState();
}

class _MapViewerState extends State<MapViewer> {
  final transform = TransformationController();
  HeatLayer layer = HeatLayer.red;
  Enum region = Group.all;
  double opacity = .7;
  double split = 0;
  bool original = false;
  ui.Image? image;
  late final samples =
      widget.samples ?? HeatSamples(widget.map.parts, widget.readings);
  double? mean;
  int count = 0, total = 0, generation = 0;
  bool loading = false, failed = false;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  void refresh() {
    generation++;
    image?.dispose();
    image = null;
    mean = null;
    failed = false;
    if (!loading) render();
  }

  // Coalesce rapid taps and ignore stale results after navigation.
  Future<void> render() async {
    loading = true;
    final id = generation;
    try {
      final result = await compute(colorize, samples.request(layer, region));
      if (!mounted || generation != id) return;
      ui.Image? next;
      if (result.mean != null) {
        final ready = Completer<ui.Image>();
        ui.decodeImageFromPixels(
          result.rgba,
          grid,
          grid,
          ui.PixelFormat.rgba8888,
          ready.complete,
        );
        next = await ready.future;
      }
      if (!mounted || generation != id) {
        next?.dispose();
        return;
      }
      image = next;
      count = result.count;
      total = result.total;
      mean = result.mean;
    } catch (_) {
      failed = true;
    } finally {
      loading = false;
      if (mounted) {
        if (generation != id) {
          failed = false;
          render();
        } else {
          setState(() {});
        }
      }
    }
  }

  void select(Enum choice) {
    setState(() {
      if (choice is HeatLayer) {
        layer = choice;
      } else {
        region = choice;
      }
      original = false;
      refresh();
    });
  }

  @override
  void dispose() {
    transform.dispose();
    image?.dispose();
    super.dispose();
  }

  Widget portrait() => InteractiveViewer(
    transformationController: transform,
    maxScale: 6,
    child: Center(
      child: AspectRatio(
        aspectRatio: widget.map.size.aspectRatio,
        child: LayoutBuilder(
          builder: (context, box) => GestureDetector(
            onTapUp: (details) {
              final offset = details.localPosition;
              final x = (grid * offset.dx / box.maxWidth).floor();
              final y = (grid * offset.dy / box.maxHeight).floor();
              if (x < 0 || y < 0 || x >= grid || y >= grid) return;
              final area = widget.map.partAt(y * grid + x);
              if (area != null) select(area == region ? Group.all : area);
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.memory(widget.photo, fit: BoxFit.fill, cacheWidth: 2048),
                if (!original && image != null) ...[
                  ClipRect(
                    clipper: _Reveal(split),
                    child: Opacity(
                      opacity: opacity,
                      child: RawImage(
                        image: image,
                        fit: BoxFit.fill,
                        filterQuality: FilterQuality.none,
                      ),
                    ),
                  ),
                  if (split > 0 && split < 1)
                    Positioned(
                      left: box.maxWidth * split,
                      top: 0,
                      bottom: 0,
                      width: 2,
                      child: const ColoredBox(color: Colors.white),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget control(String name, double value, ValueChanged<double> onChange) =>
      Row(
        children: [
          SizedBox(width: 84, child: Text(name)),
          Expanded(
            child: Semantics(
              label: name,
              child: Slider(value: value, onChanged: onChange),
            ),
          ),
          Text(fa('${(100 * value).round()}%')),
        ],
      );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('نقشه‌های پوست'),
      actions: [
        IconButton(
          tooltip: 'بازنشانی بزرگ‌نمایی',
          icon: const Icon(Icons.fit_screen),
          onPressed: () => transform.value = Matrix4.identity(),
        ),
        IconButton(
          tooltip: original ? 'نمایش بررسی' : 'نمایش عکس اصلی',
          icon: Icon(original ? Icons.layers : Icons.image_outlined),
          onPressed: () => setState(() => original = !original),
        ),
      ],
    ),
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            flex: 6,
            child: ColoredBox(
              color: Colors.transparent,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(34),
                child: portrait(),
              ),
            ),
          ),
          Expanded(
            flex: 5,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: DropdownButton<HeatLayer>(
                        underline: const SizedBox.shrink(),
                        isExpanded: true,
                        value: layer,
                        items: [
                          for (final item in HeatLayer.values)
                            DropdownMenuItem(
                              value: item,
                              child: Text(labelFa(item.label)),
                            ),
                        ],
                        onChanged: (v) => select(v!),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButton<Enum>(
                        underline: const SizedBox.shrink(),
                        isExpanded: true,
                        value: region,
                        items: [
                          for (final item in Group.values)
                            DropdownMenuItem(
                              value: item,
                              child: Text(labelFa(item.label)),
                            ),
                          for (final item in Area.values)
                            DropdownMenuItem(
                              value: item,
                              child: Text(labelFa(item.label)),
                            ),
                        ],
                        onChanged: (v) => select(v!),
                      ),
                    ),
                  ],
                ),
                if (original)
                  const Text('عکس اصلی')
                else if (loading)
                  const Text('در حال آماده‌سازی نقشه…')
                else if (failed)
                  TextButton(
                    onPressed: () => setState(refresh),
                    child: const Text('تلاش دوباره'),
                  )
                else if (mean == null)
                  const Text('ناحیه‌ی واضح‌تری انتخاب کنید.'),
                if (!original && mean != null) ...[
                  Text(
                    fa(
                      '${labelFa(layer.label)} • میانگین ${mean!.toStringAsFixed(1)} ${layer.unit}',
                    ),
                  ),
                  Text(fa('${count} از ${total} پیکسل بررسی شد')),
                  const SizedBox(height: 8),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: AlignmentDirectional.centerStart,
                        end: AlignmentDirectional.centerEnd,
                        colors: HeatLayer.colors,
                      ),
                    ),
                    child: SizedBox(height: 10),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(fa('${layer.low} ${layer.unit}')),
                      Text(fa('${layer.high}+ ${layer.unit}')),
                    ],
                  ),
                  control(
                    'شدت رنگ',
                    opacity,
                    (v) => setState(() => opacity = v),
                  ),
                  control('مقایسه', split, (v) => setState(() => split = v)),
                ],
                const Text(
                  'برای بزرگ‌نمایی از دو انگشت استفاده کنید. با لمس هر بخش، نقشه‌ی آن ناحیه را ببینید.',
                ),
                const SizedBox(height: 8),
                const Text(
                  'زرد یعنی مقدار بیشتر. بخش‌های شفاف بررسی نشدن. نور و وضوح روی نتیجه اثر می‌ذارن. درخشش به‌تنهایی نشانه‌ی چربی نیست.',
                ),
                const SizedBox(height: 8),
                const Text('مرزها تقریبی‌ان و راست و چپ مطابق عکسه.'),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _Reveal extends CustomClipper<Rect> {
  const _Reveal(this.split);
  final double split;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(size.width * split, 0, size.width, size.height);

  @override
  bool shouldReclip(_Reveal oldClipper) => oldClipper.split != split;
}
