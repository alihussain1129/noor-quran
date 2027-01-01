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
    final cs = Theme.of(context).colorScheme;
    final rotationEnabled =
        ref.watch(sharedPrefsProvider).getBool(kAutoEnabledKey) ?? false;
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
                            color: cs.primaryContainer,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Icon(
                            Icons.autorenew_rounded,
                            color: cs.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(width: NoorSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                rotationEnabled
                                    ? 'Automatic rotation is on'
                                    : 'Automatic rotation is off',
                                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                rotationEnabled
                                    ? 'Your selected wallpapers follow your schedule.'
                                    : 'Choose wallpapers and set a schedule for automatic changes.',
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
  bool? _pendingAutoEnabled;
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
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
      _pendingAutoEnabled = on;
      _message = null;
    });
    String text;
    var failed = false;
    try {
      if (on) {
        final r = await enableAutoWallpaper(
          container,
          width: size.width,
          height: size.height,
        ).timeout(const Duration(minutes: 6));
        text = r.message;
        failed = !r.ok;
      } else {
        await disableAutoWallpaper(prefs);
        text =
            'Auto change is off. The wallpaper you set in Wallpaper Studio '
            'is shown again.';
      }
    } catch (_) {
      text = 'Automatic rotation could not be updated. Please try again.';
      failed = true;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      _failed = failed;
      if (!failed) _pendingAutoEnabled = null;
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
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.2,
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

  Widget _previewFallback() => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF7D9C8B), Color(0xFF174D46), Color(0xFF082E2B)],
      ),
    ),
    child: Center(
      child: Icon(Icons.mosque_rounded, color: Color(0x66FFFFFF), size: 82),
    ),
  );

  Widget _hubDestination(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: NoorSpacing.md, vertical: NoorSpacing.sm + 2),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: colors.onPrimaryContainer, size: 21),
              ),
              const SizedBox(width: NoorSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    )),
                    const SizedBox(height: 3),
                    Text(subtitle, style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    )),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: colors.primary),
            ],
          ),
        ),
      ),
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

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'Live Wallpaper',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          bottom: TabBar(
            isScrollable: true,
            dividerColor: Colors.transparent,
            indicatorSize: TabBarIndicatorSize.tab,
            indicator: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            labelColor: Theme.of(context).colorScheme.onPrimaryContainer,
            unselectedLabelColor: Theme.of(context).colorScheme.onSurfaceVariant,
            labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            unselectedLabelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            tabs: const [
              Tab(icon: Icon(Icons.dashboard_outlined, size: 17), text: 'Overview'),
              Tab(icon: Icon(Icons.menu_book_outlined, size: 17), text: 'Content'),
              Tab(icon: Icon(Icons.text_fields_rounded, size: 17), text: 'Appearance'),
              Tab(icon: Icon(Icons.autorenew_rounded, size: 17), text: 'Rotation'),
            ],
          ),
        ),
        body: Builder(
          builder: (tabContext) {
            final tabs = DefaultTabController.of(tabContext);
            return TabBarView(
              children: [
                ListView(
                  padding: const EdgeInsets.all(NoorSpacing.md),
                  children: [
                    FutureBuilder<BuiltinWallpaperCatalog>(
                      future: BuiltinWallpaperCatalog.load(),
                      builder: (context, snapshot) {
                        final asset = snapshot.data?.images.isNotEmpty == true
                            ? snapshot.data!.images.first.asset
                            : null;
                        return ClipRRect(
                          borderRadius: BorderRadius.circular(22),
                          child: SizedBox(
                            height: 190,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                if (asset != null)
                                  Image.asset(asset, fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => _previewFallback())
                                else
                                  _previewFallback(),
                                const DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [Color(0x10000000), Color(0xD9082523)],
                                    ),
                                  ),
                                ),
                                Positioned(
                                  left: 18, right: 18, bottom: 17,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        enabled ? 'Automatic rotation is active' : 'Make your screen your own',
                                        style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        enabled ? 'Automatic rotation is on' : 'Personalize the content and appearance',
                                        style: const TextStyle(color: Colors.white70, fontSize: 13),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: NoorSpacing.md),
                    _hubDestination(
                      context,
                      icon: Icons.menu_book_rounded,
                      title: 'Content & on-screen elements',
                      subtitle: 'Ayah, translation, dates, clock and prayer times',
                      onTap: () => tabs.animateTo(1),
                    ),
                    const SizedBox(height: NoorSpacing.sm),
                    _hubDestination(
                      context,
                      icon: Icons.text_fields_rounded,
                      title: 'Text appearance',
                      subtitle: 'Fonts, size, spacing and intelligent colours',
                      onTap: () => tabs.animateTo(2),
                    ),
                    const SizedBox(height: NoorSpacing.sm),
                    _hubDestination(
                      context,
                      icon: Icons.autorenew_rounded,
                      title: 'Wallpaper rotation',
                      subtitle: 'Schedule, background sources and photo order',
                      onTap: () => tabs.animateTo(3),
                    ),
                    const SizedBox(height: NoorSpacing.md),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: NoorSpacing.md, vertical: NoorSpacing.sm),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: .65),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.check_circle_rounded, color: Theme.of(context).colorScheme.onPrimaryContainer),
                          const SizedBox(width: NoorSpacing.sm),
                          Expanded(
                            child: Text(
                              settings.textColorMode == WallpaperTextColorMode.intelligent
                                  ? 'Intelligent text contrast is on'
                                  : 'Custom text colours are active',
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onPrimaryContainer,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: NoorSpacing.md),
                    if (_busy) const LinearProgressIndicator(),
                    if (_message != null) ...[
                      const SizedBox(height: NoorSpacing.sm),
                      Text(
                        _message!,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: _failed ? Theme.of(context).colorScheme.error : null,
                        ),
                      ),
                      if (_failed && _pendingAutoEnabled != null)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton.icon(
                            onPressed: _busy ? null : () => _toggle(_pendingAutoEnabled!),
                            icon: const Icon(Icons.replay_rounded),
                            label: const Text('Retry'),
                          ),
                        ),
                    ],
                  ],
                ),
                ListView(
                  padding: const EdgeInsets.all(NoorSpacing.md),
                  children: [
                    Text(
                      'Choose the elements shown on your screen.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: NoorSpacing.sm),
                    WallpaperContentModeSection(
                      mode: settings.contentMode,
                      hadithStatus: _hadithStatus(hadith),
                      onChanged: (mode) =>
                          _set((current) => current.copyWith(contentMode: mode)),
                    ),
                    WallpaperContentSection(
                      settings: settings,
                      onChanged: (value) => _set((_) => value),
                    ),
                    const SizedBox(height: NoorSpacing.sm),
                    const WallpaperSpecialOccasionsCard(),
                  ],
                ),
                ListView(
                  padding: const EdgeInsets.all(NoorSpacing.md),
                  children: [
                    Text(
                      'Fine-tune the way every word appears.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: NoorSpacing.sm),
                    Card(
                      margin: EdgeInsets.zero,
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          ListTile(
                            dense: true,
                            visualDensity: VisualDensity.compact,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                            leading: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: Icon(Icons.text_fields_rounded, color: Theme.of(context).colorScheme.onPrimaryContainer, size: 19),
                            ),
                            title: const Text('Text style', style: TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: const Text('Fonts, size, weight and spacing'),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => context.push('/wallpaper/text-style'),
                          ),
                          Divider(height: 1, indent: 66, color: Theme.of(context).colorScheme.outlineVariant),
                          ListTile(
                            dense: true,
                            visualDensity: VisualDensity.compact,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                            leading: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: Icon(Icons.palette_outlined, color: Theme.of(context).colorScheme.onPrimaryContainer, size: 19),
                            ),
                            title: const Text('Text colours', style: TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: const Text('Intelligent contrast or your own colours'),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => context.push('/wallpaper/customize'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                ListView(
                  padding: const EdgeInsets.all(NoorSpacing.md),
                  children: [
                    Text(
                      'Choose your sources and change schedule.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: NoorSpacing.md),
                    if (_busy) const LinearProgressIndicator(),
                    SwitchListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      title: const Text('Automatic rotation'),
                      subtitle: const Text('Runs in the background and after restart. Set Noor as your live wallpaper.'),
                      value: enabled,
                      onChanged: _busy ? null : _toggle,
                    ),
                    FutureBuilder<bool>(
                      future: _active,
                      builder: (context, snapshot) {
                        if (snapshot.data != false) return const SizedBox.shrink();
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
                    WallpaperRotationSection(
                      rotation: settings.rotation,
                      hasLocation: prayer.hasLocation,
                      customIntervalEnabled: settings.customIntervalEnabled,
                      customIntervalMinutes: settings.customIntervalMinutes,
                      onChanged: (rotation) => _set((current) => current.copyWith(rotation: rotation)),
                      onCustomIntervalChanged: (value) => _set((current) => current.copyWith(
                        customIntervalEnabled: value,
                        customIntervalAnchorMillis: value && !current.customIntervalEnabled
                            ? DateTime.now().millisecondsSinceEpoch
                            : current.customIntervalAnchorMillis,
                      )),
                      onCustomIntervalMinutesChanged: (minutes) => _set((current) => current.copyWith(
                        customIntervalMinutes: minutes,
                        customIntervalAnchorMillis: DateTime.now().millisecondsSinceEpoch,
                      )),
                    ),
                    _heading('Wallpaper sources'),
                    FutureBuilder<BuiltinWallpaperCatalog>(
                      future: BuiltinWallpaperCatalog.load(),
                      builder: (context, catalogSnapshot) {
                        final catalog = catalogSnapshot.data;
                        final total = catalog?.images.length;
                        final selectedIds = settings.selectedBuiltinWallpaperIds.toSet();
                        final selectedCount = catalog == null
                            ? selectedIds.length
                            : catalog.images.where((image) => selectedIds.contains(image.id)).length;
                        final countLabel = total == null
                            ? '$selectedCount built-in photographs selected'
                            : '$selectedCount of $total built-in photographs selected';
                        return Card(
                          margin: EdgeInsets.zero,
                          clipBehavior: Clip.antiAlias,
                          child: Padding(
                            padding: const EdgeInsets.all(NoorSpacing.sm + 4),
                            child: Row(
                              children: [
                                const Icon(Icons.photo_library_outlined, size: 22),
                                const SizedBox(width: NoorSpacing.md),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(countLabel, style: const TextStyle(fontWeight: FontWeight.w800)),
                                      const SizedBox(height: 3),
                                      Text('Choose backgrounds in Explore. Your personal collection stays separate.',
                                        style: Theme.of(context).textTheme.bodySmall),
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
                        if (snapshot.hasError) {
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.all(NoorSpacing.md),
                              child: Row(
                                children: [
                                  const Icon(Icons.error_outline_rounded),
                                  const SizedBox(width: NoorSpacing.sm),
                                  const Expanded(
                                    child: Text('Your personal wallpaper collection could not be loaded.'),
                                  ),
                                  TextButton(
                                    onPressed: _refreshGallery,
                                    child: const Text('Retry'),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }
                        final gallery = (snapshot.data ?? const <WallpaperImageEntry>[])
                            .where((photo) => photo.sourceUrl == null).toList();
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(NoorSpacing.md),
                            child: WallpaperAutoPhotoGroup(
                              title: 'My gallery',
                              photos: gallery,
                              busy: _busy,
                              onSelectAll: () => _setPhotoGroup(gallery, prefs, true, enabled),
                              onClear: () => _setPhotoGroup(gallery, prefs, false, enabled),
                              onToggle: (photo, selected) => _setPhotoEnabled(photo, prefs, selected, enabled),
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
                        for (final mode in const [BackgroundMode.sequential, BackgroundMode.random])
                          ChoiceChip(
                            label: Text(mode == BackgroundMode.random ? 'Random' : 'One after another'),
                            selected: (settings.backgroundMode == BackgroundMode.fixed
                                ? BackgroundMode.sequential : settings.backgroundMode) == mode,
                            onSelected: (_) => _set((current) => current.copyWith(backgroundMode: mode)),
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
                    const Text('Settings save automatically. When rotation is on, the schedule refreshes after a change.'),
                    if (_message != null) ...[
                      const SizedBox(height: NoorSpacing.md),
                      Text(_message!, style: const TextStyle(fontWeight: FontWeight.w700)),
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
              ],
            );
          },
        ),
      ),
    );
  }
}
