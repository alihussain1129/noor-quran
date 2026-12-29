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
import '../data/wallpaper_backgrounds.dart';
import '../data/wallpaper_library.dart';
import '../data/wallpaper_settings.dart';
import '../data/wallpaper_settings_store.dart';
import 'wallpaper_library_screen.dart';
import 'wallpaper_content_section.dart';

String _rotationLabel(RotationInterval r) => switch (r) {
  RotationInterval.manual => 'Manual (never changes)',
  RotationInterval.every12h => 'Every 12 hours',
  RotationInterval.daily => 'Daily',
  RotationInterval.weekly => 'Weekly',
  RotationInterval.byPrayer => 'At each prayer time',
};

String _wallpaperFolder(String label) {
  final value = label.toLowerCase();
  if (RegExp(r'kaaba|makkah|madinah|nabawi|prophet').hasMatch(value)) {
    return 'Makkah & Madinah';
  }
  if (RegExp(r'quran|lantern|ramadan|eid|hijri|crescent').hasMatch(value)) {
    return 'Quran, Ramadan & Sacred Nights';
  }
  if (RegExp(r'mosque|minaret|courtyard|arch|sanctuary|dome|tile|floral').hasMatch(value)) {
    return 'Mosques & Islamic Architecture';
  }
  if (RegExp(r'night|moon|star|dusk|sunset').hasMatch(value)) {
    return 'Night, Moon & Sunset';
  }
  if (RegExp(r'hill|dune|pine|wave|sea|forest|mountain|nature|garden').hasMatch(value)) {
    return 'Nature & Landscapes';
  }
  return 'Other Built-in Scenes';
}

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
          color: cs.secondaryContainer,
          child: SafeArea(
            bottom: false,
            child: InkWell(
              onTap: () async {
                await context.push('/wallpaper/auto');
                if (mounted) {
                  setState(() {});
                }
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: NoorSpacing.md,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.autorenew_rounded,
                      color: cs.onSecondaryContainer,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        enabled
                            ? 'Auto change is on. The scene and text follow the Auto settings.'
                            : 'Auto change is off. Tap to set it up.',
                        style: TextStyle(
                          color: cs.onSecondaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: cs.onSecondaryContainer,
                    ),
                  ],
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
  final _overviewSectionKey = GlobalKey();
  final _contentSectionKey = GlobalKey();
  final _scheduleSectionKey = GlobalKey();
  final _wallpapersSectionKey = GlobalKey();

  void _scrollToSection(GlobalKey key) {
    final target = key.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeInOutCubic,
      alignment: 0.04,
    );
  }

  bool _busy = false;
  bool _failed = false;
  String? _message;
  late final Future<bool> _active = isLiveWallpaperActive();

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


  Future<void> _setPhotoGroup(List<WallpaperImageEntry> photos, SharedPreferences prefs, bool selected, bool autoEnabled) async {
    try {
      final store = WallpaperLibraryStore(prefs);
      for (final photo in photos) {
        await store.setEnabled(photo.id, selected);
      }
      if (!mounted) return;
      setState(() {});
      if (autoEnabled) {
        await runAutoWallpaper(ProviderScope.containerOf(context), force: true);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update wallpaper selection: $error')),
        );
      }
    }
  }

  Widget _photoSelectionGroup({
    required String title,
    required List<WallpaperImageEntry> photos,
    required SharedPreferences prefs,
    required bool autoEnabled,
  }) {
    final selectedCount = photos.where((photo) => photo.enabled).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Expanded(child: Text('$title · $selectedCount of ${photos.length} selected', style: const TextStyle(fontWeight: FontWeight.w700))),
          if (photos.isNotEmpty) ...[
            TextButton(onPressed: _busy ? null : () => _setPhotoGroup(photos, prefs, true, autoEnabled), child: const Text('Select all')),
            TextButton(onPressed: _busy ? null : () => _setPhotoGroup(photos, prefs, false, autoEnabled), child: const Text('Clear')),
          ],
        ]),
        if (photos.isEmpty)
          Text(title == 'Downloaded wallpapers' ? 'No downloaded wallpapers yet.' : 'No gallery wallpapers yet.', style: Theme.of(context).textTheme.bodySmall)
        else
          for (final photo in photos)
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: photo.enabled,
              title: Text(photo.name, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(photo.sourceUrl == null ? 'Gallery · saved offline' : 'Internet download · saved offline'),
              secondary: const Icon(Icons.image_outlined),
              onChanged: _busy ? null : (checked) async {
                if (checked == null) return;
                try {
                  await WallpaperLibraryStore(prefs).setEnabled(photo.id, checked);
                  if (!mounted) return;
                  setState(() {});
                  if (autoEnabled) {
                    await runAutoWallpaper(ProviderScope.containerOf(context), force: true);
                  }
                } catch (error) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Could not update wallpaper selection: $error')),
                    );
                  }
                }
              },
            ),
      ],
    );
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
    final prayerScenes = prefs.getBool(kAutoPrayerScenesKey) ?? true;
    final status = _statusText(prefs);
    final byPrayer = settings.rotation == RotationInterval.byPrayer;

    return DefaultTabController(
      length: 4,
      child: Scaffold(
      appBar: AppBar(
        title: const Text(
          'Live wallpaper settings',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        bottom: TabBar(
          isScrollable: true,
          tabs: const [
            Tab(icon: Icon(Icons.dashboard_outlined), text: 'Overview'),
            Tab(icon: Icon(Icons.text_fields_rounded), text: 'Content'),
            Tab(icon: Icon(Icons.schedule_rounded), text: 'Schedule'),
            Tab(icon: Icon(Icons.wallpaper_rounded), text: 'Wallpapers'),
          ],
          onTap: (index) {
            final keys = [
              _overviewSectionKey,
              _contentSectionKey,
              _scheduleSectionKey,
              _wallpapersSectionKey,
            ];
            _scrollToSection(keys[index]);
          },
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(NoorSpacing.md),
        children: [
          Container(
            key: _overviewSectionKey,
            padding: const EdgeInsets.all(NoorSpacing.md),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Personalise your live wallpaper',
                  style: TextStyle(fontWeight: FontWeight.w800)),
                SizedBox(height: 5),
                Text('Choose the Quran or Hadith content, schedule, selected backgrounds and the details shown on your home and lock screens. Your choices are saved automatically.'),
              ],
            ),
          ),
          const SizedBox(height: NoorSpacing.md),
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
          KeyedSubtree(
            key: _contentSectionKey,
            child: _heading('What to show'),
          ),
          SegmentedButton<ContentMode>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: ContentMode.quran, label: Text('Quran')),
              ButtonSegment(value: ContentMode.hadith, label: Text('Hadith')),
              ButtonSegment(value: ContentMode.mixed, label: Text('Mixed')),
            ],
            selected: {settings.contentMode},
            onSelectionChanged: (s) =>
                _set((x) => x.copyWith(contentMode: s.first)),
          ),
          const SizedBox(height: NoorSpacing.sm),
          Text(_hadithStatus(hadith)),
          WallpaperContentSection(
            settings: settings,
            onChanged: (v) => _set((_) => v),
          ),
          KeyedSubtree(
            key: _scheduleSectionKey,
            child: _heading('When to change'),
          ),
          Wrap(
            spacing: NoorSpacing.sm,
            runSpacing: NoorSpacing.sm,
            children: [
              for (final r in RotationInterval.values)
                ChoiceChip(
                  label: Text(_rotationLabel(r)),
                  selected: settings.rotation == r,
                  onSelected: (_) => _set((x) => x.copyWith(rotation: r)),
                ),
            ],
          ),
          if (byPrayer && !prayer.hasLocation)
            const Padding(
              padding: EdgeInsets.only(top: NoorSpacing.sm),
              child: Text(
                'No location is saved yet, so it will change every 12 hours. '
                'Set your location in the Prayer tab.',
              ),
            ),
          KeyedSubtree(
            key: _wallpapersSectionKey,
            child: _heading('Choose wallpapers for auto change'),
          ),
          const Text(
            'Select the built-in scenes Noor may use. Saved photos are filtered by the '
            'offline photo categories selected below.',
          ),
          const SizedBox(height: NoorSpacing.sm),
          Builder(builder: (context) {
            final allIds = autoBackgroundCandidates(settings.textColor);
            final allIdSet = allIds.toSet();
            final selectedIds = settings.selectedBackgroundIds.toSet();
            final allSelected = selectedIds.isEmpty;
            final folders = <String, List<String>>{};
            for (var i = 0; i < allIds.length; i++) {
              final label = wallpaperBackgrounds[i].scenery?.theme?.label ??
                  'Noor wallpaper ${i + 1}';
              (folders[_wallpaperFolder(label)] ??= <String>[]).add(allIds[i]);
            }

            void selectFolder(List<String> folderIds, bool selected) {
              final next = allSelected ? allIdSet.toSet()
                  : selectedIds.intersection(allIdSet);
              if (selected) {
                next.addAll(folderIds);
              } else {
                next.removeAll(folderIds);
              }
              if (next.isEmpty) {
                next.add(folderIds.first);
              }
              _set((x) => x.copyWith(
                selectedBackgroundIds: next.length == allIds.length
                    ? const []
                    : next.toList()..sort(),
              ));
            }

            return ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(
                allSelected
                    ? 'All ${allIds.length} built-in wallpapers selected'
                    : '${selectedIds.intersection(allIdSet).length} of ${allIds.length} built-in wallpapers selected',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text('Choose whole folders or individual wallpapers'),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => _set((x) => x.copyWith(selectedBackgroundIds: const [])),
                    child: const Text('Select all built-in folders'),
                  ),
                ),
                for (final folder in folders.entries)
                  Builder(builder: (context) {
                    final ids = folder.value;
                    final count = allSelected
                        ? ids.length
                        : ids.where(selectedIds.contains).length;
                    final folderSelected = count == ids.length;
                    return ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: Text(folder.key),
                      subtitle: Text('$count of ${ids.length} selected for auto change'),
                      trailing: Checkbox(
                        value: folderSelected ? true : (count == 0 ? false : null),
                        tristate: true,
                        onChanged: (value) => selectFolder(ids, value != false),
                      ),
                      children: [
                        Row(
                          children: [
                            TextButton(
                              onPressed: () => selectFolder(ids, true),
                              child: const Text('Select folder'),
                            ),
                            TextButton(
                              onPressed: () => selectFolder(ids, false),
                              child: const Text('Exclude folder'),
                            ),
                          ],
                        ),
                        for (final id in ids)
                          Builder(builder: (context) {
                            final index = backgroundIndexFor(id)!;
                            return CheckboxListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              value: allSelected || selectedIds.contains(id),
                              title: Text(
                                wallpaperBackgrounds[index].scenery?.theme?.label ??
                                    'Noor wallpaper ${index + 1}',
                              ),
                              onChanged: (checked) {
                                final next = allSelected
                                    ? allIdSet.toSet()
                                    : selectedIds.intersection(allIdSet);
                                if (checked == true) {
                                  next.add(id);
                                } else if (next.length > 1) {
                                  next.remove(id);
                                }
                                _set((x) => x.copyWith(
                                  selectedBackgroundIds: next.length == allIds.length
                                      ? const []
                                      : next.toList()..sort(),
                                ));
                              },
                            );
                          }),
                      ],
                    );
                  }),
              ],
            );
          }),

          _heading('Offline photo categories'),
          const Text(
            'Choose which photo collections can appear in automatic rotation. '
            'Your selected categories work alongside the 66 Classic wallpapers.',
          ),
          FutureBuilder<List<WallpaperImageEntry>>(
            future: WallpaperLibraryStore(prefs).load(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: NoorSpacing.sm),
                  child: LinearProgressIndicator(),
                );
              }
              final photos = snapshot.data ?? const <WallpaperImageEntry>[];
              final groups = <String, List<WallpaperImageEntry>>{};
              for (final photo in photos) {
                (groups[photo.collection] ??= <WallpaperImageEntry>[]).add(photo);
              }
              final categories = <String>{
                'Makkah & Madinah',
                'Historic Islamic Cities',
                'Grand Mosque Interiors',
                'Courtyards & Architecture',
                'Islamic Heritage & Geometric Details',
                'Night & Cinematic Scenes',
                'Gardens & Landscapes',
                'Quran & Spiritual Aesthetics',
                'Ramadan Aesthetics',
                'Islamic Hospitality & Still Life',
                ...groups.keys,
              }.toList()..sort();
              final selected = settings.selectedPhotoCategories.toSet();
              final allSelected = selected.isEmpty;
              final noneSelected = selected.contains('__none__');
              final activeCount = noneSelected
                  ? 0
                  : allSelected
                      ? categories.length
                      : categories.where(selected.contains).length;

              Future<void> saveCategories(Set<String> next) async {
                final value = next.length == categories.length &&
                        categories.every(next.contains)
                    ? const <String>[]
                    : next.isEmpty
                        ? const <String>['__none__']
                        : next.toList()..sort();
                await _set((current) =>
                    current.copyWith(selectedPhotoCategories: value));
                if (enabled && mounted) {
                  await runAutoWallpaper(
                    ProviderScope.containerOf(context),
                    force: true,
                  );
                }
              }

              return ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(
                  '$activeCount of ${categories.length} photo categories selected',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text('Select categories or manage each photo below'),
                children: [
                  Row(
                    children: [
                      TextButton(
                        onPressed: categories.isEmpty
                            ? null
                            : () => saveCategories(categories.toSet()),
                        child: const Text('Select all'),
                      ),
                      TextButton(
                        onPressed: categories.isEmpty
                            ? null
                            : () => saveCategories(<String>{}),
                        child: const Text('Select none'),
                      ),
                    ],
                  ),
                  if (categories.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(NoorSpacing.sm),
                      child: Text('No saved photo collections are available yet.'),
                    ),
                  for (final category in categories)
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: !noneSelected &&
                          (allSelected || selected.contains(category)),
                      title: Text(category),
                      subtitle: Text(
                        '${groups[category]?.length ?? 0} saved photo' +
                        ((groups[category]?.length ?? 0) == 1 ? '' : 's'),
                      ),
                      onChanged: (checked) {
                        final next = allSelected
                            ? categories.toSet()
                            : noneSelected
                                ? <String>{}
                                : selected.toSet();
                        if (checked == true) {
                          next.add(category);
                        } else {
                          next.remove(category);
                        }
                        unawaited(saveCategories(next));
                      },
                    ),
                ],
              );
            },
          ),
          _heading('Choose downloaded wallpapers'),
          FutureBuilder<List<WallpaperImageEntry>>(
            future: WallpaperLibraryStore(prefs).load(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: NoorSpacing.sm),
                  child: LinearProgressIndicator(),
                );
              }
              final photos = (snapshot.data ?? const <WallpaperImageEntry>[])
                  .where((photo) => photo.sourceUrl != null)
                  .toList();
              return _photoSelectionGroup(title: 'Downloaded wallpapers', photos: photos, prefs: prefs, autoEnabled: enabled);
            },
          ),
          _heading('Choose gallery wallpapers'),
          FutureBuilder<List<WallpaperImageEntry>>(
            future: WallpaperLibraryStore(prefs).load(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: NoorSpacing.sm),
                  child: LinearProgressIndicator(),
                );
              }
              final photos = (snapshot.data ?? const <WallpaperImageEntry>[])
                  .where((photo) => photo.sourceUrl == null)
                  .toList();
              return _photoSelectionGroup(title: 'Gallery wallpapers', photos: photos, prefs: prefs, autoEnabled: enabled);
            },
          ),
          _heading('Scene'),
          Wrap(
            spacing: NoorSpacing.sm,
            runSpacing: NoorSpacing.sm,
            children: [
              for (final m in const [BackgroundMode.sequential, BackgroundMode.random])
                ChoiceChip(
                  label: Text(switch (m) {
                    BackgroundMode.fixed => 'Fixed',
                    BackgroundMode.random => 'Random',
                    BackgroundMode.sequential => 'One after another',
                  }),
                  selected: (settings.backgroundMode == BackgroundMode.fixed ? BackgroundMode.sequential : settings.backgroundMode) == m,
                  onSelected: (_) => _set((x) => x.copyWith(backgroundMode: m)),
                ),
            ],
          ),
          if (byPrayer)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Prayer-specific built-in scenes'),
              subtitle: const Text(
                'When no personal photos are enabled: dawn at Fajr, daytime at Dhuhr/Asr, '
                'dusk at Maghrib and night at Isha. Personal images rotate '
                'through the full collection.',
              ),
              value: prayerScenes,
              onChanged: (v) async {
                await prefs.setBool(kAutoPrayerScenesKey, v);
                if (mounted) {
                  setState(() {});
                  final container = ProviderScope.containerOf(context);
                  if (prefs.getBool(kAutoEnabledKey) ?? false) {
                    unawaited(runAutoWallpaper(container, force: true));
                  }
                }
              },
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
    ));
  }
}
