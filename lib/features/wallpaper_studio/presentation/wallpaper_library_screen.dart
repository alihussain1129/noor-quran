import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:go_router/go_router.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/storage/prefs.dart';
import '../data/wallpaper_auto_engine.dart';
import '../data/wallpaper_backgrounds.dart';
import '../data/wallpaper_content.dart';
import '../data/wallpaper_renderer.dart';
import '../data/wallpaper_library.dart';
import 'scenery_painter.dart';

/// Main Wallpaper tab: automatic rotation library and personal image collection.
class WallpaperLibraryScreen extends ConsumerStatefulWidget {
  const WallpaperLibraryScreen({super.key});
  @override
  ConsumerState<WallpaperLibraryScreen> createState() => _WallpaperLibraryScreenState();
}

class _WallpaperLibraryScreenState extends ConsumerState<WallpaperLibraryScreen> {
  bool _busy = false;
  String _selectedCategory = 'All';
  List<WallpaperImageEntry> _items = const [];

  @override
  void initState() { super.initState(); _reload(); }

  bool _matchesCategory(SceneryKind kind, String category) {
    if (category == 'All') return true;
    return switch (category) {
      'Mosques' => const {
        SceneryKind.mosque, SceneryKind.mosqueArchInterior,
        SceneryKind.goldenCourtyard, SceneryKind.sunsetMosque,
        SceneryKind.moonlitWaterfront, SceneryKind.minaretGarden,
        SceneryKind.pearlMosque, SceneryKind.kaabaNight,
        SceneryKind.nabawiGreenDome, SceneryKind.grandCourtyard,
        SceneryKind.sacredArchway,
      }.contains(kind),
      'Makkah & Madinah' => const {
        SceneryKind.kaabaNight, SceneryKind.nabawiGreenDome,
        SceneryKind.nabawiCanopies,
      }.contains(kind),
      'Quran & Lanterns' => const {
        SceneryKind.quranLantern, SceneryKind.ramadanLantern,
        SceneryKind.ramadanCourtyard,
      }.contains(kind),
      'Islamic Architecture' => const {
        SceneryKind.geometricSanctuary, SceneryKind.geometricTileArch,
        SceneryKind.floralMosque, SceneryKind.mosqueArchInterior,
        SceneryKind.windowAtSunset, SceneryKind.grandCourtyard,
        SceneryKind.sacredArchway,
      }.contains(kind),
      'Ramadan' => const {
        SceneryKind.ramadanLantern, SceneryKind.ramadanCourtyard,
        SceneryKind.quranLantern, SceneryKind.ramadanSkyline,
      }.contains(kind),
      'Eid & Sacred Days' => const {
        SceneryKind.kaabaNight, SceneryKind.nabawiGreenDome,
        SceneryKind.nabawiCanopies, SceneryKind.goldenCourtyard,
        SceneryKind.pearlMosque, SceneryKind.sunsetMosque,
        SceneryKind.minaretGarden,
      }.contains(kind),
      'Hijri Nights' => const {
        SceneryKind.quranLantern, SceneryKind.ramadanLantern,
        SceneryKind.starryDesert, SceneryKind.moonlitWaterfront,
        SceneryKind.moonlitDunes, SceneryKind.indigoNight,
        SceneryKind.ramadanSkyline,
      }.contains(kind),
      'Grand Courtyards' => const {
        SceneryKind.grandCourtyard, SceneryKind.goldenCourtyard,
        SceneryKind.nabawiCanopies, SceneryKind.pearlMosque,
      }.contains(kind),
      'Sacred Arches' => const {
        SceneryKind.sacredArchway, SceneryKind.geometricTileArch,
        SceneryKind.geometricSanctuary, SceneryKind.mosqueArchInterior,
      }.contains(kind),
      'Nature & Sky' => const {
        SceneryKind.emeraldHills, SceneryKind.ivoryDunes,
        SceneryKind.deepTealHills, SceneryKind.desertDunes,
        SceneryKind.forestPines, SceneryKind.oceanWaves,
        SceneryKind.roseDusk, SceneryKind.slateRidge,
        SceneryKind.goldDunes, SceneryKind.emeraldPines,
        SceneryKind.indigoNight, SceneryKind.oliveDunes,
        SceneryKind.copperDunes, SceneryKind.ivoryGreenHills,
        SceneryKind.pearlWaves, SceneryKind.blushHills,
        SceneryKind.mintPines, SceneryKind.lavenderMoon,
        SceneryKind.steelWaves, SceneryKind.pineNight,
        SceneryKind.duskOrange, SceneryKind.cocoaDunes,
        SceneryKind.tealSandDunes, SceneryKind.navyGoldHills,
        SceneryKind.wineNight, SceneryKind.graphiteWaves,
        SceneryKind.jadePines, SceneryKind.sandDunes,
        SceneryKind.skyHills, SceneryKind.mossPines,
        SceneryKind.royalWaves, SceneryKind.starryDesert,
        SceneryKind.turquoiseCoast, SceneryKind.dawnValley,
        SceneryKind.oliveGrove, SceneryKind.moonlitDunes,
      }.contains(kind),
      _ => false,
    };
  }

  Future<void> _previewBackground(
    BuildContext context,
    WallpaperBackground background,
  ) async {
    try {
      final now = DateTime.now();
      final day = DateTime(now.year, now.month, now.day);
      final snapshot = await ref.read(wallpaperSnapshotProvider(day).future);
      final rawAyah = snapshot['ayah'];
      final ayah = rawAyah is Map
          ? Map<String, Object?>.from(rawAyah)
          : const <String, Object?>{};
      final arabic = ayah['arabic'] is String
          ? ayah['arabic']! as String
          : '';
      final reference = ayah['reference'] is String
          ? ayah['reference']! as String
          : '';
      final translation = ayah['translation'] is String
          ? ayah['translation']! as String
          : null;
      final urdu = ayah['translationLang'] == 'urdu';
      final png = await renderWallpaperPng(
        WallpaperSpec(
          width: 720,
          height: 1560,
          top: background.top,
          bottom: background.bottom,
          text: background.text,
          accent: background.accent,
          arabic: arabic,
          reference: reference,
          translation: translation,
          urdu: urdu,
          scenery: background.scenery,
        ),
      );
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (sheetContext) => SafeArea(
          child: Container(
            height: MediaQuery.sizeOf(sheetContext).height * 0.86,
            margin: const EdgeInsets.all(12),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Theme.of(sheetContext).colorScheme.surface,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                  child: SizedBox.expand(
                    child: Image.memory(png, fit: BoxFit.contain),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
                child: Row(children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          background.scenery?.label ?? 'Noor wallpaper',
                          style: Theme.of(sheetContext)
                              .textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          reference.isEmpty
                              ? 'Rendered with your saved wallpaper settings'
                              : 'Live renderer preview · Ayah $reference',
                          style: Theme.of(sheetContext).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close preview',
                    onPressed: () => Navigator.pop(sheetContext),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not create wallpaper preview: $error')),
        );
      }
    }
  }

  Future<void> _reload() async {
    final items = await WallpaperLibraryStore(ref.read(sharedPrefsProvider)).load();
    if (mounted) setState(() => _items = items);
  }

  Future<void> _add() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery, maxWidth: 2160, maxHeight: 3840, imageQuality: 92,
      );
      if (picked == null || !mounted) return;
      final previewAccepted = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Preview wallpaper crop'),
          content: SizedBox(
            width: 240,
            child: AspectRatio(
              aspectRatio: 9 / 13,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.file(File(picked.path), fit: BoxFit.cover),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Choose another')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Use wallpaper')),
          ],
        ),
      );
      if (previewAccepted != true || !mounted) return;
      final name = await showDialog<String>(
        context: context,
        builder: (ctx) {
          final controller = TextEditingController(text: picked.name.replaceFirst(RegExp(r'\.[^.]+$'), ''));
          return AlertDialog(
            title: const Text('Add wallpaper'),
            content: TextField(controller: controller, autofocus: true,
              decoration: const InputDecoration(labelText: 'Wallpaper name')),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(ctx, controller.text), child: const Text('Add')),
            ],
          );
        },
      );
      if (name == null || !mounted) return;
      await WallpaperLibraryStore(ref.read(sharedPrefsProvider)).importImage(File(picked.path), displayName: name);
      await _reload();
      // Make the newly imported image eligible for the next scheduled slot
      // immediately; do not wait for the next periodic background worker.
      await _refreshSchedule();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Wallpaper added to your automatic collection.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not add wallpaper: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _refreshSchedule() async {
    final prefs = ref.read(sharedPrefsProvider);
    if (!(prefs.getBool(kAutoEnabledKey) ?? false)) return;
    await runAutoWallpaper(ProviderScope.containerOf(context), force: true);
  }

  Future<void> _toggle(WallpaperImageEntry item, bool enabled) async {
    await WallpaperLibraryStore(ref.read(sharedPrefsProvider)).setEnabled(item.id, enabled);
    await _reload();
    await _refreshSchedule();
  }

  Future<void> _showAttribution(WallpaperImageEntry item) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(item.name, style: Theme.of(sheetContext).textTheme.titleLarge),
            const SizedBox(height: 14),
            if (item.artist != null) ...[
              const Text('Photographer / creator', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              SelectableText(item.artist!),
              const SizedBox(height: 12),
            ],
            if (item.license != null) ...[
              const Text('Licence', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              SelectableText(item.license!),
              if (item.licenseUrl != null && item.licenseUrl!.isNotEmpty) ...[
                const SizedBox(height: 4),
                SelectableText(item.licenseUrl!),
              ],
              const SizedBox(height: 12),
            ],
            if (item.filePageUrl != null) ...[
              const Text('Original source page', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              SelectableText(item.filePageUrl!),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: item.filePageUrl!));
                    if (sheetContext.mounted) {
                      ScaffoldMessenger.of(sheetContext).showSnackBar(
                        const SnackBar(content: Text('Source link copied.')),
                      );
                    }
                  },
                  icon: const Icon(Icons.copy_rounded),
                  label: const Text('Copy source link'),
                ),
              ),
            ],
            if (item.sourceUrl != null)
              Text('Downloaded image: saved offline on this device.',
                style: Theme.of(sheetContext).textTheme.bodySmall),
            if (item.license == null && item.artist == null && item.filePageUrl == null)
              const Text('This image was added from your phone gallery. No online attribution was supplied.'),
          ],
        ),
      ),
    );
  }


  Future<void> _setGroupEnabled(List<WallpaperImageEntry> entries, bool enabled) async {
    final store = WallpaperLibraryStore(ref.read(sharedPrefsProvider));
    try {
      for (final entry in entries) {
        await store.setEnabled(entry.id, enabled);
      }
      await _reload();
      await _refreshSchedule();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update wallpaper selection: $error')),
        );
      }
    }
  }

  Widget _savedWallpaperSection(String title, List<WallpaperImageEntry> entries) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Expanded(child: Text('$title · ${entries.length}', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
          if (entries.isNotEmpty) ...[
            TextButton(onPressed: () => _setGroupEnabled(entries, true), child: const Text('Select all')),
            TextButton(onPressed: () => _setGroupEnabled(entries, false), child: const Text('Unselect all')),
          ],
        ]),
        if (entries.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: NoorSpacing.md),
            child: Text(
              title == 'Downloaded wallpapers'
                  ? 'No internet wallpapers downloaded yet. Browse online to save licensed photographs.'
                  : 'No gallery wallpapers yet. Import a photo from your phone.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          )
        else
          for (final item in entries)
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(children: [
                AspectRatio(
                  aspectRatio: 9 / 13,
                  child: Image.file(File(item.path), fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const Center(child: Icon(Icons.broken_image_outlined))),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(item.enabled ? 'Selected for automatic rotation' : 'Not selected for automatic rotation',
                        style: Theme.of(context).textTheme.bodySmall),
                      if (item.license != null || item.artist != null) ...[
                        const SizedBox(height: 3),
                        Text([
                          if (item.license != null) 'License: ${item.license}',
                          if (item.artist != null) 'Credit: ${item.artist}',
                        ].join(' · '), maxLines: 2, overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall),
                      ],
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: () => _toggle(item, !item.enabled),
                            icon: Icon(item.enabled ? Icons.check_box_outline_blank_rounded : Icons.check_circle_outline_rounded),
                            label: Text(item.enabled ? 'Unselect' : 'Select'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _remove(item),
                            icon: const Icon(Icons.delete_outline_rounded),
                            label: const Text('Delete'),
                          ),
                          if (item.filePageUrl != null || item.license != null || item.licenseUrl != null || item.artist != null)
                            IconButton(
                              tooltip: 'View image credits',
                              onPressed: () => _showAttribution(item),
                              icon: const Icon(Icons.info_outline_rounded),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ]),
            ),
      ],
    );
  }

  Future<void> _remove(WallpaperImageEntry item) async {
    final yes = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Remove wallpaper?'),
      content: const Text('This removes Noor’s saved copy only. The original photo in your phone gallery is not deleted.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
      ],
    ));
    if (yes != true) return;
    await WallpaperLibraryStore(ref.read(sharedPrefsProvider)).remove(item.id);
    await _reload();
    await _refreshSchedule();
  }

  Widget _homeTab(BuildContext tabContext) {
    final enabled = _items.where((entry) => entry.enabled).length;
    final imported = _items.where((entry) => entry.sourceUrl == null).length;
    return ListView(
      padding: const EdgeInsets.all(NoorSpacing.md),
      children: [
        Container(
          padding: const EdgeInsets.all(NoorSpacing.lg),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.secondaryContainer,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.wallpaper_rounded, size: 30),
              const SizedBox(height: 12),
              Text('Your wallpaper studio',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              const Text('Choose one of the 66 classic Noor scenes or add your own photos from Gallery.'),
              const SizedBox(height: 16),
              Row(children: [
                _statPill('66 classic', Icons.auto_awesome_outlined),
                const SizedBox(width: 8),
                _statPill('${_items.length} saved', Icons.photo_library_outlined),
              ]),
              const SizedBox(height: 8),
              Text('$enabled personal photos selected for automatic rotation',
                style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 4),
              Text('$imported personal photos saved on this device',
                style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        const SizedBox(height: NoorSpacing.lg),
        _homeAction(
          icon: Icons.collections_bookmark_outlined,
          title: 'Classic Noor Wallpapers',
          subtitle: 'Explore the 66 original built-in scenes.',
          onTap: () => DefaultTabController.of(tabContext).animateTo(1),
        ),
        _homeAction(
          icon: Icons.photo_library_outlined,
          title: 'My Gallery',
          subtitle: 'Manage saved photos and choose what rotates.',
          onTap: () => DefaultTabController.of(tabContext).animateTo(2),
        ),
        _homeAction(
          icon: Icons.tune_rounded,
          title: 'Live wallpaper settings',
          subtitle: 'Configure content, clock, appearance and automatic changes.',
          onTap: () => context.push('/wallpaper/auto'),
        ),
      ],
    );
  }

  Widget _statPill(String label, IconData icon) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.7),
      borderRadius: BorderRadius.circular(30),
    ),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 16),
      const SizedBox(width: 6),
      Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
    ]),
  );

  Widget _homeAction({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) => Card(
    margin: const EdgeInsets.only(bottom: NoorSpacing.sm),
    child: ListTile(
      leading: Icon(icon),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    ),
  );

  Widget _classicTab() {
    final entries = wallpaperBackgrounds.asMap().entries
        .where((entry) => _selectedCategory == 'All' ||
            (entry.value.scenery != null &&
                _matchesCategory(entry.value.scenery!, _selectedCategory)))
        .toList();
    return ListView(
      padding: const EdgeInsets.all(NoorSpacing.md),
      children: [
        Text('Classic Noor Wallpapers · ${wallpaperBackgrounds.length}',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        const Text('All 66 original Noor scenes, ready to preview and use offline.'),
        const SizedBox(height: NoorSpacing.md),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: const [
            'All',
            'Mosques',
            'Makkah & Madinah',
            'Quran & Lanterns',
            'Islamic Architecture',
            'Ramadan',
            'Eid & Sacred Days',
            'Hijri Nights',
            'Grand Courtyards',
            'Sacred Arches',
            'Nature & Sky',
          ].map((category) => ChoiceChip(
            label: Text(category),
            selected: _selectedCategory == category,
            onSelected: (selected) {
              if (selected) setState(() => _selectedCategory = category);
            },
          )).toList(),
        ),
        const SizedBox(height: NoorSpacing.md),
        if (entries.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 28),
            child: Center(child: Text('No scenes in this category yet.')),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: entries.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: NoorSpacing.sm,
              mainAxisSpacing: NoorSpacing.sm,
              childAspectRatio: 0.62,
            ),
            itemBuilder: (context, index) {
              final background = entries[index].value;
              final label = background.scenery?.label ?? 'Noor wallpaper ${entries[index].key + 1}';
              return Semantics(
                button: true,
                label: 'Preview $label',
                child: GestureDetector(
                  onTap: () => _previewBackground(context, background),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Stack(fit: StackFit.expand, children: [
                      if (background.scenery != null)
                        CustomPaint(painter: SceneryPainter(background.scenery!))
                      else
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [background.top, background.bottom],
                            ),
                          ),
                        ),
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          color: Colors.black.withValues(alpha: 0.48),
                          child: Row(children: [
                            Expanded(child: Text(label, maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
                            const Icon(Icons.zoom_in_rounded, color: Colors.white),
                          ]),
                        ),
                      ),
                    ]),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _myWallpapersTab() {
    final gallery = _items.where((item) => item.sourceUrl == null).toList();
    return ListView(
      padding: const EdgeInsets.all(NoorSpacing.md),
      children: [
        Text('My Gallery', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        const Text('Add your own photos. Noor keeps a private offline copy, and your original gallery images are never changed.'),
        const SizedBox(height: NoorSpacing.md),
        Container(
          padding: const EdgeInsets.all(NoorSpacing.md),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.secondaryContainer,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(children: [
            Icon(Icons.photo_library_outlined, color: Theme.of(context).colorScheme.onSecondaryContainer, size: 30),
            const SizedBox(width: NoorSpacing.md),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${gallery.length} personal wallpapers', style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 3),
              const Text('Choose which photos can appear in automatic rotation.'),
            ])),
          ]),
        ),
        const SizedBox(height: NoorSpacing.md),
        _savedWallpaperSection('Gallery wallpapers', gallery),
        const SizedBox(height: NoorSpacing.md),
        FilledButton.icon(
          onPressed: _busy ? null : _add,
          icon: const Icon(Icons.add_photo_alternate_outlined),
          label: const Text('Add photos from Gallery'),
        ),
      ],
    );
  }

  Widget _liveSettingsTab() => Center(
    child: Padding(
      padding: const EdgeInsets.all(NoorSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.tune_rounded, size: 42),
          const SizedBox(height: 12),
          Text('Live wallpaper settings',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          const Text('Manage Quran and Hadith content, clock, prayer details, text appearance, wallpaper rotation and live wallpaper activation in one organized settings area.',
            textAlign: TextAlign.center),
          const SizedBox(height: NoorSpacing.lg),
          FilledButton.icon(
            onPressed: () => context.push('/wallpaper/auto'),
            icon: const Icon(Icons.settings_rounded),
            label: const Text('Open live wallpaper settings'),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Wallpaper Studio', style: TextStyle(fontWeight: FontWeight.w800)),
          actions: [
            IconButton(
              tooltip: 'Import a wallpaper',
              onPressed: _busy ? null : _add,
              icon: const Icon(Icons.add_photo_alternate_outlined),
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(icon: Icon(Icons.home_outlined), text: 'Home'),
              Tab(icon: Icon(Icons.collections_bookmark_outlined), text: 'Classic 66'),
              Tab(icon: Icon(Icons.photo_library_outlined), text: 'My Wallpapers'),
              Tab(icon: Icon(Icons.tune_rounded), text: 'Live Settings'),
            ],
          ),
        ),
        body: Builder(
          builder: (tabContext) => TabBarView(
            children: [
              _homeTab(tabContext),
              _classicTab(),
              _myWallpapersTab(),
              _liveSettingsTab(),
            ],
          ),
        ),
      ),
    );
  }
}
