import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/storage/prefs.dart';
import '../../prayer/data/prayer_settings.dart';
import '../../more/data/islamic_calendar.dart';
import '../data/hadith_library.dart';
import '../data/hadith_source.dart';
import '../data/live_wallpaper_channel.dart';
import '../data/wallpaper_auto_engine.dart';
import '../data/wallpaper_auto_worker.dart';
import '../data/builtin_wallpaper_catalog.dart';
import '../data/wallpaper_library.dart';
import '../data/wallpaper_settings.dart';
import '../data/wallpaper_settings_store.dart';
import 'wallpaper_library_screen.dart';
import 'wallpaper_content_section.dart';
import 'widgets/wallpaper_auto_photo_group.dart';
import 'widgets/wallpaper_content_mode_section.dart';
import 'widgets/wallpaper_rotation_section.dart';
import 'widgets/wallpaper_special_occasions_card.dart';

/// The Wallpaper tab with a strip on top that opens the Auto change settings.
class WallpaperStudioWithAuto extends ConsumerStatefulWidget {
  const WallpaperStudioWithAuto({super.key});

  @override
  ConsumerState<WallpaperStudioWithAuto> createState() =>
      _WallpaperStudioWithAutoState();
}

class _WallpaperStudioWithAutoState
    extends ConsumerState<WallpaperStudioWithAuto> {
  Timer? _autoRefreshTimer;

  void _queueAutoRefresh() {
    _autoRefreshTimer?.cancel();
    _autoRefreshTimer = Timer(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      final container = ProviderScope.containerOf(context);
      final prefs = container.read(sharedPrefsProvider);
      if (prefs.getBool(kAutoEnabledKey) ?? false) {
        unawaited(runAutoWallpaper(container, force: true));
      }
    });
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<WallpaperSettings>(wallpaperSettingsProvider, (previous, next) {
      if (previous != null) _queueAutoRefresh();
    });
    ref.listen<PrayerSettings>(prayerSettingsProvider, (previous, next) {
      if (previous != null) _queueAutoRefresh();
    });
    ref.listen<int>(hijriOffsetProvider, (previous, next) {
      if (previous != null && previous != next) _queueAutoRefresh();
    });
    final prefs = ref.watch(sharedPrefsProvider);
    final enabled = prefs.getBool(kAutoEnabledKey) ?? false;
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        Material(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                NoorSpacing.md,
                NoorSpacing.sm,
                NoorSpacing.md,
                NoorSpacing.xs,
              ),
              child: Material(
                color: cs.surfaceContainerLow,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () async {
                    await context.push('/wallpaper/auto');
                    if (mounted) setState(() {});
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: NoorSpacing.md,
                      vertical: NoorSpacing.sm,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: enabled
                                ? cs.primaryContainer
                                : cs.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Icon(
                            Icons.autorenew_rounded,
                            color: enabled
                                ? cs.onPrimaryContainer
                                : cs.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(width: NoorSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                enabled ? 'Automatic rotation is on' : 'Automatic rotation is off',
                                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                enabled
                                    ? 'Your selected wallpapers follow your schedule.'
                                    : 'Set a schedule for your selected wallpapers.',
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: NoorSpacing.xs),
                        Icon(Icons.chevron_right_rounded, color: cs.primary),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: const WallpaperLibraryScreen(),
          ),
        ),
      ],
    );
  }
}

class WallpaperAutoScreen extends ConsumerStatefulWidget {
  const WallpaperAutoScreen({super.key});

  @override
  ConsumerState<WallpaperAutoScreen> createState() =>
      _WallpaperAutoScreenState();
}

class _WallpaperAutoScreenState extends ConsumerState<WallpaperAutoScreen> {
  bool _busy = false;
  bool _failed = false;
  String? _message;
  late Future<List<WallpaperImageEntry>> _galleryFuture;
  late final Future<bool> _active = isLiveWallpaperActive();

  @override
  void initState() {
    super.initState();
    _galleryFuture = _loadGallery();
  }

  Future<List<WallpaperImageEntry>> _loadGallery() =>
      WallpaperLibraryStore(ref.read(sharedPrefsProvider)).load();

  void _refreshGallery() {
    setState(() => _galleryFuture = _loadGallery());
  }

  ({int width, int height}) _screenSize() {
    final screen = View.of(context).physicalSize;
    final scale = screen.width > 1080 ? 1080 / screen.width : 1.0;
    return (
      width: (screen.width * scale).round(),
      height: (screen.height * scale).round(),
    );
  }

  Future<void> _toggle(bool on) async {
    final container = ProviderScope.containerOf(context);
    final prefs = ref.read(sharedPrefsProvider);
    final size = _screenSize();
    setState(() {
      _busy = true;
      _message = null;
    });
    String text;
    try {
      if (on) {
        final r = await enableAutoWallpaper(
          container,
          width: size.width,
          height: size.height,
        ).timeout(const Duration(minutes: 6));
        text = r.message;
      } else {
        await disableAutoWallpaper(prefs);
        text =
            'Auto change is off. The wallpaper you set in Wallpaper Studio '
            'is shown again.';
      }
    } catch (e) {
      text = 'Something went wrong: $e';
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      _message = text;
    });
  }

  Future<void> _updateNow() async {
    if (_busy) {
      return;
    }
    final container = ProviderScope.containerOf(context);
    final prefs = ref.read(sharedPrefsProvider);
    final size = _screenSize();
    setState(() {
      _busy = true;
      _failed = false;
      _message = null;
    });
    String text;
    var failed = false;
    try {
      await prefs.setInt(kAutoWidthKey, size.width);
      await prefs.setInt(kAutoHeightKey, size.height);
      final r = await runAutoWallpaper(container, force: true, advance: true);
      text = r.message;
      failed = !r.ok;
      if (r.activated) {
        final refreshed = await refreshLiveWallpaper();
        text = refreshed
            ? '${r.message} The live wallpaper has been refreshed.'
            : '${r.message} It will appear on the next wallpaper redraw.';
      }
    } catch (e) {
      text = 'Something went wrong: $e';
      failed = true;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      _failed = failed;
      _message = text;
    });
  }

  Future<void> _set(WallpaperSettings Function(WallpaperSettings) change) =>
      ref.read(wallpaperSettingsProvider.notifier).update(change);

  Future<void> _setPhotoGroup(
    List<WallpaperImageEntry> photos,
    SharedPreferences prefs,
    bool selected,
    bool autoEnabled,
  ) async {
    try {
      final store = WallpaperLibraryStore(prefs);
      await store.setEnabledMany(photos.map((photo) => photo.id), selected);
      if (!mounted) return;
      _refreshGallery();
      if (autoEnabled) {
        await runAutoWallpaper(ProviderScope.containerOf(context), force: true);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not update wallpaper selection: $error'),
          ),
        );
      }
    }
  }

  Future<void> _setPhotoEnabled(
    WallpaperImageEntry photo,
    SharedPreferences prefs,
    bool enabled,
    bool autoEnabled,
  ) async {
    try {
      await WallpaperLibraryStore(prefs).setEnabled(photo.id, enabled);
      if (!mounted) return;
      _refreshGallery();
      if (autoEnabled) {
        await runAutoWallpaper(ProviderScope.containerOf(context), force: true);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not update wallpaper selection: $error'),
          ),
        );
      }
    }
  }

  String? _statusText(SharedPreferences prefs) {
    final raw = prefs.getString(kAutoStatusKey);
    if (raw == null) {
      return null;
    }
    try {
      final d = jsonDecode(raw);
      if (d is Map<String, dynamic>) {
        final at = d['at'];
        final msg = d['message'];
        if (at is int && msg is String) {
          final time = TimeOfDay.fromDateTime(
            DateTime.fromMillisecondsSinceEpoch(at),
          ).format(context);
          return 'Last update $time: $msg';
        }
      }
    } catch (_) {
      // Unreadable status: show nothing.
    }
    return null;
  }

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(top: NoorSpacing.lg, bottom: NoorSpacing.sm),
    child: Text(
      text,
      style: TextStyle(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  String _hadithStatus(AsyncValue<HadithLibrary?> a) {
    return a.when(
      data: (lib) {
        if (lib == null) {
          return 'Hadith: no hadith file is installed yet.';
        }
        if (!lib.termsChecked) {
          return 'Hadith: a file is installed, but its terms are not '
              'confirmed, so no hadith is shown.';
        }
        return 'Hadith: ${lib.items.length} ready.';
      },
      loading: () => 'Hadith: checking...',
      error: (_, _) => 'Hadith: could not read the hadith file.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(sharedPrefsProvider);
    final settings = ref.watch(wallpaperSettingsProvider);
    final prayer = ref.watch(prayerSettingsProvider);
    final hadith = ref.watch(hadithLibraryProvider);
    final enabled = prefs.getBool(kAutoEnabledKey) ?? false;
    final status = _statusText(prefs);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Live wallpaper',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(NoorSpacing.md),
        children: [
          Container(
            padding: const EdgeInsets.all(NoorSpacing.md),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: [
                  Theme.of(context).colorScheme.secondaryContainer,
                  Theme.of(context).colorScheme.surfaceContainerHigh,
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant
                    .withValues(alpha: 0.55),
              ),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Personalise your live wallpaper',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                SizedBox(height: 5),
                Text(
                  'Choose what appears, when your wallpaper changes, and which photographs Noor uses. Your settings are saved automatically.',
                ),
              ],
            ),
          ),
          const SizedBox(height: NoorSpacing.md),
          const SizedBox(height: NoorSpacing.md),
          _heading('Appearance'),
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.text_fields_rounded),
                  title: const Text('Text style'),
                  subtitle: const Text('Fonts, size, weight and spacing'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/wallpaper/text-style'),
                ),
                Divider(
                  height: 1,
                  indent: 56,
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
                ListTile(
                  leading: const Icon(Icons.palette_outlined),
                  title: const Text('Text colours'),
                  subtitle: const Text('Intelligent contrast or your own colours'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/wallpaper/customize'),
                ),
              ],
            ),
          ),
          if (_busy) const LinearProgressIndicator(),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Change the wallpaper automatically'),
            subtitle: const Text(
              'Works with the app closed and after a restart. '
              'Noor must be your live wallpaper.',
            ),
            value: enabled,
            onChanged: _busy ? null : _toggle,
          ),
          FutureBuilder<bool>(
            future: _active,
            builder: (context, snapshot) {
              if (snapshot.data != false) {
                return const SizedBox.shrink();
              }
              return Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  onPressed: openLivePicker,
                  icon: const Icon(Icons.wallpaper_rounded),
                  label: const Text('Make Noor the live wallpaper'),
                ),
              );
            },
          ),
          WallpaperContentModeSection(
            mode: settings.contentMode,
            hadithStatus: _hadithStatus(hadith),
            onChanged: (mode) =>
                _set((current) => current.copyWith(contentMode: mode)),
          ),
          WallpaperContentSection(
            settings: settings,
            onChanged: (v) => _set((_) => v),
          ),
          const WallpaperSpecialOccasionsCard(),
          WallpaperRotationSection(
            rotation: settings.rotation,
            hasLocation: prayer.hasLocation,
            customIntervalEnabled: settings.customIntervalEnabled,
            customIntervalMinutes: settings.customIntervalMinutes,
            onChanged: (rotation) =>
                _set((current) => current.copyWith(rotation: rotation)),
            onCustomIntervalChanged: (enabled) => _set(
              (current) => current.copyWith(
                customIntervalEnabled: enabled,
                customIntervalAnchorMillis: enabled &&
                        !current.customIntervalEnabled
                    ? DateTime.now().millisecondsSinceEpoch
                    : current.customIntervalAnchorMillis,
              ),
            ),
            onCustomIntervalMinutesChanged: (minutes) => _set(
              (current) => current.copyWith(
                customIntervalMinutes: minutes,
                customIntervalAnchorMillis:
                    DateTime.now().millisecondsSinceEpoch,
              ),
            ),
          ),
          _heading('Your wallpapers'),
          FutureBuilder<BuiltinWallpaperCatalog>(
            future: BuiltinWallpaperCatalog.load(),
            builder: (context, catalogSnapshot) {
              final catalog = catalogSnapshot.data;
              final total = catalog?.images.length;
              final selectedIds = settings.selectedBuiltinWallpaperIds.toSet();
              final selectedCount = catalog == null
                  ? selectedIds.length
                  : catalog.images
                        .where((image) => selectedIds.contains(image.id))
                        .length;
              final countLabel = total == null
                  ? '$selectedCount built-in photographs selected'
                  : '$selectedCount of $total built-in photographs selected';
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(NoorSpacing.md),
                  child: Row(
                    children: [
                      const Icon(Icons.auto_awesome_rounded, size: 28),
                      const SizedBox(width: NoorSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              countLabel,
                              style: const TextStyle(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Choose photographs in the Built-in tab. New photographs are opt-in; none are selected by default.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.check_circle_rounded),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: NoorSpacing.sm),
          FutureBuilder<List<WallpaperImageEntry>>(
            future: _galleryFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: NoorSpacing.sm),
                  child: LinearProgressIndicator(),
                );
              }
              final gallery = (snapshot.data ?? const <WallpaperImageEntry>[])
                  .where((photo) => photo.sourceUrl == null)
                  .toList();
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(NoorSpacing.md),
                  child: WallpaperAutoPhotoGroup(
                    title: 'My gallery',
                    photos: gallery,
                    busy: _busy,
                    onSelectAll: () =>
                        _setPhotoGroup(gallery, prefs, true, enabled),
                    onClear: () =>
                        _setPhotoGroup(gallery, prefs, false, enabled),
                    onToggle: (photo, selected) =>
                        _setPhotoEnabled(photo, prefs, selected, enabled),
                  ),
                ),
              );
            },
          ),
          _heading('Photograph order'),
          Wrap(
            spacing: NoorSpacing.sm,
            runSpacing: NoorSpacing.sm,
            children: [
              for (final m in const [
                BackgroundMode.sequential,
                BackgroundMode.random,
              ])
                ChoiceChip(
                  label: Text(switch (m) {
                    BackgroundMode.fixed => 'Fixed',
                    BackgroundMode.random => 'Random',
                    BackgroundMode.sequential => 'One after another',
                  }),
                  selected:
                      (settings.backgroundMode == BackgroundMode.fixed
                          ? BackgroundMode.sequential
                          : settings.backgroundMode) ==
                      m,
                  onSelected: (_) => _set((x) => x.copyWith(backgroundMode: m)),
                ),
            ],
          ),
          const SizedBox(height: NoorSpacing.lg),
          FilledButton.icon(
            onPressed: (_busy || !enabled) ? null : _updateNow,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Update now'),
          ),
          const SizedBox(height: NoorSpacing.sm),
          const Text(
            'Your settings are saved automatically. When Auto change is on, '
            'the upcoming wallpaper schedule refreshes after a change.',
          ),
          if (_message != null) ...[
            const SizedBox(height: NoorSpacing.md),
            Text(
              _message!,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            if (_failed)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: _busy ? null : _updateNow,
                  icon: const Icon(Icons.replay_rounded),
                  label: const Text('Retry'),
                ),
              ),
          ],
          if (status != null) ...[
            const SizedBox(height: NoorSpacing.md),
            Text(status),
          ],
        ],
      ),
    );
  }
}
