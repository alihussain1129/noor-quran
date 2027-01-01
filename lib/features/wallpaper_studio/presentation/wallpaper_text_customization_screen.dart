import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/wallpaper_auto_engine.dart';
import '../data/wallpaper_settings.dart';
import '../data/wallpaper_settings_store.dart';

class WallpaperTextCustomizationScreen extends ConsumerWidget {
  const WallpaperTextCustomizationScreen({super.key});

  static const _colours = <(String, int)>[
    ('Warm white', 0xFFF7F5EF),
    ('Pure white', 0xFFFFFFFF),
    ('Soft gold', 0xFFFFD580),
    ('Emerald', 0xFF55D6C2),
    ('Sky blue', 0xFF8ED8FF),
    ('Rose', 0xFFFFA6B8),
    ('Amber', 0xFFFFB74D),
    ('Black', 0xFF171A18),
  ];

  Future<int?> _pickColour(BuildContext context, int initial) async {
    var hsv = HSVColor.fromColor(Color(initial));
    final controller = TextEditingController(
      text: initial.toRadixString(16).padLeft(8, '0').substring(2).toUpperCase(),
    );
    String? error;
    try {
      return await showDialog<int>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) {
            void updateHsv(HSVColor value) {
              hsv = value;
              final rgb = value.toColor().toARGB32();
              controller.text = rgb.toRadixString(16).padLeft(8, '0')
                  .substring(2).toUpperCase();
              error = null;
            }

            return AlertDialog(
              title: const Text('Choose font colour'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          color: hsv.toColor(),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Theme.of(context).colorScheme.outline,
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text('Hue'),
                    Slider(
                      value: hsv.hue.clamp(0, 360).toDouble(),
                      min: 0,
                      max: 360,
                      onChanged: (value) => setDialogState(
                        () => updateHsv(hsv.withHue(value)),
                      ),
                    ),
                    const Text('Saturation'),
                    Slider(
                      value: hsv.saturation,
                      onChanged: (value) => setDialogState(
                        () => updateHsv(hsv.withSaturation(value)),
                      ),
                    ),
                    const Text('Brightness'),
                    Slider(
                      value: hsv.value,
                      onChanged: (value) => setDialogState(
                        () => updateHsv(hsv.withValue(value)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: controller,
                      textCapitalization: TextCapitalization.characters,
                      maxLength: 6,
                      decoration: InputDecoration(
                        labelText: 'Hex colour',
                        prefixText: '#',
                        helperText: 'Enter six hexadecimal digits.',
                        errorText: error,
                        counterText: '',
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (value) {
                        final cleaned = value.replaceAll('#', '').trim();
                        final valid = RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(cleaned);
                        setDialogState(() {
                          if (valid) {
                            hsv = HSVColor.fromColor(
                              Color(int.parse('FF$cleaned', radix: 16)),
                            );
                            error = null;
                          } else {
                            error = 'Enter exactly six hexadecimal digits.';
                          }
                        });
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    final cleaned = controller.text.replaceAll('#', '').trim();
                    if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(cleaned)) {
                      setDialogState(
                        () => error = 'Enter exactly six hexadecimal digits.',
                      );
                      return;
                    }
                    Navigator.pop(dialogContext, int.parse('FF$cleaned', radix: 16));
                  },
                  child: const Text('Apply colour'),
                ),
              ],
            );
          },
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(wallpaperSettingsProvider);
    final scheme = Theme.of(context).colorScheme;

    Future<void> update({
      WallpaperTextColorMode? mode,
      int? colour,
      Map<String, int>? textColors,
    }) async {
      await ref.read(wallpaperSettingsProvider.notifier).update(
        (current) => current.copyWith(
          textColorMode: mode,
          textColor: colour,
          textColors: textColors,
        ),
      );
      final result = await refreshActiveWallpaperText(
        ProviderScope.containerOf(context),
      );
      if (!result.ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result.message)),
        );
      }
    }

    Future<void> updateElementColour(String key) async {
      final colour = await _pickColour(
        context,
        settings.textColorFor(key),
      );
      if (colour == null) return;
      await update(
        textColors: {...settings.textColors, key: colour},
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Customize wallpaper fonts'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Choose the colour for every text element on your live wallpaper.',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => context.push('/wallpaper/text-style'),
            icon: const Icon(Icons.text_fields_rounded),
            label: const Text('Customize each element: font, size and colour'),
          ),
          const SizedBox(height: 20),
          SegmentedButton<WallpaperTextColorMode>(
            segments: const [
              ButtonSegment(
                value: WallpaperTextColorMode.intelligent,
                icon: Icon(Icons.auto_awesome_rounded),
                label: Text('Intelligent'),
              ),
              ButtonSegment(
                value: WallpaperTextColorMode.custom,
                icon: Icon(Icons.palette_outlined),
                label: Text('Custom'),
              ),
            ],
            selected: {settings.textColorMode},
            onSelectionChanged: (value) => update(mode: value.first),
          ),
          const SizedBox(height: 12),
          Text(
            settings.textColorMode == WallpaperTextColorMode.intelligent
                ? 'Noor automatically chooses a readable colour for each wallpaper background.'
                : 'This is the shared fallback colour. You can set separate colours for the clock, Gregorian and Hijri dates, Arabic Ayah, translation, reference, prayer names and times, and countdown.',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 24),
          if (settings.textColorMode == WallpaperTextColorMode.custom) ...[
            Text('Global font colour', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              'This is the default colour for Quran text and any element without its own colour.',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final item in _colours)
                  Semantics(
                    button: true,
                    label: item.$1,
                    selected: settings.textColor == item.$2,
                    child: InkWell(
                      onTap: () => update(colour: item.$2),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        width: 76,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: settings.textColor == item.$2
                                ? scheme.primary
                                : scheme.outlineVariant,
                            width: settings.textColor == item.$2 ? 2.5 : 1,
                          ),
                        ),
                        child: Column(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: Color(item.$2),
                                shape: BoxShape.circle,
                                border: Border.all(color: scheme.outlineVariant),
                              ),
                              child: settings.textColor == item.$2
                                  ? Icon(
                                      Icons.check_rounded,
                                      color: Color(item.$2).computeLuminance() > 0.5
                                          ? Colors.black
                                          : Colors.white,
                                    )
                                  : null,
                            ),
                            const SizedBox(height: 6),
                            Text(item.$1, style: const TextStyle(fontSize: 10)),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () async {
                final colour = await _pickColour(context, settings.textColor);
                if (colour != null) await update(colour: colour);
              },
              icon: const Icon(Icons.colorize_rounded),
              label: const Text('Choose global colour'),
            ),
            const SizedBox(height: 24),
            Text('Independent text colours', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              'Set a different colour for each item. Unchanged items continue using the global colour.',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            for (final item in const [
              ('clock', 'Clock'),
              ('gregorianDate', 'Gregorian date'),
              ('hijriDate', 'Hijri date'),
              ('prayerNames', 'Prayer names'),
              ('prayerTimes', 'Prayer times'),
              ('countdown', 'Next-prayer countdown'),
            ])
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(item.$2),
                subtitle: Text(
                  '#${settings.textColorFor(item.$1).toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Color(settings.textColorFor(item.$1)),
                        shape: BoxShape.circle,
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.colorize_rounded),
                  ],
                ),
                onTap: () => updateElementColour(item.$1),
              ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF183B48),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: [
                  Text(
                    '7:11 PM',
                    style: TextStyle(
                      color: Color(settings.textColorFor('clock')),
                      fontSize: 34,
                      fontWeight: FontWeight.w300,
                    ),
                  ),
                  Text(
                    'Wednesday, 30 December 2026',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(settings.textColorFor('gregorianDate')),
                    ),
                  ),
                  Text(
                    '20 Rajab 1448 AH',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(settings.textColorFor('hijriDate')),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'وَقَالَ الَّذِينَ كَفَرُوا',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(settings.textColor),
                      fontSize: 23,
                    ),
                  ),
                  Text(
                    'اور کافروں نے کہا',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(settings.textColor),
                      fontSize: 20,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Al-Furqan 25:4',
                    style: TextStyle(
                      color: Color(settings.textColor),
                    ),
                  ),
                  Text(
                    'Fajr in 10h 23m',
                    style: TextStyle(
                      color: Color(settings.textColorFor('countdown')),
                    ),
                  ),
                  Text(
                    'Fajr     Dhuhr     Asr     Maghrib     Isha',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(settings.textColorFor('prayerNames')),
                    ),
                  ),
                  Text(
                    '5:12 AM   12:30 PM   3:45 PM   5:20 PM   7:00 PM',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(settings.textColorFor('prayerTimes')),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Preview only. The wallpaper background and layout are not changed.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: () => update(
              mode: WallpaperTextColorMode.intelligent,
              colour: const WallpaperSettings().textColor,
            ),
            icon: const Icon(Icons.restart_alt_rounded),
            label: const Text('Restore intelligent colours'),
          ),
        ],
      ),
    );
  }
}
