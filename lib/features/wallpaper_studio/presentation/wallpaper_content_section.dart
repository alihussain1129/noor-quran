import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../quran/data/tafseer_blocks_providers.dart';
import '../../quran/data/translation_providers.dart';
import '../data/ayah_display_mode.dart';
import '../data/wallpaper_settings.dart';
import 'widgets/wallpaper_ayah_preview.dart';

/// Content, translation, Tafseer, text look, panel, presets and a live preview.
/// It does not know how settings are stored: it reads [settings] and reports
/// every change through [onChanged].
class WallpaperContentSection extends ConsumerWidget {
  const WallpaperContentSection({
    super.key,
    required this.settings,
    required this.onChanged,
  });

  final WallpaperSettings settings;
  final ValueChanged<WallpaperSettings> onChanged;

  Widget _head(BuildContext context, String t) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 20, 12, 8),
    child: Row(
      children: [
        Container(
          width: 3,
          height: 17,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 9),
        Text(
          t,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.15,
          ),
        ),
      ],
    ),
  );

  Widget _slider(
    BuildContext context,
    String label,
    double v,
    double lo,
    double hi,
    ValueChanged<double> cb,
  ) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
            ),
            Text(v.toStringAsFixed(2), style: Theme.of(context).textTheme.labelMedium?.copyWith(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w800)),
          ],
        ),
        Slider(
          value: v.clamp(lo, hi).toDouble(),
          min: lo,
          max: hi,
          onChanged: cb,
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = settings;
    final problem = ayahConfigProblem(s);
    final mode = ayahDisplayModeOf(s);
    final err = TextStyle(color: Theme.of(context).colorScheme.error);

    final translationPacks = ref.watch(translationPacksProvider);
    final tafseerPacks = ref.watch(tafseerBlocksPacksProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _head(context, 'Content'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 8,
            children: [
              for (final m in AyahDisplayMode.values)
                if (m != AyahDisplayMode.custom)
                  ChoiceChip(
                    label: Text(ayahDisplayModeLabel(m)),
                    selected: mode == m,
                    onSelected: (_) => onChanged(applyAyahDisplayMode(s, m)),
                  ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Column(
            children: [
              SwitchListTile(
                dense: true,
                visualDensity: VisualDensity.compact,
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                title: const Text('Arabic Quran'),
                value: s.showArabic,
                onChanged: (v) => onChanged(s.copyWith(showArabic: v)),
              ),
              SwitchListTile(
                dense: true,
                visualDensity: VisualDensity.compact,
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                title: const Text('Urdu Tarjuma'),
                value: s.showTranslation,
                onChanged: (v) => onChanged(s.copyWith(showTranslation: v)),
              ),
              SwitchListTile(
                dense: true,
                visualDensity: VisualDensity.compact,
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                title: const Text('Tafseer'),
                value: s.showTafseer,
                onChanged: (v) => onChanged(s.copyWith(showTafseer: v)),
              ),
            ],
          ),
        ),
        if (problem != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(problem, style: err),
          ),

        _head(context, 'Translation'),
        translationPacks.when(
          loading: () => const LinearProgressIndicator(),
          error: (e, st) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text('Translations could not be loaded.', style: err),
          ),
          data: (packs) {
            if (packs.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text('No translation is installed.', style: err),
              );
            }
            final ids = packs.map((p) => p.id).toList();
            final current = ids.contains(s.translationPackId)
                ? s.translationPackId
                : null;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: DropdownButton<String>(
                isExpanded: true,
                value: current,
                hint: const Text('Automatic (first installed)'),
                items: [
                  for (final p in packs)
                    DropdownMenuItem<String>(
                      value: p.id,
                      child: Text(
                        '${p.title} — ${p.translator} (${p.language})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (id) {
                  if (id == null) return;
                  final pack = packs.firstWhere((p) => p.id == id);
                  onChanged(
                    s.copyWith(
                      translationPackId: id,
                      translationLang: pack.language == 'ur'
                          ? TranslationLang.urdu
                          : TranslationLang.english,
                    ),
                  );
                },
              ),
            );
          },
        ),

        _head(context, 'Tafseer edition'),
        tafseerPacks.when(
          loading: () => const LinearProgressIndicator(),
          error: (e, st) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text('Tafseer could not be loaded.', style: err),
          ),
          data: (packs) {
            if (packs.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'No approved Tafseer is installed in this build, so the '
                  'wallpaper cannot show Tafseer.',
                  style: err,
                ),
              );
            }
            final ids = packs.map((p) => p.id).toList();
            final current = ids.contains(s.tafseerPackId)
                ? s.tafseerPackId
                : packs.first.id;
            final cur = packs.firstWhere((p) => p.id == current);
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButton<String>(
                    isExpanded: true,
                    value: current,
                    items: [
                      for (final p in packs)
                        DropdownMenuItem<String>(
                          value: p.id,
                          child: Text('${p.title} — ${p.author}'),
                        ),
                    ],
                    onChanged: (id) {
                      if (id != null) onChanged(s.copyWith(tafseerPackId: id));
                    },
                  ),
                  Text(
                    cur.attribution,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            );
          },
        ),

        _head(context, 'Text appearance'),
        _slider(
          context,
          'Arabic size',
          s.arabicScale,
          WallpaperSettings.minTextScale,
          WallpaperSettings.maxTextScale,
          (v) => onChanged(s.copyWith(arabicScale: v)),
        ),
        _slider(
          context,
          'Urdu size',
          s.translationScale,
          WallpaperSettings.minTextScale,
          WallpaperSettings.maxTextScale,
          (v) => onChanged(s.copyWith(translationScale: v)),
        ),
        _slider(
          context,
          'Tafseer size',
          s.tafseerScale,
          WallpaperSettings.minTextScale,
          WallpaperSettings.maxTextScale,
          (v) => onChanged(s.copyWith(tafseerScale: v)),
        ),
        _slider(
          context,
          'Arabic line spacing',
          s.arabicSpacing,
          WallpaperSettings.minLineSpacing,
          WallpaperSettings.maxLineSpacing,
          (v) => onChanged(s.copyWith(arabicSpacing: v)),
        ),
        _slider(
          context,
          'Urdu line spacing',
          s.translationSpacing,
          WallpaperSettings.minLineSpacing,
          WallpaperSettings.maxLineSpacing,
          (v) => onChanged(s.copyWith(translationSpacing: v)),
        ),
        _slider(
          context,
          'Tafseer line spacing',
          s.tafseerSpacing,
          WallpaperSettings.minLineSpacing,
          WallpaperSettings.maxLineSpacing,
          (v) => onChanged(s.copyWith(tafseerSpacing: v)),
        ),
        _slider(
          context,
          'Content spacing',
          s.contentSpacing,
          WallpaperSettings.minContentSpacing,
          WallpaperSettings.maxContentSpacing,
          (v) => onChanged(s.copyWith(contentSpacing: v)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SegmentedButton<WallpaperAlign>(
            segments: const [
              ButtonSegment(value: WallpaperAlign.start, label: Text('Start')),
              ButtonSegment(
                value: WallpaperAlign.center,
                label: Text('Center'),
              ),
              ButtonSegment(value: WallpaperAlign.end, label: Text('End')),
            ],
            selected: {s.contentAlign},
            onSelectionChanged: (v) =>
                onChanged(s.copyWith(contentAlign: v.first)),
          ),
        ),

        _head(context, 'Text background'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 8,
            children: [
              for (final e in const {
                TextPanel.none: 'Transparent',
                TextPanel.subtle: 'Subtle panel',
                TextPanel.cream: 'Cream panel',
                TextPanel.dark: 'Dark panel',
              }.entries)
                ChoiceChip(
                  label: Text(e.value),
                  selected: s.panel == e.key,
                  onSelected: (_) => onChanged(s.copyWith(panel: e.key)),
                ),
            ],
          ),
        ),

        _head(context, 'Presets'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 8,
            children: [
              for (final p in ayahPresets)
                ActionChip(
                  label: Text(p.name),
                  onPressed: () => onChanged(p.apply(s)),
                ),
            ],
          ),
        ),

        _head(context, 'Preview'),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: WallpaperAyahPreview(settings: s),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

