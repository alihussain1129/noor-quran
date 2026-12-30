import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/storage/prefs.dart';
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
    var hex = initial.toRadixString(16).padLeft(8, '0').substring(2).toUpperCase();
    final controller = TextEditingController(text: hex);
    String? error;
    try {
      return await showDialog<int>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) {
            void syncHex(HSVColor value) {
              hsv = value;
              hex = value.toColor().toARGB32().toRadixString(16)
                  .padLeft(8, '0').substring(2).toUpperCase();
              controller.value = TextEditingValue(
                text: hex,
                selection: TextSelection.collapsed(offset: hex.length),
              );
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
                    const SizedBox(height: 20),
                    const Text('Hue'),
                    Slider(
                      value: hsv.hue,
                      min: 0,
                      max: 360,
                      onChanged: (v) => setDialogState(
                        () => syncHex(hsv.withHue(v)),
                      ),
                    ),
                    const Text('Saturation'),
                    Slider(
                      value: hsv.saturation,
                      onChanged: (v) => setDialogState(
                        () => syncHex(hsv.withSaturation(v)),
                      ),
                    ),
                    const Text('Brightness'),
                    Slider(
                      value: hsv.value,
                      onChanged: (v) => setDialogState(
                        () => syncHex(hsv.withValue(v)),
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
                        helperText: 'Enter any six-digit RGB colour.',
                        errorText: error,
                        counterText: '',
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (value) {
                        final cleaned = value.replaceAll('#', '').trim();
                        if (RegExp(r'^[0-9a-fA-F]{6}    final settings = ref.watch(wallpaperSettingsProvider);
    final scheme = Theme.of(context).colorScheme;

    Future<void> update({
      WallpaperTextColorMode? mode,
      int? colour,
    }) async {
      await ref.read(wallpaperSettingsProvider.notifier).update(
        (current) => current.copyWith(
          textColorMode: mode,
          textColor: colour,
        ),
      );
      final prefs = ref.read(sharedPrefsProvider);
      if (prefs.getBool(kAutoEnabledKey) ?? false) {
        await runAutoWallpaper(
          ProviderScope.containerOf(context),
          force: true,
          advance: true,
        );
      }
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
                : 'Your selected colour is used consistently for the clock, dates, Ayat, translation, reference, countdown and prayer timetable.',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 24),
          if (settings.textColorMode == WallpaperTextColorMode.custom) ...[
            Text('Font colour', style: Theme.of(context).textTheme.titleMedium),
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
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () async {
                final colour = await _pickColour(context, settings.textColor);
                if (colour != null) await update(colour: colour);
              },
              icon: const Icon(Icons.colorize_rounded),
              label: const Text('Choose any colour'),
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
                      color: Color(settings.textColor),
                      fontSize: 34,
                      fontWeight: FontWeight.w300,
                    ),
                  ),
                  Text(
                    'Wednesday, 30 December 2026  •  20 Rajab 1448 AH',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(settings.textColor)),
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
                    'Al-Furqan 25:4  •  Fajr in 10h 23m',
                    style: TextStyle(color: Color(settings.textColor)),
                  ),
                  Text(
                    'Fajr     Dhuhr     Asr     Maghrib     Isha',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(settings.textColor)),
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
).hasMatch(cleaned)) {
                          setDialogState(() {
                            hex = cleaned.toUpperCase();
                            hsv = HSVColor.fromColor(
                              Color(int.parse('FF$hex', radix: 16)),
                            );
                            error = null;
                          });
                        } else {
                          setDialogState(() {
                            error = 'Enter exactly six hexadecimal digits.';
                          });
                        }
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
                    if (!RegExp(r'^[0-9a-fA-F]{6}    final settings = ref.watch(wallpaperSettingsProvider);
    final scheme = Theme.of(context).colorScheme;

    Future<void> update({
      WallpaperTextColorMode? mode,
      int? colour,
    }) async {
      await ref.read(wallpaperSettingsProvider.notifier).update(
        (current) => current.copyWith(
          textColorMode: mode,
          textColor: colour,
        ),
      );
      final prefs = ref.read(sharedPrefsProvider);
      if (prefs.getBool(kAutoEnabledKey) ?? false) {
        await runAutoWallpaper(
          ProviderScope.containerOf(context),
          force: true,
          advance: true,
        );
      }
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
                : 'Your selected colour is used consistently for the clock, dates, Ayat, translation, reference, countdown and prayer timetable.',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 24),
          if (settings.textColorMode == WallpaperTextColorMode.custom) ...[
            Text('Font colour', style: Theme.of(context).textTheme.titleMedium),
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
                      color: Color(settings.textColor),
                      fontSize: 34,
                      fontWeight: FontWeight.w300,
                    ),
                  ),
                  Text(
                    'Wednesday, 30 December 2026  •  20 Rajab 1448 AH',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(settings.textColor)),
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
                    'Al-Furqan 25:4  •  Fajr in 10h 23m',
                    style: TextStyle(color: Color(settings.textColor)),
                  ),
                  Text(
                    'Fajr     Dhuhr     Asr     Maghrib     Isha',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(settings.textColor)),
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
).hasMatch(cleaned)) {
                      setDialogState(
                        () => error = 'Enter exactly six hexadecimal digits.',
                      );
                      return;
                    }
                    Navigator.pop(
                      dialogContext,
                      int.parse('FF$cleaned', radix: 16),
                    );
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
    }) async {
      await ref.read(wallpaperSettingsProvider.notifier).update(
        (current) => current.copyWith(
          textColorMode: mode,
          textColor: colour,
        ),
      );
      final prefs = ref.read(sharedPrefsProvider);
      if (prefs.getBool(kAutoEnabledKey) ?? false) {
        await runAutoWallpaper(
          ProviderScope.containerOf(context),
          force: true,
          advance: true,
        );
      }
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
                : 'Your selected colour is used consistently for the clock, dates, Ayat, translation, reference, countdown and prayer timetable.',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 24),
          if (settings.textColorMode == WallpaperTextColorMode.custom) ...[
            Text('Font colour', style: Theme.of(context).textTheme.titleMedium),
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
                      color: Color(settings.textColor),
                      fontSize: 34,
                      fontWeight: FontWeight.w300,
                    ),
                  ),
                  Text(
                    'Wednesday, 30 December 2026  •  20 Rajab 1448 AH',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(settings.textColor)),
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
                    'Al-Furqan 25:4  •  Fajr in 10h 23m',
                    style: TextStyle(color: Color(settings.textColor)),
                  ),
                  Text(
                    'Fajr     Dhuhr     Asr     Maghrib     Isha',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(settings.textColor)),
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
