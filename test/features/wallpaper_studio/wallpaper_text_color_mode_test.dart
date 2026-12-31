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

    test('legacy per-element opt-outs migrate to one consistent custom colour', () {
      final settings = WallpaperSettings.fromJson({
        'textColorMode': 'custom',
        'textColor': 0xFFFFA6B8,
        'customColorClock': false,
        'customColorDates': false,
        'customColorAyah': false,
        'customColorTranslation': false,
        'customColorReference': false,
        'customColorPrayerTimes': false,
        'customColorCountdown': false,
      });

      expect(settings.customColorClock, isTrue);
      expect(settings.customColorDates, isTrue);
      expect(settings.customColorAyah, isTrue);
      expect(settings.customColorTranslation, isTrue);
      expect(settings.customColorReference, isTrue);
      expect(settings.customColorPrayerTimes, isTrue);
      expect(settings.customColorCountdown, isTrue);
      final saved = settings.toJson();
      expect(saved['customColorClock'], isTrue);
      expect(saved['customColorDates'], isTrue);
      expect(saved['customColorAyah'], isTrue);
      expect(saved['customColorTranslation'], isTrue);
      expect(saved['customColorReference'], isTrue);
      expect(saved['customColorPrayerTimes'], isTrue);
      expect(saved['customColorCountdown'], isTrue);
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
