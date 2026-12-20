import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'regions.dart';

void main() => runApp(const Dermis());

String guidance(List<double> face, [List<double> quality = const []]) {
  if (face.isEmpty) return 'No face found. Try a brighter photo.';
  if (face.length > 4) return 'Choose a photo with just one person.';
  final [x, y, w, h] = face;
  if (w > .83 || h > .86) return 'Step back a little.';
  if (x < .03 ||
      y < .03 ||
      x + w > .97 ||
      y + h > .97 ||
      (x + w / 2 - .5).abs() > .13 ||
      (y + h / 2 - .5).abs() > .16) {
    return 'Move your face toward the center.';
  }
  if (h < .34) return 'Move closer to the camera.';
  if (quality.length != 2) return 'Try another photo to check image quality.';
  final [light, sharpness] = quality;
  if (light < 45) return 'Too dark. Face a window and try again.';
  if (light > 215) return 'Too bright. Move away from direct light.';
  if (sharpness < 60) return 'Looks soft. Hold steady and tap to focus.';
  return 'Well framed. Lighting and focus look good.';
}

class Dermis extends StatelessWidget {
  const Dermis({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: const Color(0xff176252)),
    home: const PhotoPage(),
  );
}

class PhotoPage extends StatefulWidget {
  const PhotoPage({super.key});

  @override
  State<PhotoPage> createState() => _PhotoPageState();
}

class _PhotoPageState extends State<PhotoPage> {
  static const channel = MethodChannel('dermis/photo');
  Uint8List? preview;
  SkinMap? skin;
  Zone? selected;
  bool original = false;
  bool singleFace = false;
  String message = 'Check framing, light and focus.';
  bool busy = false;

  Future<void> choose() async {
    setState(() => busy = true);
    try {
      final result = await channel.invokeMapMethod<String, dynamic>('choose');
      if (!mounted || result == null) return;
      preview = result['preview'] as Uint8List;
      final faces = (result['faces'] as List).cast<double>();
      message = guidance(faces, (result['quality'] as List).cast<double>());
      singleFace = faces.length == 4;
      selected = null;
      original = false;
      skin = singleFace
          ? SkinMap.extract(
              Size(result['width'].toDouble(), result['height'].toDouble()),
              (result['points'] as List).cast<double>(),
              result['pixels'] as Uint8List,
            )
          : null;
    } on PlatformException {
      preview = null;
      skin = null;
      singleFace = false;
      message = 'Could not check this photo. Try another image.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Dermis')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            'Portrait check',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 20),
          ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: AspectRatio(
              aspectRatio: 1,
              child: ColoredBox(
                color: const Color(0xffe1eee9),
                child: preview == null
                    ? const Icon(Icons.portrait_outlined, size: 96)
                    : CustomPaint(
                        foregroundPainter: skin == null || original
                            ? null
                            : SkinOverlay(skin!, selected),
                        child: Image.memory(preview!, fit: BoxFit.contain),
                      ),
              ),
            ),
          ),
          if (skin != null) ...[
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Show skin regions'),
              value: !original,
              onChanged: (value) => setState(() => original = !value),
            ),
            if (!original) ...[
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('All'),
                    selected: selected == null,
                    onSelected: (_) => setState(() => selected = null),
                  ),
                  for (final zone in Zone.values)
                    if (skin!.paths.containsKey(zone))
                      ChoiceChip(
                        avatar: CircleAvatar(backgroundColor: zone.color),
                        label: Text(zone.label),
                        selected: selected == zone,
                        onSelected: (active) => setState(() {
                          selected = active ? zone : null;
                        }),
                      ),
                ],
              ),
              const Text('Estimates only. Left and right follow the photo.'),
            ],
          ] else if (singleFace)
            const Text('Try a clear front-facing photo for the skin map.'),
          const SizedBox(height: 24),
          Semantics(
            liveRegion: true,
            child: Text(message, style: Theme.of(context).textTheme.titleLarge),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: busy ? null : choose,
            icon: const Icon(Icons.photo_outlined),
            label: Text(busy ? 'Checking…' : 'Choose photo'),
          ),
          if (preview != null)
            TextButton(
              onPressed: busy
                  ? null
                  : () => setState(() {
                      preview = null;
                      skin = null;
                      singleFace = false;
                      message = 'Check framing, light and focus.';
                    }),
              child: const Text('Clear photo'),
            ),
          const SizedBox(height: 12),
          const Text('Processed on this device. Dermis never uploads photos.'),
        ],
      ),
    ),
  );
}
