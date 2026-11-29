import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/quran/data/tafseer_blocks_repository.dart';
import 'package:noor/features/wallpaper_studio/data/ayah_display_mode.dart';
import 'package:noor/features/wallpaper_studio/data/content_layer.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_settings.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_tafseer.dart';

TafseerBlock _b(int id, int start, int end, String text) => TafseerBlock(
  id: id,
  surah: 2,
  ayahStart: start,
  ayahEnd: end,
  type: 'tafseer',
  text: text,
);

void main() {
  group('Tafseer matching', () {
    test('nothing for an empty map', () {
      final r = resolveWallpaperTafseer(byStart: {}, ayah: 5);
      expect(r.placement, TafseerPlacement.none);
      expect(r.hasText, isFalse);
    });

    test('own block shows its full text and range', () {
      final r = resolveWallpaperTafseer(
        byStart: {
          3: [_b(1, 3, 5, 'text A')],
        },
        ayah: 3,
      );
      expect(r.hasText, isTrue);
      expect(r.text, 'text A');
      expect(r.rangeStart, 3);
      expect(r.rangeEnd, 5);
    });

    test('multi-ayah block is not repeated on later ayahs', () {
      final byStart = {
        3: [_b(1, 3, 5, 'text A')],
      };
      final mid = resolveWallpaperTafseer(byStart: byStart, ayah: 4);
      expect(mid.isReferenceOnly, isTrue);
      expect(mid.text, isNull);
      expect(mid.rangeStart, 3);
      expect(mid.rangeEnd, 5);
      final after = resolveWallpaperTafseer(byStart: byStart, ayah: 6);
      expect(after.placement, TafseerPlacement.none);
    });

    test('blank text and surah-level blocks are ignored', () {
      final r = resolveWallpaperTafseer(
        byStart: {
          1: [_b(1, 1, 1, '   ')],
          0: [_b(2, 0, 0, 'intro')],
        },
        ayah: 1,
      );
      expect(r.placement, TafseerPlacement.none);
    });
  });

  group('Tafseer fitting', () {
    test('only whole sentences are kept', () {
      final c = tafseerFitCandidates('الف۔ ب۔ ج۔');
      expect(c.first, 'الف۔ ب۔ ج۔');
      expect(c, contains('الف۔ ب۔ …'));
      expect(c.last, 'الف۔ …');
      expect(c.length, 3);
    });

    test('one sentence gives one candidate', () {
      expect(tafseerFitCandidates('ایک جملہ'), ['ایک جملہ']);
      expect(tafseerFitCandidates('   '), isEmpty);
    });
  });

  group('Content switches', () {
    const base = WallpaperSettings();

    test('switches are independent', () {
      final s = base.copyWith(
        showArabic: false,
        showTranslation: true,
        showTafseer: true,
      );
      expect(s.showArabic, isFalse);
      expect(s.showTranslation, isTrue);
      expect(s.showTafseer, isTrue);
      expect(ayahDisplayModeOf(s), AyahDisplayMode.custom);
    });

    test('every mode maps to its switches and back', () {
      for (final m in AyahDisplayMode.values) {
        if (m == AyahDisplayMode.custom) continue;
        expect(ayahDisplayModeOf(applyAyahDisplayMode(base, m)), m);
      }
      final c = applyAyahDisplayMode(
        base,
        AyahDisplayMode.arabicTarjumaTafseer,
      );
      expect(c.showArabic && c.showTranslation && c.showTafseer, isTrue);
    });

    test('all off is reported, never silently blank', () {
      final off = base.copyWith(
        showArabic: false,
        showTranslation: false,
        showTafseer: false,
      );
      expect(hasAnyAyahContent(off), isFalse);
      expect(ayahConfigProblem(off), isNotNull);
      expect(ayahConfigProblem(base), isNull);
    });

    test('defaults: Arabic on, Tafseer off', () {
      expect(base.showArabic, isTrue);
      expect(base.showTafseer, isFalse);
    });

    test('presets only change content, sizes and panel', () {
      final custom = base.copyWith(
        backgroundId: 'asset:x.png',
        textColor: 0xFF112233,
        translationPackId: 'pack-a',
        tafseerPackId: 'pack-b',
        rotation: RotationInterval.byPrayer,
      );
      for (final p in ayahPresets) {
        final r = p.apply(custom);
        expect(r.backgroundId, custom.backgroundId);
        expect(r.textColor, custom.textColor);
        expect(r.translationPackId, 'pack-a');
        expect(r.tafseerPackId, 'pack-b');
        expect(r.rotation, RotationInterval.byPrayer);
        expect(hasAnyAyahContent(r), isTrue);
      }
    });
  });

  group('Settings storage', () {
    test('round trip keeps the new fields', () {
      final s = const WallpaperSettings().copyWith(
        showTafseer: true,
        translationPackId: 'ur-x',
        tafseerPackId: 'tf-y',
        arabicScale: 1.3,
        translationScale: 0.9,
        tafseerScale: 1.1,
        arabicSpacing: 1.2,
        translationSpacing: 0.9,
        tafseerSpacing: 1.4,
        contentAlign: WallpaperAlign.end,
        contentSpacing: 1.5,
        panel: TextPanel.cream,
      );
      expect(WallpaperSettings.fromJson(s.toJson()), s);
    });

    test('old data without the new keys loads with defaults', () {
      final s = WallpaperSettings.fromJson({'v': 1, 'showClock': false});
      expect(s.showClock, isFalse);
      expect(s.showTafseer, isFalse);
      expect(s.panel, TextPanel.none);
      expect(s.arabicScale, 1.0);
    });

    test('bad values are clamped or ignored', () {
      final s = WallpaperSettings.fromJson({
        'arabicScale': 99,
        'tafseerSpacing': -5,
        'panel': 'bogus',
        'translationPackId': 5,
        'contentSpacing': double.nan,
      });
      expect(s.arabicScale, WallpaperSettings.maxTextScale);
      expect(s.tafseerSpacing, WallpaperSettings.minLineSpacing);
      expect(s.panel, TextPanel.none);
      expect(s.translationPackId, '');
      expect(s.contentSpacing, WallpaperSettings.minContentSpacing);
    });
  });
}
