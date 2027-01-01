import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/wallpaper_auto_engine.dart';
import '../data/wallpaper_settings_store.dart';
import '../data/wallpaper_typography.dart';

class WallpaperTypographyScreen extends ConsumerWidget {
  const WallpaperTypographyScreen({super.key});

  static const _presets = <(WallpaperFontPreset, String)>[
    (WallpaperFontPreset.airy, 'Airy Light'),
    (WallpaperFontPreset.system, 'System Neutral'),
    (WallpaperFontPreset.iphone, 'Light Display'),
    (WallpaperFontPreset.samsung, 'Clean Everyday'),
    (WallpaperFontPreset.pixel, 'Precise Medium'),
    (WallpaperFontPreset.balanced, 'Balanced'),
    (WallpaperFontPreset.crisp, 'Crisp Medium'),
    (WallpaperFontPreset.condensed, 'Narrow'),
    (WallpaperFontPreset.editorial, 'Editorial'),
    (WallpaperFontPreset.rounded, 'Soft Rounded'),
    (WallpaperFontPreset.serif, 'Classic Serif'),
    (WallpaperFontPreset.mono, 'Mono'),
    (WallpaperFontPreset.custom, 'My own style'),
  ];

  static const _colours = <(String, int)>[
    ('Warm white', 0xFFF7F5EF),
    ('White', 0xFFFFFFFF),
    ('Soft gold', 0xFFFFD580),
    ('Emerald', 0xFF55D6C2),
    ('Sky blue', 0xFF8ED8FF),
    ('Rose', 0xFFFFA6B8),
    ('Amber', 0xFFFFB74D),
    ('Black', 0xFF171A18),
    ('Lavender', 0xFFC7B8FF),
    ('Coral', 0xFFFF8A65),
  ];

  Future<int?> _pickColour(BuildContext context, int initial) async {
    final controller = TextEditingController(
      text: (initial & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase(),
    );
    String? error;
    try {
      return await showDialog<int>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setState) => AlertDialog(
            title: const Text('Choose text colour'),
            content: TextField(
              controller: controller,
              maxLength: 6,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                prefixText: '#',
                labelText: 'Hex colour',
                helperText: 'Enter six hexadecimal digits.',
                errorText: error,
                counterText: '',
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() => error = null),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  final value = controller.text.replaceAll('#', '').trim();
                  if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(value)) {
                    setState(() => error = 'Enter six hexadecimal digits.');
                    return;
                  }
                  Navigator.pop(dialogContext, int.parse('FF$value', radix: 16));
                },
                child: const Text('Apply'),
              ),
            ],
          ),
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  Future<void> _save(
    BuildContext context,
    WidgetRef ref,
    WallpaperTypography Function(WallpaperTypography) change,
  ) async {
    await ref.read(wallpaperSettingsProvider.notifier).update(
      (s) => s.copyWith(typography: change(s.typography)),
    );
    if (!context.mounted) return;
    final result = await refreshActiveWallpaperText(ProviderScope.containerOf(context));
    if (!result.ok &&
        result.message != 'No active wallpaper generation was found.' &&
        context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final styles = ref.watch(wallpaperSettingsProvider).typography;
    final scheme = Theme.of(context).colorScheme;
    final sections = <({
      String title,
      String subtitle,
      WallpaperTextStyle style,
      WallpaperTextStyle Function(WallpaperTypography) read,
      WallpaperTypography Function(WallpaperTypography, WallpaperTextStyle) write,
      String sample,
      bool fontControls,
    })>[
      (title: 'Clock', subtitle: 'Time and AM/PM', style: styles.clock,
        read: (a) => a.clock, write: (a, v) => a.copyWith(clock: v), sample: '9:33 PM', fontControls: true),
      (title: 'Dates', subtitle: 'Gregorian and Hijri dates', style: styles.dates,
        read: (a) => a.dates, write: (a, v) => a.copyWith(dates: v),
        sample: 'Thursday, 31 December 2026  •  21 Rajab 1448 AH', fontControls: true),
      (title: 'Arabic Ayah', subtitle: 'Quranic Arabic text', style: styles.arabic,
        read: (a) => a.arabic, write: (a, v) => a.copyWith(arabic: v), sample: 'الرَّحْمَٰنِ الرَّحِيمِ', fontControls: false),
      (title: 'Translation', subtitle: 'Urdu or English translation', style: styles.translation,
        read: (a) => a.translation, write: (a, v) => a.copyWith(translation: v),
        sample: 'بے شک اللہ نہایت مہربان، رحم فرمانے والا ہے۔', fontControls: false),
      (title: 'Prayer names and times', subtitle: 'Fajr, Dhuhr, Asr, Maghrib and Isha', style: styles.prayers,
        read: (a) => a.prayers, write: (a, v) => a.copyWith(prayers: v),
        sample: 'Fajr     Dhuhr     Asr     Maghrib     Isha\n5:35      12:06      3:32      5:09      6:36', fontControls: true),
      (title: 'Next-prayer countdown', subtitle: 'For example: Fajr in 8h 1m', style: styles.countdown,
        read: (a) => a.countdown, write: (a, v) => a.copyWith(countdown: v), sample: 'Fajr in 8h 1m', fontControls: true),
      (title: 'Ayah and Hadith reference', subtitle: 'Surah reference, hadith source and citation', style: styles.reference,
        read: (a) => a.reference, write: (a, v) => a.copyWith(reference: v), sample: "Ali 'Imran 3:113", fontControls: true),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Wallpaper text styles'),
        leading: IconButton(onPressed: () => context.pop(), icon: const Icon(Icons.arrow_back_rounded)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Customize font style, size and colour separately for every text element. Each colour is saved independently.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: scheme.secondaryContainer, borderRadius: BorderRadius.circular(16)),
            child: const Text('Automatic colour remains the default. Choose a colour for any element to override it; reset that element to return to intelligent contrast.'),
          ),
          const SizedBox(height: 12),
          for (final section in sections)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              clipBehavior: Clip.antiAlias,
              child: ExpansionTile(
                initiallyExpanded: section.title == 'Clock',
                tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                title: Text(
                  section.title,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(section.subtitle),
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                    Text('Font colour', style: Theme.of(context).textTheme.labelLarge),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 9,
                      runSpacing: 9,
                      children: [
                        for (final item in _colours)
                          InkWell(
                            borderRadius: BorderRadius.circular(22),
                            onTap: () => _save(context, ref, (all) =>
                              section.write(all, section.style.copyWith(color: item.$2))),
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: Color(item.$2),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: section.style.color == item.$2 ? scheme.primary : scheme.outlineVariant,
                                  width: section.style.color == item.$2 ? 3 : 1,
                                ),
                              ),
                              child: section.style.color == item.$2
                                  ? Icon(Icons.check, size: 19,
                                      color: Color(item.$2).computeLuminance() > 0.5 ? Colors.black : Colors.white)
                                  : null,
                            ),
                          ),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await _pickColour(context, section.style.color ?? 0xFFF7F5EF);
                            if (picked != null && context.mounted) {
                              await _save(context, ref, (all) =>
                                section.write(all, section.style.copyWith(color: picked)));
                            }
                          },
                          icon: const Icon(Icons.colorize_rounded),
                          label: const Text('Custom'),
                        ),
                        TextButton(
                          onPressed: section.style.color == null ? null : () =>
                            _save(context, ref, (all) =>
                              section.write(all, section.style.copyWith(clearColor: true))),
                          child: const Text('Automatic'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (section.fontControls) ...[
                    DropdownButtonFormField<WallpaperFontPreset>(
                      value: section.style.preset,
                      decoration: const InputDecoration(labelText: 'Font style', border: OutlineInputBorder()),
                      items: [
                        for (final preset in _presets)
                          DropdownMenuItem(value: preset.$1, child: Text(preset.$2)),
                      ],
                      onChanged: (preset) {
                        if (preset != null) _save(context, ref, (all) =>
                          section.write(all, section.style.copyWith(preset: preset)));
                      },
                    ),
                    if (section.style.preset == WallpaperFontPreset.custom) ...[
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        value: section.style.customFamily,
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
                          if (family != null) _save(context, ref, (all) =>
                            section.write(all, section.style.copyWith(customFamily: family)));
                        },
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(children: [
                      const Expanded(child: Text('Text size')),
                      Text('${(section.style.scale * 100).round()}%'),
                    ]),
                    Slider(
                      value: section.style.scale,
                      min: 0.65,
                      max: 1.8,
                      divisions: 23,
                      onChanged: (value) => ref.read(wallpaperSettingsProvider.notifier).preview(
                        (settings) => settings.copyWith(
                          typography: section.write(settings.typography, section.style.copyWith(scale: value)),
                        ),
                      ),
                      onChangeEnd: (_) => _save(context, ref, (all) => all),
                    ),
                    Row(children: [
                      Expanded(child: SwitchListTile(
                        dense: true,
                        visualDensity: VisualDensity.compact,
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Bold'),
                        value: section.style.bold,
                        onChanged: (value) => _save(context, ref, (all) =>
                          section.write(all, section.style.copyWith(bold: value))),
                      )),
                      Expanded(child: SwitchListTile(
                        dense: true,
                        visualDensity: VisualDensity.compact,
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Italic'),
                        value: section.style.italic,
                        onChanged: (value) => _save(context, ref, (all) =>
                          section.write(all, section.style.copyWith(italic: value))),
                      )),
                    ]),
                    Row(children: [
                      const Expanded(child: Text('Letter spacing')),
                      Text(section.style.letterSpacing.toStringAsFixed(1)),
                    ]),
                    Slider(
                      value: section.style.letterSpacing,
                      min: -1.5,
                      max: 4,
                      divisions: 22,
                      onChanged: (value) => ref.read(wallpaperSettingsProvider.notifier).preview(
                        (settings) => settings.copyWith(
                          typography: section.write(settings.typography, section.style.copyWith(letterSpacing: value)),
                        ),
                      ),
                      onChangeEnd: (_) => _save(context, ref, (all) => all),
                    ),
                    ],
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        section.sample,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: section.style.color == null ? scheme.onSurface : Color(section.style.color!),
                          fontFamily: section.style.androidFamily,
                          fontSize: (section.title == 'Clock' ? 30 : 15) * section.style.scale,
                          fontWeight: section.style.bold ? FontWeight.bold : FontWeight.normal,
                          fontStyle: section.style.italic ? FontStyle.italic : FontStyle.normal,
                          letterSpacing: section.style.letterSpacing,
                        ),
                      ),
                    ),
                    ],
                  ),
                ],
              ),
            ),
          OutlinedButton.icon(
            onPressed: () => _save(context, ref, (_) => const WallpaperTypography()),
            icon: const Icon(Icons.restart_alt_rounded),
            label: const Text('Reset all text styles and colours'),
          ),
        ],
      ),
    );
  }
}
