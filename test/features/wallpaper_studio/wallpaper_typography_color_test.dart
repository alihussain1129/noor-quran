import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_typography.dart';

void main() {
  group('per-element wallpaper text colours', () {
    test('persists independent colours for every wallpaper text group', () {
      const typography = WallpaperTypography(
        clock: WallpaperTextStyle(color: 0xFFFF0000),
        dates: WallpaperTextStyle(color: 0xFF00FF00),
        prayers: WallpaperTextStyle(color: 0xFF0000FF),
        countdown: WallpaperTextStyle(color: 0xFFFFFF00),
        reference: WallpaperTextStyle(color: 0xFFFF00FF),
        arabic: WallpaperTextStyle(color: 0xFF00FFFF),
        translation: WallpaperTextStyle(color: 0xFFFF8800),
      );

      final restored = WallpaperTypography.fromJson(typography.toJson());

      expect(restored.clock.color, 0xFFFF0000);
      expect(restored.dates.color, 0xFF00FF00);
      expect(restored.prayers.color, 0xFF0000FF);
      expect(restored.countdown.color, 0xFFFFFF00);
      expect(restored.reference.color, 0xFFFF00FF);
      expect(restored.arabic.color, 0xFF00FFFF);
      expect(restored.translation.color, 0xFFFF8800);
    });

    test('missing saved colours remain intelligent and old styles retain defaults', () {
      final restored = WallpaperTypography.fromJson({
        'clock': {'preset': 'airy', 'scale': 1.0},
      });

      expect(restored.clock.color, isNull);
      expect(restored.dates.preset, WallpaperFontPreset.airy);
      expect(restored.reference.scale, 0.9);
      expect(restored.arabic.color, isNull);
      expect(restored.translation.color, isNull);
    });

    test('clearing one colour leaves other element colours untouched', () {
      const typography = WallpaperTypography(
        clock: WallpaperTextStyle(color: 0xFFFF0000),
        dates: WallpaperTextStyle(color: 0xFF00FF00),
      );

      final updated = typography.copyWith(
        clock: typography.clock.copyWith(clearColor: true),
      );

      expect(updated.clock.color, isNull);
      expect(updated.dates.color, 0xFF00FF00);
    });
  });
}
