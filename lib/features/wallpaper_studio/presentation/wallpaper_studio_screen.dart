import 'dart:async';

import '../data/live_destination.dart';
import 'live_destination_sheet.dart';

import 'package:async_wallpaper/async_wallpaper.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../../quran/data/quran_providers.dart';
import '../../quran/data/surah_meta_data.dart';
import '../../quran/presentation/quran_text_style.dart';
import '../data/wallpaper_renderer.dart';
import '../data/wallpaper_backgrounds.dart';
import '../data/live_wallpaper_channel.dart';
import '../data/hadith_wallpaper_snapshot.dart';
import '../data/debug_hadith_fixture.dart';
import '../data/live_wallpaper_publisher.dart';
import '../data/wallpaper_content.dart';
import '../data/wallpaper_saver.dart';
import '../data/wallpaper_setter.dart';
import '../data/wallpaper_text.dart';
import 'scenery_painter.dart';

typedef _Bg = WallpaperBackground;

const _backgrounds = wallpaperBackgrounds;

class WallpaperStudioScreen extends ConsumerStatefulWidget {
  const WallpaperStudioScreen({super.key});

  @override
  ConsumerState<WallpaperStudioScreen> createState() =>
      _WallpaperStudioScreenState();
}

class _WallpaperStudioScreenState extends ConsumerState<WallpaperStudioScreen> {
  final _canvasKey = GlobalKey();
  int _surah = 1;
  int _ayah = 1;
  int _bg = 0;
  bool _saving = false;

  Future<void> _save(String text, int ayah) async {
    final messenger = ScaffoldMessenger.of(context);
    final l = AppLocalizations.of(context);
    setState(() => _saving = true);
    try {
      final bg = _backgrounds[_bg];
      final png = await renderWallpaperPng(
        WallpaperSpec(
          width: 1080,
          height: 2340,
          top: bg.top,
          bottom: bg.bottom,
          text: bg.text,
          accent: bg.accent,
          scenery: bg.scenery,
          arabic: text,
          reference: '$_surah:$ayah',
        ),
      );
      await saveWallpaperPng(png);
      messenger.showSnackBar(SnackBar(content: Text(l.wallpaperSaved)));
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(l.wallpaperSaveFailed)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _chooseTarget(String text, int ayah) async {
    final l = AppLocalizations.of(context);
    final target = await showModalBottomSheet<WallpaperTarget>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              selected: true,
              leading: const Icon(Icons.lock_rounded),
              title: Text(l.wallpaperLock),
              onTap: () => Navigator.pop(ctx, WallpaperTarget.lock),
            ),
            ListTile(
              leading: const Icon(Icons.home_rounded),
              title: Text(l.wallpaperHome),
              onTap: () => Navigator.pop(ctx, WallpaperTarget.home),
            ),
            ListTile(
              leading: const Icon(Icons.smartphone_rounded),
              title: Text(l.wallpaperBoth),
              onTap: () => Navigator.pop(ctx, WallpaperTarget.both),
            ),
          ],
        ),
      ),
    );
    if (target == null || !mounted) return;
    await _setNow(text, ayah, target);
  }

  Future<void> _setNow(String text, int ayah, WallpaperTarget target) async {
    final messenger = ScaffoldMessenger.of(context);
    final l = AppLocalizations.of(context);
    final screen = View.of(context).physicalSize;
    final scale = screen.width > 1440 ? 1440 / screen.width : 1.0;
    final width = (screen.width * scale).round();
    final height = (screen.height * scale).round();
    setState(() => _saving = true);
    try {
      final bg = _backgrounds[_bg];
      final png = await renderWallpaperPng(
        WallpaperSpec(
          width: width,
          height: height,
          top: bg.top,
          bottom: bg.bottom,
          text: bg.text,
          accent: bg.accent,
          scenery: bg.scenery,
          arabic: text,
          reference: '$_surah:$ayah',
        ),
      );
      final applied = await setWallpaperPng(png, target);
      messenger.showSnackBar(
        SnackBar(
          content: Text(applied ? l.wallpaperSetDone : l.wallpaperSetFailed),
        ),
      );
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(l.wallpaperSetFailed)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Debug builds only. Publishes one clearly synthetic hadith so the
  /// Android layer path can be checked on a device. Not real content.
  Future<void> _debugPublishHadith() async {
    final messenger = ScaffoldMessenger.of(context);
    final screen = View.of(context).physicalSize;
    final scale = screen.width > 1080 ? 1080 / screen.width : 1.0;
    final width = (screen.width * scale).round();
    final height = (screen.height * scale).round();
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    setState(() => _saving = true);
    var ok = false;
    try {
      final snapshot = await ref.read(wallpaperSnapshotProvider(day).future);
      final content = debugHadithFixture();
      ok = await publishLiveContent(
        snapshot: withHadithContent(snapshot, content),
        width: width,
        height: height,
      );
      if (ok && !await isLiveWallpaperActive()) await openLivePicker();
    } catch (_) {
      ok = false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          ok ? 'Debug hadith published.' : 'Debug hadith publish FAILED.',
        ),
      ),
    );
  }

  Future<void> _applyLive(String text, int ayah) async {
    final messenger = ScaffoldMessenger.of(context);
    final l = AppLocalizations.of(context);
    final before = await liveWallpaperTargets();
    if (!mounted) return;
    final picked = await showLiveDestinationSheet(context, before);
    if (picked == null || !mounted) return;
    final destination = picked;
    if (liveSupportFor(destination, before) == LiveSupport.staticFallbackOnly) {
      // This device cannot apply a live wallpaper to the lock screen alone.
      // Apply the generated still image directly to the lock screen instead.
      await _setNow(text, ayah, WallpaperTarget.lock);
      return;
    }
    final screen = View.of(context).physicalSize;
    final scale = screen.width > 1080 ? 1080 / screen.width : 1.0;
    final width = (screen.width * scale).round();
    final height = (screen.height * scale).round();
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    setState(() => _saving = true);
    var ok = false;
    try {
      final snapshot = await ref.read(wallpaperSnapshotProvider(day).future);
      final scene = _backgrounds[_bg].scenery;
      final scenePng = scene == null
          ? null
          : await renderSceneryPng(scene, width: width, height: height);
      ok =
          await saveLiveBackground(scenePng) &&
          await publishLiveContent(
            snapshot: snapshot,
            width: width,
            height: height,
            backgroundPng: scenePng,
          ) &&
          await openLivePicker();
    } catch (_) {
      ok = false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (!ok) {
      messenger.showSnackBar(SnackBar(content: Text(l.wallpaperLiveFailed)));
      return;
    }
    await _verifyAfterPicker(destination);
  }

  /// Waits for the person to come back from Android's preview, then reports
  /// what Android says is actually set.
  Future<void> _verifyAfterPicker(LiveDestination requested) async {
    final returned = Completer<void>();
    final listener = AppLifecycleListener(
      onResume: () {
        if (!returned.isCompleted) returned.complete();
      },
    );
    try {
      await returned.future.timeout(
        const Duration(minutes: 5),
        onTimeout: () {},
      );
    } finally {
      listener.dispose();
    }
    if (!mounted) return;
    final after = await liveWallpaperTargets();
    if (!mounted) return;
    await showLiveOutcomeDialog(context, verifyLiveOutcome(requested, after));
  }

  Widget _stepper({
    required String label,
    required VoidCallback? onMinus,
    required VoidCallback? onPlus,
    required Key minusKey,
    required Key plusKey,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          key: minusKey,
          onPressed: onMinus,
          icon: const Icon(Icons.remove_rounded),
        ),
        SizedBox(
          width: 130,
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        IconButton(
          key: plusKey,
          onPressed: onPlus,
          icon: const Icon(Icons.add_rounded),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final ayahs = ref.watch(surahAyahsProvider(_surah));
    final bismillah = ref
        .watch(bismillahProvider)
        .maybeWhen<String?>(data: (v) => v, orElse: () => null);
    final count = surahMetaData[_surah - 1].ayahs;
    final ayah = _ayah.clamp(1, count);

    final text = ayahs.maybeWhen<String?>(
      data: (list) {
        for (final a in list) {
          if (a.number == ayah) {
            return wallpaperAyahText(
              surah: a.surah,
              ayah: a.number,
              stored: a.text,
              bismillah: bismillah,
            );
          }
        }
        return null;
      },
      orElse: () => null,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          l.wallpaperStudio,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 24),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(NoorSpacing.md),
        children: [
          Center(
            child: SizedBox(
              width: 240,
              child: AspectRatio(
                aspectRatio: 360 / 780,
                child: text == null
                    ? Center(
                        child: ayahs.isLoading
                            ? const CircularProgressIndicator()
                            : Text(
                                l.wallpaperNeedQuran,
                                textAlign: TextAlign.center,
                                style: TextStyle(color: cs.onSurfaceVariant),
                              ),
                      )
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: FittedBox(
                          child: SizedBox(
                            width: 360,
                            height: 780,
                            child: RepaintBoundary(
                              key: _canvasKey,
                              child: _Canvas(
                                bg: _backgrounds[_bg],
                                text: text,
                                reference: '$_surah:$ayah',
                              ),
                            ),
                          ),
                        ),
                      ),
              ),
            ),
          ),
          const SizedBox(height: NoorSpacing.md),
          _stepper(
            label: '${l.wallpaperSurah} $_surah',
            minusKey: const Key('surah-prev'),
            plusKey: const Key('surah-next'),
            onMinus: _surah > 1
                ? () => setState(() {
                    _surah--;
                    _ayah = 1;
                  })
                : null,
            onPlus: _surah < 114
                ? () => setState(() {
                    _surah++;
                    _ayah = 1;
                  })
                : null,
          ),
          _stepper(
            label: '${l.wallpaperAyah} $ayah',
            minusKey: const Key('ayah-prev'),
            plusKey: const Key('ayah-next'),
            onMinus: ayah > 1 ? () => setState(() => _ayah = ayah - 1) : null,
            onPlus: ayah < count
                ? () => setState(() => _ayah = ayah + 1)
                : null,
          ),
          const SizedBox(height: NoorSpacing.sm),
          Text(
            l.wallpaperBackground,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: cs.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: NoorSpacing.sm),
          Wrap(
            alignment: WrapAlignment.center,
            runSpacing: 8,
            children: [
              for (var i = 0; i < _backgrounds.length; i++)
                GestureDetector(
                  key: Key('bg-$i'),
                  onTap: () => setState(() => _bg = i),
                  child: Container(
                    width: 44,
                    height: 44,
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [_backgrounds[i].top, _backgrounds[i].bottom],
                      ),
                      border: Border.all(
                        color: i == _bg ? cs.primary : cs.outlineVariant,
                        width: i == _bg ? 3 : 1,
                      ),
                    ),
                    child: _backgrounds[i].scenery == null
                        ? null
                        : ClipOval(
                            child: CustomPaint(
                              painter: SceneryPainter(_backgrounds[i].scenery!),
                            ),
                          ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: NoorSpacing.lg),
          FilledButton.icon(
            onPressed: (text == null || _saving)
                ? null
                : () => _save(text, ayah),
            icon: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download_rounded),
            label: Text(l.wallpaperSave),
          ),
          const SizedBox(height: NoorSpacing.sm),
          OutlinedButton.icon(
            onPressed: (text == null || _saving)
                ? null
                : () => _chooseTarget(text, ayah),
            icon: const Icon(Icons.wallpaper_rounded),
            label: Text(l.wallpaperSet),
          ),
          const SizedBox(height: NoorSpacing.sm),
          FilledButton.tonalIcon(
            onPressed: (text == null || _saving)
                ? null
                : () => _applyLive(text, ayah),
            icon: const Icon(Icons.auto_awesome_rounded),
            label: Text(l.wallpaperLive),
          ),
          if (kDebugMode) ...[
            const SizedBox(height: NoorSpacing.sm),
            TextButton.icon(
              onPressed: _saving ? null : _debugPublishHadith,
              icon: const Icon(Icons.bug_report_rounded),
              label: const Text('DEBUG: publish test hadith'),
            ),
          ],
        ],
      ),
    );
  }
}

class _Canvas extends StatelessWidget {
  const _Canvas({
    required this.bg,
    required this.text,
    required this.reference,
  });
  final _Bg bg;
  final String text;
  final String reference;

  @override
  Widget build(BuildContext context) {
    final scene = bg.scenery;
    if (scene == null) return _framed(true);
    return CustomPaint(painter: SceneryPainter(scene), child: _framed(false));
  }

  Widget _framed(bool plain) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: plain
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [bg.top, bg.bottom],
              )
            : null,
      ),
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: bg.scenery == null
                ? null
                : Colors.black.withValues(alpha: 0.38),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: bg.accent.withValues(alpha: 0.5),
              width: 1.5,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 48),
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(
                        width: 248,
                        child: Text(
                          text,
                          textAlign: TextAlign.center,
                          textDirection: TextDirection.rtl,
                          style: uthmaniQuranStyle(
                            size: 30,
                            height: 2.0,
                          ).copyWith(color: bg.text),
                        ),
                      ),
                    ),
                  ),
                ),
                Text(
                  reference,
                  style: TextStyle(
                    color: bg.accent,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
