import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_settings.dart';

void main() {
  group('wallpaper text colour mode', () {
    test('defaults to intelligent colours for existing installations', () {
      final settings = WallpaperSettings.fromJson({
        'textColor': 0xFFFFD580,
      });

      expect(settings.textColorMode, WallpaperTextColorMode.intelligent);
      expect(settings.textColor, 0xFFFFD580);
    });

    test('persists custom mode and selected colour', () {
      final settings = const WallpaperSettings().copyWith(
        textColorMode: WallpaperTextColorMode.custom,
        textColor: 0xFF55D6C2,
      );

      final restored = WallpaperSettings.fromJson(settings.toJson());

      expect(restored.textColorMode, WallpaperTextColorMode.custom);
      expect(restored.textColor, 0xFF55D6C2);
    });

    test('switching back to intelligent preserves the chosen custom colour', () {
      final custom = const WallpaperSettings().copyWith(
        textColorMode: WallpaperTextColorMode.custom,
        textColor: 0xFFFFD580,
      );
      final intelligent = custom.copyWith(
        textColorMode: WallpaperTextColorMode.intelligent,
      );

      expect(intelligent.textColorMode, WallpaperTextColorMode.intelligent);
      expect(intelligent.textColor, 0xFFFFD580);
    });
  });
}
