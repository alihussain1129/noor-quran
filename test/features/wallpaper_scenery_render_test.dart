import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_renderer.dart';
import 'package:noor/features/wallpaper_studio/presentation/scenery_painter.dart';

WallpaperSpec _spec(SceneryKind? scenery) => WallpaperSpec(
  width: 108,
  height: 234,
  top: const Color(0xFF0B3D2E),
  bottom: const Color(0xFF14614A),
  text: const Color(0xFFF5EBD0),
  accent: const Color(0xFFD4AF37),
  arabic: 'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ',
  reference: '1:1',
  scenery: scenery,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'every scene renders a valid wallpaper that differs from the plain one',
    () async {
      final plain = await renderWallpaperPng(_spec(null));
      expect(plain.sublist(0, 4), [137, 80, 78, 71]);
      for (final kind in SceneryKind.values) {
        final png = await renderWallpaperPng(_spec(kind));
        expect(png.sublist(0, 4), [137, 80, 78, 71], reason: kind.name);
        expect(png, isNot(equals(plain)), reason: kind.name);
      }
    },
  );
}
