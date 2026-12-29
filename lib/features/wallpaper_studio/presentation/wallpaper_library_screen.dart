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
import '../data/wallpaper_settings.dart';
import '../data/wallpaper_settings_store.dart';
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
  List<String> _folders = const ['Unsorted'];
  String _selectedFolder = 'All';

  @override
  void initState() { super.initState(); _reload(); }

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
    final store = WallpaperLibraryStore(ref.read(sharedPrefsProvider));
    final items = await store.load();
    final folders = await store.loadFolders();
    if (mounted) setState(() {
      _items = items;
      _folders = folders;
      if (_selectedFolder != 'All' && !_folders.contains(_selectedFolder)) {
        _selectedFolder = 'All';
      }
    });
  }

  Future<void> _add() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final picked = await ImagePicker().pickMultiImage(
        maxWidth: 2160,
        maxHeight: 3840,
        imageQuality: 92,
      );
      if (picked.isEmpty || !mounted) return;

      final accepted = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Add selected photos?'),
          content: Text(
            '${picked.length} photo${picked.length == 1 ? '' : 's'} will be copied into Noor. '
            'Your original gallery photos will remain untouched.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Add photos'),
            ),
          ],
        ),
      );
      if (accepted != true || !mounted) return;

      final store = WallpaperLibraryStore(ref.read(sharedPrefsProvider));
      var added = 0;
      final failures = <String>[];
      for (final photo in picked) {
        try {
          await store.importImage(
            File(photo.path),
            displayName: photo.name.contains('.')
                ? photo.name.substring(0, photo.name.lastIndexOf('.'))
                : photo.name,
            collection: _selectedFolder == 'All' ? 'Unsorted' : _selectedFolder,
          );
          added++;
        } catch (_) {
          failures.add(photo.name);
        }
      }
      await _reload();
      await _refreshSchedule();
      if (!mounted) return;
      final message = failures.isEmpty
          ? '$added wallpaper${added == 1 ? '' : 's'} added to ${_selectedFolder == 'All' ? 'Unsorted' : _selectedFolder}.'
          : '$added added; ${failures.length} could not be imported.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not add wallpapers: $error')),
        );
      }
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

  Future<void> _setGroupEnabled(
    List<WallpaperImageEntry> items,
    bool enabled,
  ) async {
    if (_busy || items.isEmpty) return;
    setState(() => _busy = true);
    try {
      final store = WallpaperLibraryStore(ref.read(sharedPrefsProvider));
      await store.setEnabledMany(
        items.map((item) => item.id),
        enabled,
      );
      await _reload();
      await _refreshSchedule();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update wallpaper selection: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createFolder() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Create wallpaper folder'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 40,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Folder name',
            hintText: 'e.g. Makkah, Madinah, Nature',
          ),
          onSubmitted: (value) => Navigator.pop(dialogContext, value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty || !mounted) return;
    try {
      await WallpaperLibraryStore(ref.read(sharedPrefsProvider)).createFolder(name);
      await _reload();
      if (!mounted) return;
      setState(() => _selectedFolder = name.trim());
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not create folder: $error')),
        );
      }
    }
  }

  Future<void> _moveToFolder(WallpaperImageEntry item) async {
    var target = item.collection;
    final selected = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Move wallpaper'),
          content: DropdownButtonFormField<String>(
            initialValue: _folders.contains(target) ? target : 'Unsorted',
            decoration: const InputDecoration(labelText: 'Choose folder'),
            items: [
              for (final folder in _folders)
                DropdownMenuItem(value: folder, child: Text(folder)),
            ],
            onChanged: (value) {
              if (value != null) setDialogState(() => target = value);
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, target),
              child: const Text('Move'),
            ),
          ],
        ),
      ),
    );
    if (selected == null || !mounted) return;
    try {
      await WallpaperLibraryStore(ref.read(sharedPrefsProvider))
          .moveToFolder([item.id], selected);
      await _reload();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Moved to $selected.')),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not move wallpaper: $error')),
        );
      }
    }
  }

  Future<void> _renameSelectedFolder() async {
    final oldName = _selectedFolder;
    if (oldName == 'All' || oldName == 'Unsorted') return;
    final controller = TextEditingController(text: oldName);
    final nextName = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Rename folder'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 40,
          decoration: const InputDecoration(labelText: 'New folder name'),
          onSubmitted: (value) => Navigator.pop(dialogContext, value.trim()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    controller.dispose();
    if (nextName == null || nextName.trim().isEmpty || !mounted) return;
    try {
      await WallpaperLibraryStore(ref.read(sharedPrefsProvider)).renameFolder(oldName, nextName);
      await _reload();
      if (mounted) setState(() => _selectedFolder = nextName.trim());
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not rename folder: $error')));
    }
  }

  Future<void> _deleteSelectedFolder() async {
    final folder = _selectedFolder;
    if (folder == 'All' || folder == 'Unsorted') return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete folder?'),
        content: Text('Photos in "$folder" will be moved to Unsorted. Their files will not be deleted.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Keep folder')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Delete folder')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await WallpaperLibraryStore(ref.read(sharedPrefsProvider)).deleteFolder(folder);
      await _reload();
      if (mounted) setState(() => _selectedFolder = 'All');
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not delete folder: $error')));
    }
  }

  Future<void> _remove(WallpaperImageEntry item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove wallpaper?'),
        content: Text(
          '“${item.name}” will be removed from Noor. '
          'The original photo in your phone Gallery will not be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep photo'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _busy) return;

    setState(() => _busy = true);
    try {
      await WallpaperLibraryStore(ref.read(sharedPrefsProvider)).remove(item.id);
      await _reload();
      await _refreshSchedule();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Wallpaper removed from Noor.')),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not remove wallpaper: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _galleryCard(WallpaperImageEntry item) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      color: cs.surfaceContainerLow,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: item.enabled
              ? cs.primary.withValues(alpha: 0.55)
              : cs.outlineVariant,
          width: item.enabled ? 1.5 : 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.file(
                  File(item.path),
                  fit: BoxFit.cover,
                  cacheWidth: 480,
                  cacheHeight: 720,
                  filterQuality: FilterQuality.low,
                  errorBuilder: (context, error, stackTrace) => ColoredBox(
                    color: cs.surfaceContainerHighest,
                    child: const Center(
                      child: Icon(Icons.broken_image_outlined, size: 34),
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  left: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: item.enabled ? cs.primary : Colors.black54,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      item.enabled ? 'Selected' : 'Not selected',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 8, 2),
            child: Text(
              item.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 8, 2),
            child: Row(
              children: [
                Icon(
                  Icons.folder_outlined,
                  size: 12,
                  color: cs.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    item.collection,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
            child: Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    onPressed: _busy ? null : () => _toggle(item, !item.enabled),
                    icon: Icon(
                      item.enabled
                          ? Icons.check_circle_outline
                          : Icons.add_circle_outline,
                      size: 17,
                    ),
                    label: Text(item.enabled ? 'Unselect' : 'Select'),
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Organize wallpaper',
                  enabled: !_busy,
                  onSelected: (value) {
                    if (value == 'move') _moveToFolder(item);
                    if (value == 'delete') _remove(item);
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'move', child: ListTile(
                      leading: Icon(Icons.drive_file_move_outline),
                      title: Text('Move to folder'),
                      contentPadding: EdgeInsets.zero,
                    )),
                    PopupMenuItem(value: 'delete', child: ListTile(
                      leading: Icon(Icons.delete_outline_rounded),
                      title: Text('Delete from Noor'),
                      contentPadding: EdgeInsets.zero,
                    )),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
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

  Future<void> _setBuiltInSelection(List<String> ids) async {
    final allIds = {
      for (var i = 0; i < wallpaperBackgrounds.length; i++)
        backgroundIdFor(i),
    };
    // Ignore IDs from older wallpaper catalogs. The visible count and
    // saved selection must describe only scenes that exist in this build.
    final selected = ids.where(allIds.contains).toSet();
    final saved = selected.isEmpty
        ? const <String>['__none__']
        : selected.length == allIds.length
        ? const <String>[]
        : selected.toList(growable: false);
    await ref.read(wallpaperSettingsProvider.notifier).update(
      (current) => current.copyWith(selectedBackgroundIds: saved),
    );
    await _refreshSchedule();
  }

  Future<void> _toggleBuiltInSelection(
    String id,
    WallpaperSettings settings,
  ) async {
    final selected = settings.selectedBackgroundIds.isEmpty
        ? {
            for (var i = 0; i < wallpaperBackgrounds.length; i++)
              backgroundIdFor(i),
          }
        : settings.selectedBackgroundIds.contains('__none__')
        ? <String>{}
        : settings.selectedBackgroundIds.toSet();
    if (!selected.add(id)) selected.remove(id);
    await _setBuiltInSelection(selected.toList(growable: false));
  }

  Widget _classicTab() {
    final entries = wallpaperBackgrounds;
    final settings = ref.watch(wallpaperSettingsProvider);
    final allSelected = settings.selectedBackgroundIds.isEmpty;
    final noneSelected = settings.selectedBackgroundIds.contains('__none__');
    final selectedCount = allSelected
        ? entries.length
        : noneSelected
        ? 0
        : settings.selectedBackgroundIds
            .where((id) => entries.asMap().keys.any((index) => backgroundIdFor(index) == id))
            .toSet()
            .length;
    bool isSelected(int index) =>
        allSelected ||
        (!noneSelected && settings.selectedBackgroundIds.contains(backgroundIdFor(index)));
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            NoorSpacing.md, NoorSpacing.md, NoorSpacing.md, NoorSpacing.sm,
          ),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Classic Noor Wallpapers',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Choose the built-in scenes that can appear in automatic rotation. Tap a scene to preview it.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: NoorSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$selectedCount of ${entries.length} selected',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                    TextButton(
                      onPressed: _busy || allSelected
                          ? null
                          : () => _setBuiltInSelection(
                                entries.asMap().keys.map(backgroundIdFor).toList(),
                              ),
                      child: const Text('Select all'),
                    ),
                    TextButton(
                      onPressed: _busy || selectedCount == 0
                          ? null
                          : () => _setBuiltInSelection(const []),
                      child: const Text('Clear'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.all(NoorSpacing.md),
          sliver: SliverGrid(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final background = entries[index];
                final label = background.scenery?.label ??
                    'Noor wallpaper ${index + 1}';
                final selected = isSelected(index);
                return Material(
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(18),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _previewBackground(context, background),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (background.scenery != null)
                          CustomPaint(
                            painter: SceneryPainter(background.scenery!),
                          )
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
                        Positioned(
                          top: 6,
                          right: 6,
                          child: Material(
                            color: selected
                                ? Theme.of(context).colorScheme.primary
                                : Colors.black54,
                            shape: const CircleBorder(),
                            child: IconButton(
                              tooltip: selected ? 'Remove from automatic rotation' : 'Include in automatic rotation',
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints.tightFor(
                                width: 38,
                                height: 38,
                              ),
                              padding: EdgeInsets.zero,
                              onPressed: _busy
                                  ? null
                                  : () => _toggleBuiltInSelection(
                                        backgroundIdFor(index),
                                        settings,
                                      ),
                              icon: Icon(
                                selected
                                    ? Icons.check_rounded
                                    : Icons.add_rounded,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                          ),
                        ),
                        Align(
                          alignment: Alignment.bottomCenter,
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.fromLTRB(10, 24, 10, 10),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.transparent,
                                  Colors.black.withValues(alpha: 0.72),
                                ],
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    label,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const Icon(
                                  Icons.visibility_outlined,
                                  color: Colors.white,
                                  size: 19,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
              childCount: entries.length,
            ),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 230,
              crossAxisSpacing: NoorSpacing.sm,
              mainAxisSpacing: NoorSpacing.sm,
              childAspectRatio: 0.62,
            ),
          ),
        ),
      ],
    );
  }

  Widget _myWallpapersTab() {
    final gallery = _items.where((item) => item.sourceUrl == null).toList();
    final visibleGallery = _selectedFolder == 'All'
        ? gallery
        : gallery.where((item) => item.collection == _selectedFolder).toList();
    final selectedCount = visibleGallery.where((item) => item.enabled).length;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.all(NoorSpacing.md),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'My Gallery',
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${gallery.length} personal photos · ${_folders.length} folders',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: _busy ? null : _add,
                    icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                    label: const Text('Add photos'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Your photos stay private on this device. Original Gallery files are never changed.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: NoorSpacing.md),
              Container(
                padding: const EdgeInsets.all(NoorSpacing.md),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Theme.of(context).colorScheme.secondaryContainer,
                      Theme.of(context).colorScheme.surfaceContainerHigh,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.55),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.photo_library_outlined,
                      color: Theme.of(context).colorScheme.onSecondaryContainer,
                      size: 30,
                    ),
                    const SizedBox(width: NoorSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${gallery.length} personal wallpapers',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 3),
                          const Text(
                            'Choose which photos can appear in automatic rotation.',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: NoorSpacing.md),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Your folders',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: _busy ? null : _createFolder,
                    icon: const Icon(Icons.create_new_folder_outlined, size: 18),
                    label: const Text('New folder'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 42,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text('All · ${gallery.length}'),
                        selected: _selectedFolder == 'All',
                        onSelected: (_) => setState(() => _selectedFolder = 'All'),
                      ),
                    ),
                    for (final folder in _folders)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          avatar: const Icon(Icons.folder_outlined, size: 16),
                          label: Text(
                            '$folder · ${gallery.where((item) => item.collection == folder).length}',
                          ),
                          selected: _selectedFolder == folder,
                          onSelected: (_) => setState(() => _selectedFolder = folder),
                        ),
                      ),
                  ],
                ),
              ),
              if (_selectedFolder != 'All' && _selectedFolder != 'Unsorted')
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: PopupMenuButton<String>(
                    onSelected: (value) {
                      if (value == 'rename') _renameSelectedFolder();
                      if (value == 'delete') _deleteSelectedFolder();
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(value: 'rename', child: Text('Rename folder')),
                      PopupMenuItem(value: 'delete', child: Text('Delete folder')),
                    ],
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.more_horiz_rounded, size: 18),
                        SizedBox(width: 4),
                        Text('Folder options'),
                      ]),
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: Text(
                  _selectedFolder == 'All' ? 'All gallery wallpapers' : _selectedFolder,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                )),
                Text('$selectedCount / ${visibleGallery.length} selected',
                  style: Theme.of(context).textTheme.labelMedium),
              ]),
              const SizedBox(height: 8),
              if (gallery.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(NoorSpacing.lg),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Column(
                    children: [
                      Icon(Icons.photo_library_outlined, size: 34),
                      SizedBox(height: 8),
                      Text(
                        'Your Gallery is empty',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Add photos from your phone to build your own wallpaper collection.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$selectedCount selected',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _busy || selectedCount == visibleGallery.length
                          ? null
                          : () => _setGroupEnabled(visibleGallery, true),
                      icon: const Icon(Icons.select_all_rounded, size: 17),
                      label: const Text('Select all'),
                    ),
                    TextButton(
                      onPressed: _busy || selectedCount == 0
                          ? null
                          : () => _setGroupEnabled(visibleGallery, false),
                      child: const Text('Clear'),
                    ),
                  ],
                ),
            ]),
          ),
        ),
        if (visibleGallery.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              NoorSpacing.md, 0, NoorSpacing.md, NoorSpacing.md,
            ),
            sliver: SliverGrid(
              delegate: SliverChildBuilderDelegate(
                (context, index) => _galleryCard(visibleGallery[index]),
                childCount: visibleGallery.length,
              ),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 230,
                crossAxisSpacing: NoorSpacing.sm,
                mainAxisSpacing: NoorSpacing.sm,
                childAspectRatio: 0.66,
              ),
            ),
          ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            NoorSpacing.md, 0, NoorSpacing.md, NoorSpacing.lg,
          ),
          sliver: SliverToBoxAdapter(
            child: FilledButton.icon(
              onPressed: _busy ? null : _add,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: const Text('Add photos from Gallery'),
            ),
          ),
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
