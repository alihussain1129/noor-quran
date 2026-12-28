import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/storage/prefs.dart';
import '../data/wallpaper_auto_engine.dart';
import '../data/wallpaper_backgrounds.dart';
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
  List<WallpaperImageEntry> _items = const [];

  @override
  void initState() { super.initState(); _reload(); }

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

  @override
  Widget build(BuildContext context) {
    final enabled = _items.where((e) => e.enabled).length;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Wallpapers', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [IconButton(tooltip: 'Add wallpaper', onPressed: _busy ? null : _add, icon: const Icon(Icons.add_photo_alternate_outlined))],
      ),
      body: ListView(padding: const EdgeInsets.all(NoorSpacing.md), children: [
        Container(
          padding: const EdgeInsets.all(NoorSpacing.md),
          decoration: BoxDecoration(color: cs.secondaryContainer, borderRadius: BorderRadius.circular(20)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: const [Icon(Icons.autorenew_rounded), SizedBox(width: 8), Expanded(child: Text('Automatic wallpaper collection', style: TextStyle(fontWeight: FontWeight.w800)))]),
            const SizedBox(height: 8),
            Text('${wallpaperBackgrounds.length} built-in illustrated scenes and $enabled personal images are available for rotation.'),
            const SizedBox(height: 6),
            const Text('At each scheduled change, Noor displays one selected Ayat or one Hadith with the new background.'),
          ]),
        ),
        const SizedBox(height: NoorSpacing.lg),
        Text('New built-in scenes', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: NoorSpacing.sm),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: wallpaperBackgrounds.length - 40,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: NoorSpacing.sm,
            mainAxisSpacing: NoorSpacing.sm,
            childAspectRatio: 0.62,
          ),
          itemBuilder: (context, index) {
            final background = wallpaperBackgrounds[index + 40];
            return ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(fit: StackFit.expand, children: [
                CustomPaint(painter: SceneryPainter(background.scenery!)),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    color: Colors.black.withValues(alpha: 0.42),
                    child: Text(background.scenery!.label,
                      maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  ),
                ),
              ]),
            );
          },
        ),
        const SizedBox(height: NoorSpacing.lg),
        Row(children: [Expanded(child: Text('My wallpapers', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))), Text('${_items.length} saved')]),
        const SizedBox(height: NoorSpacing.sm),
        if (_items.isEmpty)
          Container(
            padding: const EdgeInsets.all(NoorSpacing.lg),
            decoration: BoxDecoration(border: Border.all(color: cs.outlineVariant), borderRadius: BorderRadius.circular(18)),
            child: Column(children: const [
              Icon(Icons.photo_library_outlined, size: 42), SizedBox(height: 10),
              const Text('Add your own wallpapers', style: TextStyle(fontWeight: FontWeight.w800)),
              SizedBox(height: 6),
              Text('Choose photos or artwork from your phone. Noor keeps a private offline copy and can include it in automatic rotation.'),
            ]),
          )
        else
          for (final item in _items)
            Card(clipBehavior: Clip.antiAlias, child: Column(children: [
              AspectRatio(aspectRatio: 9 / 13, child: Image.file(File(item.path), fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const Center(child: Icon(Icons.broken_image_outlined)))),
              SwitchListTile(
                value: item.enabled, onChanged: (v) => _toggle(item, v),
                title: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(item.enabled ? 'Included in automatic rotation' : 'Paused — not used automatically'),
                secondary: IconButton(tooltip: 'Remove from Noor', onPressed: () => _remove(item), icon: const Icon(Icons.delete_outline_rounded)),
              ),
            ])),
        const SizedBox(height: NoorSpacing.md),
        OutlinedButton.icon(
          onPressed: _busy ? null : _add,
          icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.add_photo_alternate_outlined),
          label: const Text('Add from phone gallery'),
        ),
        const SizedBox(height: NoorSpacing.sm),
        Text('Built-in scenes remain available automatically. Personal wallpapers are stored on this device and work offline.', style: Theme.of(context).textTheme.bodySmall),
      ]),
    );
  }
}
