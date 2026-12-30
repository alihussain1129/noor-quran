import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../home/data/daily_ayah.dart';
import '../../../quran/data/quran_providers.dart';
import '../../data/wallpaper_backgrounds.dart';
import '../../data/wallpaper_ayah_bundle.dart';
import '../../data/wallpaper_image_renderer.dart';
import '../../data/wallpaper_settings.dart';
import '../scenery_painter.dart';

class _WallpaperPreviewResult {
  const _WallpaperPreviewResult({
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

class WallpaperAyahPreview extends StatefulWidget {
  const WallpaperAyahPreview({required this.settings});
  final WallpaperSettings settings;

  @override
  State<WallpaperAyahPreview> createState() => WallpaperAyahPreviewState();
}

class WallpaperAyahPreviewState extends State<WallpaperAyahPreview> {
  int? _surah;
  int? _ayah;
  late Future<_WallpaperPreviewResult> _future;

  @override
  void initState() {
    super.initState();
    _future = _build();
  }

  @override
  void didUpdateWidget(covariant WallpaperAyahPreview old) {
    super.didUpdateWidget(old);
    if (old.settings != widget.settings) {
      setState(() => _future = _build());
    }
  }

  Future<_WallpaperPreviewResult> _build() async {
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
      return const _WallpaperPreviewResult(error: 'This ayah could not be loaded.');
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
      final previewSettings = s.copyWith(
        textColor: s.textColorMode == WallpaperTextColorMode.custom
            ? s.textColor
            : adaptiveColor.toARGB32(),
      );
      final png = await renderAyahLayer(
        bundle: bundle,
        settings: previewSettings,
        width: 540,
        height: 1170,
        onNotice: notices.add,
      );
      return _WallpaperPreviewResult(png: png, issues: bundle.issues, notices: notices);
    } catch (_) {
      return _WallpaperPreviewResult(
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
    return FutureBuilder<_WallpaperPreviewResult>(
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

