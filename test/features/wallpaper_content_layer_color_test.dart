import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/wallpaper_studio/data/content_layer.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_settings.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_typography.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('reference typography changes rendered reference pixels only', () async {
    final airy = await renderContentLayerPng(
      width: 360,
      height: 780,
      arabic: 'وَقَالَ الَّذِينَ آمَنُوا',
      reference: 'Al-Furqan 25:4',
      color: Colors.white,
      referenceStyle: const WallpaperTextStyle(
        preset: WallpaperFontPreset.airy,
        scale: 1,
      ),
    );
    final mono = await renderContentLayerPng(
      width: 360,
      height: 780,
      arabic: 'وَقَالَ الَّذِينَ آمَنُوا',
      reference: 'Al-Furqan 25:4',
      color: Colors.white,
      referenceStyle: const WallpaperTextStyle(
        preset: WallpaperFontPreset.mono,
        scale: 1.35,
        bold: true,
      ),
    );
    expect(mono, isNot(equals(airy)));
  });


  group('wallpaper content foreground colour', () {
    test('dark panel always uses light text, even on a bright wallpaper', () {
      expect(
        wallpaperContentForegroundColor(Colors.black, TextPanel.dark),
        Colors.white,
      );
    });

    test('cream panel always uses its dark readable foreground', () {
      expect(
        wallpaperContentForegroundColor(Colors.white, TextPanel.cream),
        const Color(0xFF123D2F),
      );
    });

    test('custom colour is preserved even when a text panel is selected', () {
      const custom = Color(0xFFFFA6B8);
      expect(
        wallpaperContentForegroundColor(
          custom,
          TextPanel.dark,
          preserveRequestedColor: true,
        ),
        custom,
      );
      expect(
        wallpaperContentForegroundColor(
          custom,
          TextPanel.cream,
          preserveRequestedColor: true,
        ),
        custom,
      );
    });

    test('subtle and no-panel modes keep the wallpaper-adaptive colour', () {
      expect(
        wallpaperContentForegroundColor(Colors.black, TextPanel.subtle),
        Colors.black,
      );
      expect(
        wallpaperContentForegroundColor(Colors.white, TextPanel.none),
        Colors.white,
      );
    });
  });
}
