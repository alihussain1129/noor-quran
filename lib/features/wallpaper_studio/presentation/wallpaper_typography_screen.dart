import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/wallpaper_auto_engine.dart';
import '../data/wallpaper_settings_store.dart';
import '../data/wallpaper_typography.dart';

class WallpaperTypographyScreen extends ConsumerWidget {
  const WallpaperTypographyScreen({super.key});

  static const _presets = <(WallpaperFontPreset, String, String)>[
    (WallpaperFontPreset.airy, 'Airy Light · Default', 'Thin, spacious lock-screen lettering'),
    (WallpaperFontPreset.system, 'System Neutral', 'Familiar, balanced system lettering'),
    (WallpaperFontPreset.iphone, 'Light Display', 'Very light, spacious display lettering'),
    (WallpaperFontPreset.samsung, 'Clean Everyday', 'Open, neutral everyday lettering'),
    (WallpaperFontPreset.pixel, 'Precise Medium', 'Crisp geometric-looking lettering'),
    (WallpaperFontPreset.balanced, 'Balanced', 'Neutral everyday sans-serif'),
    (WallpaperFontPreset.crisp, 'Crisp Medium', 'Clear lettering with a little more weight'),
    (WallpaperFontPreset.condensed, 'Narrow', 'Compact lettering for tighter layouts'),
    (WallpaperFontPreset.editorial, 'Editorial', 'Refined traditional serif lettering'),
    (WallpaperFontPreset.rounded, 'Soft Rounded', 'Friendly rounded lettering'),
    (WallpaperFontPreset.serif, 'Classic Serif', 'Traditional serif lettering'),
    (WallpaperFontPreset.mono, 'Mono', 'Evenly spaced monospaced lettering'),
    (WallpaperFontPreset.custom, 'My own style', 'Choose a font family and tune it'),
  ];

  Future<void> _save(BuildContext context, WidgetRef ref, WallpaperTypography Function(WallpaperTypography) change) async {
    await ref.read(wallpaperSettingsProvider.notifier).update(
      (s) => s.copyWith(typography: change(s.typography)),
    );
    if (!context.mounted) return;
    final result = await refreshActiveWallpaperText(ProviderScope.containerOf(context));
    if (!result.ok && result.message != 'No active wallpaper generation was found.' && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final styles = ref.watch(wallpaperSettingsProvider).typography;
    final scheme = Theme.of(context).colorScheme;
    final sections = <(String, String, WallpaperTextStyle, WallpaperTypography Function(WallpaperTypography, WallpaperTextStyle))>[
      ('Clock', 'Time and AM/PM', styles.clock, (all, value) => all.copyWith(clock: value)),
      ('Dates', 'Gregorian and Hijri dates', styles.dates, (all, value) => all.copyWith(dates: value)),
      ('Prayer names and times', 'Fajr, Dhuhr, Asr, Maghrib and Isha', styles.prayers, (all, value) => all.copyWith(prayers: value)),
      ('Next-prayer countdown', 'For example: Dhuhr in 50m', styles.countdown, (all, value) => all.copyWith(countdown: value)),
      ('Ayah and Hadith reference', 'Surah reference, hadith source and citation', styles.reference, (all, value) => all.copyWith(reference: value)),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Wallpaper text styles'),
        leading: IconButton(onPressed: () => context.pop(), icon: const Icon(Icons.arrow_back_rounded)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Personalise every non-Quran text element. Ayat and Tarjuma typography remain unchanged.', style: Theme.of(context).textTheme.bodyLarge),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: scheme.secondaryContainer, borderRadius: BorderRadius.circular(16)),
            child: const Text('These are neutral typography styles built from fonts available on the device. They are not branded phone fonts, and they do not install proprietary font files.'),
          ),
          const SizedBox(height: 12),
          for (final section in sections)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(section.$1, style: Theme.of(context).textTheme.titleMedium),
                    Text(section.$2, style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<WallpaperFontPreset>(
                      value: section.$3.preset,
                      decoration: const InputDecoration(labelText: 'Font style', border: OutlineInputBorder()),
                      items: [
                        for (final preset in _presets)
                          DropdownMenuItem(value: preset.$1, child: Text(preset.$2)),
                      ],
                      onChanged: (preset) {
                        if (preset == null) return;
                        _save(context, ref, (all) => section.$4(all, section.$3.copyWith(preset: preset)));
                      },
                    ),
                    if (section.$3.preset == WallpaperFontPreset.custom) ...[
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        value: section.$3.customFamily,
                        decoration: const InputDecoration(labelText: 'Font family', border: OutlineInputBorder()),
                        items: const [
                          DropdownMenuItem(value: 'sans-serif', child: Text('Sans serif')),
                          DropdownMenuItem(value: 'sans-serif-light', child: Text('Light sans serif')),
                          DropdownMenuItem(value: 'sans-serif-medium', child: Text('Medium sans serif')),
                          DropdownMenuItem(value: 'sans-serif-condensed', child: Text('Condensed')),
                          DropdownMenuItem(value: 'sans-serif-rounded', child: Text('Rounded')),
                          DropdownMenuItem(value: 'serif', child: Text('Serif')),
                          DropdownMenuItem(value: 'monospace', child: Text('Monospaced')),
                        ],
                        onChanged: (family) {
                          if (family == null) return;
                          _save(context, ref, (all) => section.$4(all, section.$3.copyWith(customFamily: family)));
                        },
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(children: [
                      const Expanded(child: Text('Text size')),
                      Text('${(section.$3.scale * 100).round()}%'),
                    ]),
                    Slider(
                      value: section.$3.scale,
                      onChanged: (value) => ref.read(wallpaperSettingsProvider.notifier).preview(
                        (settings) => settings.copyWith(
                          typography: section.$4(
                            settings.typography,
                            section.$3.copyWith(scale: value),
                          ),
                        ),
                      ),
                      min: 0.65,
                      max: 1.8,
                      divisions: 23,
                      onChangeEnd: (_) => _save(context, ref, (all) => all.typography),
                    ),
                    Row(children: [
                      Expanded(child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Bold'),
                        value: section.$3.bold,
                        onChanged: (value) => _save(context, ref, (all) => section.$4(all, section.$3.copyWith(bold: value))),
                      )),
                      Expanded(child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Italic'),
                        value: section.$3.italic,
                        onChanged: (value) => _save(context, ref, (all) => section.$4(all, section.$3.copyWith(italic: value))),
                      )),
                    ]),
                    Row(children: [
                      const Expanded(child: Text('Letter spacing')),
                      Text(section.$3.letterSpacing.toStringAsFixed(1)),
                    ]),
                    Slider(
                      value: section.$3.letterSpacing,
                      onChanged: (value) => ref.read(wallpaperSettingsProvider.notifier).preview(
                        (settings) => settings.copyWith(
                          typography: section.$4(
                            settings.typography,
                            section.$3.copyWith(letterSpacing: value),
                          ),
                        ),
                      ),
                      min: -1.5,
                      max: 4,
                      divisions: 22,
                      onChangeEnd: (_) => _save(context, ref, (all) => all.typography),
                    ),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        section.$1 == 'Clock' ? '11:15 AM' : section.$1 == 'Dates' ? 'Thursday, 31 December 2026  •  21 Rajab 1448 AH' : section.$1 == 'Prayer names and times' ? 'Fajr     Dhuhr     Asr     Maghrib     Isha\n5:35      12:06      3:32      5:09      6:36' : section.$1 == 'Ayah and Hadith reference' ? 'Al-Furqan 25:4  •  Sahih' : 'Dhuhr in 50m',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: section.$3.androidFamily,
                          fontSize: (section.$1 == 'Clock' ? 30 : 15) * section.$3.scale,
                          fontWeight: section.$3.bold ? FontWeight.bold : FontWeight.normal,
                          fontStyle: section.$3.italic ? FontStyle.italic : FontStyle.normal,
                          letterSpacing: section.$3.letterSpacing,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          OutlinedButton.icon(
            onPressed: () => _save(context, ref, (_) => const WallpaperTypography()),
            icon: const Icon(Icons.restart_alt_rounded),
            label: const Text('Reset text styles'),
          ),
        ],
      ),
    );
  }
}
