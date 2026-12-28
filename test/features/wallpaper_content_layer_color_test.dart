import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/wallpaper_studio/data/content_layer.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_settings.dart';

void main() {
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
