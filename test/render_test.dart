import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:dermis/elements.dart';
import 'package:dermis/main.dart';
import 'package:dermis/regions.dart';
import 'package:dermis/grid.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'portrait decode width follows screen density with a safe upper bound',
    (tester) async {
      for (final dpr in [2.0, 4.0]) {
        late ResizeImage provider;
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(
              size: const Size(640, 800),
              devicePixelRatio: dpr,
            ),
            child: Builder(
              builder: (context) {
                provider =
                    portraitForScreen(
                          context,
                          const AssetImage('art/portrait.png'),
                        )
                        as ResizeImage;
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        expect(provider.width, dpr == 2 ? 1280 : 2048);
      }
    },
  );
  testWidgets('region textures retain alignment and only retint on selection', (
    tester,
  ) async {
    final map = SkinMap.extract(const Size(256, 256), [
      98,
      100,
      158,
      100,
      128,
      131,
      109,
      157,
      147,
      157,
    ], Uint8List(gridCells)..fillRange(0, gridCells, 1))!;
    final cache = <ui.Path, ui.Image>{};
    addTearDown(() {
      for (final img in cache.values) {
        img.dispose();
      }
    });
    Future<List<RawImage>> show(Zone? zone) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.rtl,
          child: Center(
            child: SizedBox.fromSize(
              size: map.size,
              child: ZoneOverlay(map, zone, cache: cache),
            ),
          ),
        ),
      );
      return tester.widgetList<RawImage>(find.byType(RawImage)).toList();
    }

    final first = await show(null);
    expect(first, hasLength(5));
    await tester.runAsync(() async {
      final nose = first[map.paths.keys.toList().indexOf(Zone.nose)].image!;
      final rgba = (await nose.toByteData())!;
      int alpha(int x, int y) => rgba.getUint8((y * 512 + x) * 4 + 3);
      expect(alpha(256, 260), greaterThan(200));
      expect(alpha(180, 260), 0);
    });
    final next = await show(Zone.nose);
    for (final (i, zone) in map.paths.keys.indexed) {
      expect(first[i].image!.width, 512);
      expect(first[i].image, same(next[i].image));
      expect(first[i].color, zone.color.withAlpha(145));
      expect(next[i].color, zone.color.withAlpha(zone == Zone.nose ? 182 : 52));
    }
    expect(cache.length, 5);
    await tester.pumpWidget(const SizedBox());
    final restored = await show(null);
    for (final (i, path) in map.paths.values.indexed) {
      expect(restored[i].image!.isCloneOf(cache[path]!), isTrue);
    }
  });
  testWidgets(
    'static art reuses its raster until size, density or product changes',
    (tester) async {
      Future<RawImage> paint(double width, double dpr, String kind) async {
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(devicePixelRatio: dpr),
            child: Center(
              child: SizedBox(width: width, child: Bottle(kind)),
            ),
          ),
        );
        return tester.widget<RawImage>(find.byType(RawImage));
      }

      final first = (await paint(48, 2, 'cream')).image!;
      expect(first.width, 96);
      expect((await paint(48, 2, 'cream')).image, same(first));
      expect((await paint(48, 2, 'spf')).image, isNot(same(first)));
      expect((await paint(40, 2, 'spf')).image!.width, 80);
      expect((await paint(40, 3, 'spf')).image!.width, 120);
    },
  );
}
