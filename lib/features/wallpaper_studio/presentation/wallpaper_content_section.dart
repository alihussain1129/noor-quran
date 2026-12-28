import '../data/wallpaper_backgrounds.dart';
import 'scenery_painter.dart';

import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../home/data/daily_ayah.dart';
import '../../quran/data/quran_providers.dart';
import '../../quran/data/tafseer_blocks_providers.dart';
import '../../quran/data/translation_providers.dart';
import '../data/ayah_display_mode.dart';
import '../data/wallpaper_ayah_bundle.dart';
import '../data/wallpaper_settings.dart';
import '../data/wallpaper_image_renderer.dart';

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
    padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
    child: Text(t, style: Theme.of(context).textTheme.titleMedium),
  );

  Widget _slider(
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
        Text('$label: ${v.toStringAsFixed(2)}'),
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
        SwitchListTile(
          title: const Text('Arabic Quran'),
          value: s.showArabic,
          onChanged: (v) => onChanged(s.copyWith(showArabic: v)),
        ),
        SwitchListTile(
          title: const Text('Urdu Tarjuma'),
          value: s.showTranslation,
          onChanged: (v) => onChanged(s.copyWith(showTranslation: v)),
        ),
        SwitchListTile(
          title: const Text('Tafseer'),
          value: s.showTafseer,
          onChanged: (v) => onChanged(s.copyWith(showTafseer: v)),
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
          'Arabic size',
          s.arabicScale,
          WallpaperSettings.minTextScale,
          WallpaperSettings.maxTextScale,
          (v) => onChanged(s.copyWith(arabicScale: v)),
        ),
        _slider(
          'Urdu size',
          s.translationScale,
          WallpaperSettings.minTextScale,
          WallpaperSettings.maxTextScale,
          (v) => onChanged(s.copyWith(translationScale: v)),
        ),
        _slider(
          'Tafseer size',
          s.tafseerScale,
          WallpaperSettings.minTextScale,
          WallpaperSettings.maxTextScale,
          (v) => onChanged(s.copyWith(tafseerScale: v)),
        ),
        _slider(
          'Arabic line spacing',
          s.arabicSpacing,
          WallpaperSettings.minLineSpacing,
          WallpaperSettings.maxLineSpacing,
          (v) => onChanged(s.copyWith(arabicSpacing: v)),
        ),
        _slider(
          'Urdu line spacing',
          s.translationSpacing,
          WallpaperSettings.minLineSpacing,
          WallpaperSettings.maxLineSpacing,
          (v) => onChanged(s.copyWith(translationSpacing: v)),
        ),
        _slider(
          'Tafseer line spacing',
          s.tafseerSpacing,
          WallpaperSettings.minLineSpacing,
          WallpaperSettings.maxLineSpacing,
          (v) => onChanged(s.copyWith(tafseerSpacing: v)),
        ),
        _slider(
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
            child: _AyahPreview(settings: s),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

class _PreviewResult {
  const _PreviewResult({
    this.png,
    this.error,
    this.issues = const [],
    this.notices = const [],
  });
  final Uint8List? png;
  final String? error;
  final List<String> issues;
  final List<String> notices;
}

class _AyahPreview extends StatefulWidget {
  const _AyahPreview({required this.settings});
  final WallpaperSettings settings;

  @override
  State<_AyahPreview> createState() => _AyahPreviewState();
}

class _AyahPreviewState extends State<_AyahPreview> {
  int? _surah;
  int? _ayah;
  late Future<_PreviewResult> _future;

  @override
  void initState() {
    super.initState();
    _future = _build();
  }

  @override
  void didUpdateWidget(covariant _AyahPreview old) {
    super.didUpdateWidget(old);
    if (old.settings != widget.settings) {
      setState(() => _future = _build());
    }
  }

  Future<_PreviewResult> _build() async {
    final container = ProviderScope.containerOf(context, listen: false);
    final s = widget.settings;
    final pick = dailyAyahFor(DateTime.now());
    final surah = _surah ?? pick.surah;
    final ayah = _ayah ?? pick.ayah;
    final bundle = await loadAyahBundleFor(
      container: container,
      settings: s,
      surah: surah,
      ayah: ayah,
    );
    if (bundle == null) {
      return const _PreviewResult(error: 'This ayah could not be loaded.');
    }
    final notices = <String>[];
    try {
      final backgroundIndex = backgroundIndexFor(s.backgroundId);
      Color adaptiveColor = Color(s.textColor);
      if (backgroundIndex != null) {
        final background = wallpaperBackgrounds[backgroundIndex];
        if (background.scenery != null) {
          final backgroundPng = await renderSceneryPng(
            background.scenery!,
            width: 540,
            height: 1170,
          );
          adaptiveColor = await adaptiveWallpaperTextColor(
            backgroundPng,
            width: 540,
            height: 1170,
            blackOverlayOpacity: s.overlayOpacity,
          );
        } else {
          adaptiveColor = adaptiveWallpaperTextColorForColor(
            Color.lerp(background.top, background.bottom, 0.54)!,
            blackOverlayOpacity: s.overlayOpacity,
          );
        }
      }
      final previewSettings = s.copyWith(textColor: adaptiveColor.toARGB32());
      final png = await renderAyahLayer(
        bundle: bundle,
        settings: previewSettings,
        width: 540,
        height: 1170,
        onNotice: notices.add,
      );
      return _PreviewResult(png: png, issues: bundle.issues, notices: notices);
    } catch (_) {
      return _PreviewResult(
        error: 'The chosen content does not fit. Lower a font size.',
        issues: bundle.issues,
      );
    }
  }

  Future<void> _another() async {
    final container = ProviderScope.containerOf(context, listen: false);
    final surah = Random().nextInt(114) + 1;
    final list = await container.read(surahAyahsProvider(surah).future);
    if (list.isEmpty || !mounted) return;
    final a = list[Random().nextInt(list.length)];
    setState(() {
      _surah = a.surah;
      _ayah = a.number;
      _future = _build();
    });
  }

  String _noticeText(String code) => switch (code) {
    'tafseer-trimmed' =>
      'Tafseer is long: only whole sentences that fit are shown.',
    'tafseer-omitted' => 'Tafseer is too long to fit and is left out.',
    _ => code,
  };

  Widget _previewBackground(String id) {
    final bg = wallpaperBackgrounds[backgroundIndexFor(id) ?? 0];
    final scene = bg.scenery;
    if (scene != null) return CustomPaint(painter: SceneryPainter(scene));
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [bg.top, bg.bottom],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final overlay = widget.settings.overlayOpacity;
    final errStyle = TextStyle(color: Theme.of(context).colorScheme.error);
    return FutureBuilder<_PreviewResult>(
      future: _future,
      builder: (context, snap) {
        final r = snap.data;
        final png = r?.png;
        return Column(
          children: [
            AspectRatio(
              aspectRatio: 540 / 1170,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _previewBackground(widget.settings.backgroundId),
                    ColoredBox(color: Colors.black.withValues(alpha: overlay)),
                    if (png != null)
                      Image.memory(
                        png,
                        fit: BoxFit.fill,
                        gaplessPlayback: true,
                      ),
                    if (r == null)
                      const Center(child: CircularProgressIndicator()),
                  ],
                ),
              ),
            ),
            if (r?.error != null) Text(r!.error!, style: errStyle),
            for (final m in r?.issues ?? const <String>[])
              Text(m, style: errStyle),
            for (final m in r?.notices ?? const <String>[])
              Text(_noticeText(m)),
            TextButton.icon(
              onPressed: _another,
              icon: const Icon(Icons.shuffle),
              label: const Text('Try another ayah'),
            ),
          ],
        );
      },
    );
  }
}
