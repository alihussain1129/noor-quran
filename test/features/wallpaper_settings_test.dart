import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_settings.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_typography.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _container([Map<String, Object>? initial]) async {
  SharedPreferences.setMockInitialValues(initial ?? {});
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('defaults: optional extras do not break the basic wallpaper', () {
    const s = WallpaperSettings();
    expect(s.animations, isFalse);
    expect(s.dailyRotation, isFalse);
    final bare = s.copyWith(
      showClock: false,
      showHijri: false,
      showGregorian: false,
      showAyah: false,
      showTranslation: false,
      showPrayerTable: false,
      showNextPrayer: false,
    );
    expect(bare.backgroundId, 'gradient:1');
    expect(
      bare.overlayOpacity,
      inInclusiveRange(0, WallpaperSettings.maxOverlay),
    );
  });

  test('json round trip keeps every field', () {
    final s = const WallpaperSettings().copyWith(
      clock24h: true,
      clockScale: 1.3,
      clockPlacement: ClockPlacement.bottom,
      hijriOffset: -1,
      translationLang: TranslationLang.english,
      align: WallpaperAlign.end,
      font: WallpaperFont.naskh,
      textColor: 0xFF112233,
      customColorClock: false,
      customColorDates: true,
      customColorAyah: false,
      customColorTranslation: true,
      customColorReference: false,
      customColorPrayerTimes: true,
      customColorCountdown: false,
      customIntervalEnabled: true,
      customIntervalMinutes: 1,
      customIntervalAnchorMillis: DateTime(2026, 12, 30, 12).millisecondsSinceEpoch,
      shadowStrength: 0.2,
      overlayOpacity: 0.5,
      backgroundId: 'file:/data/x.jpg',
      animations: true,
      dailyRotation: true,
      selectedBackgroundIds: const ['gradient:3', 'gradient:12'],
      selectedBuiltinWallpaperIds: const [
        'builtin:mosques:001',
        'builtin:skies:013',
      ],
      selectedPhotoCategories: const ['Makkah', 'Ramadan'],
    );
    final back = WallpaperSettings.fromJson(
      jsonDecode(jsonEncode(s.toJson())) as Map<String, Object?>,
    );
    expect(back, s);
    expect(back.customColorClock, isTrue);
    expect(back.customColorAyah, isTrue);
    expect(back.customColorTranslation, isTrue);
    expect(back.customColorReference, isTrue);
    expect(back.customColorCountdown, isTrue);
    expect(back.selectedBackgroundIds, ['gradient:3', 'gradient:12']);
    expect(back.selectedBuiltinWallpaperIds, [
      'builtin:mosques:001',
      'builtin:skies:013',
    ]);
    expect(back.selectedPhotoCategories, ['Makkah', 'Ramadan']);
  });

  test('legacy implicit emerald default migrates to neutral navy', () {
    final migrated = WallpaperSettings.fromJson({
      'v': 1,
      'backgroundId': 'gradient:0',
    });
    expect(migrated.backgroundId, 'gradient:1');

    final explicit = WallpaperSettings.fromJson({
      'v': 2,
      'backgroundId': 'gradient:0',
    });
    expect(explicit.backgroundId, 'gradient:0');
  });

  test('all non-Quran wallpaper text starts with the airy light preset', () {
    const typography = WallpaperTypography();
    expect(typography.clock.preset, WallpaperFontPreset.airy);
    expect(typography.dates.preset, WallpaperFontPreset.airy);
    expect(typography.prayers.preset, WallpaperFontPreset.airy);
    expect(typography.countdown.preset, WallpaperFontPreset.airy);
    expect(typography.reference.preset, WallpaperFontPreset.airy);
    expect(typography.clock.androidFamily, 'sans-serif-light');
  });

  test('wallpaper typography presets and per-element styles persist safely', () {
    final original = const WallpaperSettings().copyWith(
      typography: const WallpaperTypography(
        clock: WallpaperTextStyle(
          preset: WallpaperFontPreset.iphone,
          scale: 1.25,
          bold: true,
          letterSpacing: 1.2,
        ),
        dates: WallpaperTextStyle(preset: WallpaperFontPreset.serif, italic: true),
        prayers: WallpaperTextStyle(preset: WallpaperFontPreset.custom, customFamily: 'monospace'),
        countdown: WallpaperTextStyle(preset: WallpaperFontPreset.rounded, scale: 0.8),
      ),
    );
    final restored = WallpaperSettings.fromJson(
      jsonDecode(jsonEncode(original.toJson())) as Map<String, Object?>,
    );
    expect(restored, original);
    expect(restored.typography.clock.preset, WallpaperFontPreset.iphone);
    expect(restored.typography.dates.italic, isTrue);
    expect(restored.typography.prayers.androidFamily, 'monospace');
    expect(restored.typography.countdown.scale, 0.8);
  });

  test('out-of-range and wrong-typed values are repaired', () {
    final s = WallpaperSettings.fromJson({
      'clockScale': 99,
      'overlayOpacity': -4,
      'shadowStrength': 7,
      'hijriOffset': 5,
      'align': 'nonsense',
      'showClock': 'yes',
      'backgroundId': '',
    });
    expect(s.clockScale, WallpaperSettings.maxClockScale);
    expect(s.overlayOpacity, 0);
    expect(
      WallpaperSettings.fromJson({'customIntervalMinutes': 0}).customIntervalMinutes,
      1,
    );
    expect(
      WallpaperSettings.fromJson({'customIntervalMinutes': 9999}).customIntervalMinutes,
      9999,
    );
    expect(s.shadowStrength, 1);
    expect(s.hijriOffset, 1);
    expect(s.align, WallpaperAlign.center);
    expect(s.showClock, isTrue);
    expect(s.backgroundId, 'gradient:1');
    final selected = WallpaperSettings.fromJson({
      'selectedBackgroundIds': ['gradient:4', 'file:/private/photo.jpg', 3],
    });
    expect(selected.selectedBackgroundIds, ['gradient:4']);
    final none = WallpaperSettings.fromJson({
      'selectedBackgroundIds': ['__none__'],
    });
    expect(none.selectedBackgroundIds, ['__none__']);
    final builtin = WallpaperSettings.fromJson({
      'selectedBuiltinWallpaperIds': [
        'builtin:mosques:001',
        'builtin:gardens:033',
        'gradient:2',
        'builtin:../../private:001',
        'builtin:unknown:001',
        3,
      ],
    });
    expect(builtin.selectedBuiltinWallpaperIds, [
      'builtin:mosques:001',
      'builtin:gardens:033',
    ]);
    expect(const WallpaperSettings().selectedBuiltinWallpaperIds, isEmpty);
    final photoCategories = WallpaperSettings.fromJson({
      'selectedPhotoCategories': ['Makkah', 'Ramadan', 4, ''],
    });
    expect(photoCategories.selectedPhotoCategories, ['Makkah', 'Ramadan']);
  });

  test('corrupt stored data falls back to defaults', () async {
    final c = await _container({WallpaperSettingsStore.key: '{not json'});
    expect(c.read(wallpaperSettingsProvider), const WallpaperSettings());
  });

  test('changes persist across app restarts', () async {
    final c = await _container();
    await c
        .read(wallpaperSettingsProvider.notifier)
        .update((s) => s.copyWith(showAyah: false, hijriOffset: 1));
    final prefs = c.read(sharedPrefsProvider);
    final c2 = ProviderContainer(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
    );
    addTearDown(c2.dispose);
    final s = c2.read(wallpaperSettingsProvider);
    expect(s.showAyah, isFalse);
    expect(s.hijriOffset, 1);
  });

  test('continuous typography previews update immediately and persist on release', () async {
    final c = await _container();
    final notifier = c.read(wallpaperSettingsProvider.notifier);

    notifier.preview((settings) => settings.copyWith(
      typography: settings.typography.copyWith(
        clock: settings.typography.clock.copyWith(scale: 1.35),
      ),
    ));

    expect(c.read(wallpaperSettingsProvider).typography.clock.scale, 1.35);
    expect(
      c.read(wallpaperSettingsStoreProvider).load().typography.clock.scale,
      1.0,
      reason: 'A drag preview must not persist each intermediate pointer event.',
    );

    await notifier.persist();
    expect(
      c.read(wallpaperSettingsStoreProvider).load().typography.clock.scale,
      1.35,
    );
  });

  test('every typography preset maps to a supported Android family', () {
    const styles = {
      WallpaperFontPreset.airy: 'sans-serif-light',
      WallpaperFontPreset.system: 'sans-serif',
      WallpaperFontPreset.balanced: 'sans-serif',
      WallpaperFontPreset.crisp: 'sans-serif-medium',
      WallpaperFontPreset.condensed: 'sans-serif-condensed',
      WallpaperFontPreset.editorial: 'serif',
      WallpaperFontPreset.rounded: 'sans-serif-rounded',
      WallpaperFontPreset.mono: 'monospace',
      WallpaperFontPreset.iphone: 'sans-serif-light',
      WallpaperFontPreset.samsung: 'sans-serif',
      WallpaperFontPreset.pixel: 'sans-serif-medium',
      WallpaperFontPreset.serif: 'serif',
      WallpaperFontPreset.custom: 'monospace',
    };
    for (final entry in styles.entries) {
      final style = WallpaperTextStyle(
        preset: entry.key,
        customFamily: entry.key == WallpaperFontPreset.custom ? 'monospace' : 'sans-serif',
      );
      expect(style.androidFamily, entry.value, reason: entry.key.name);
    }
  });

  test('reset restores the defaults and saves them', () async {
    final c = await _container();
    final n = c.read(wallpaperSettingsProvider.notifier);
    await n.update((s) => s.copyWith(clock24h: true));
    await n.reset();
    expect(c.read(wallpaperSettingsProvider), const WallpaperSettings());
    expect(
      c.read(wallpaperSettingsStoreProvider).load(),
      const WallpaperSettings(),
    );
  });
}
