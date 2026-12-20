import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() => runApp(const Dermis());

String guidance(List<double> face) {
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
  return 'Your face is well framed.';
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
  String message = 'Choose a portrait to check your framing.';
  bool busy = false;

  Future<void> choose() async {
    setState(() => busy = true);
    try {
      final result = await channel.invokeMapMethod<String, dynamic>('choose');
      if (!mounted || result == null) return;
      preview = result['preview'] as Uint8List;
      message = guidance((result['faces'] as List).cast<double>());
    } on PlatformException {
      preview = null;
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
                    : Image.memory(preview!, fit: BoxFit.contain),
              ),
            ),
          ),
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
                      message = 'Choose a portrait to check your framing.';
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
