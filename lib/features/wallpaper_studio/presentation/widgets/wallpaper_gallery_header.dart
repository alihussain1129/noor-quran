import 'package:flutter/material.dart';

import '../../../../app/design_system/noor_tokens.dart';
import '../../data/wallpaper_library.dart';

/// Personal collection summary and folder navigation.
class WallpaperGalleryHeader extends StatelessWidget {
  const WallpaperGalleryHeader({
    super.key,
    required this.gallery,
    required this.folders,
    required this.selectedFolder,
    required this.busy,
    required this.selectedCount,
    required this.visibleCount,
    required this.onAdd,
    required this.onCreateFolder,
    required this.onSelectFolder,
    required this.onRenameFolder,
    required this.onDeleteFolder,
  });

  final List<WallpaperImageEntry> gallery;
  final List<String> folders;
  final String selectedFolder;
  final bool busy;
  final int selectedCount;
  final int visibleCount;
  final VoidCallback onAdd;
  final VoidCallback onCreateFolder;
  final ValueChanged<String> onSelectFolder;
  final VoidCallback onRenameFolder;
  final VoidCallback onDeleteFolder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('My Wallpapers', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.3)),
                  const SizedBox(height: 3),
                  Text('Your personal collection, organised your way.', style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
                ],
              ),
            ),
            const SizedBox(width: NoorSpacing.sm),
            FilledButton.icon(
              onPressed: busy ? null : onAdd,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add photos'),
            ),
          ],
        ),
        const SizedBox(height: NoorSpacing.md),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: NoorSpacing.md, vertical: NoorSpacing.sm),
          decoration: BoxDecoration(color: colors.surfaceContainerLow, borderRadius: BorderRadius.circular(16)),
          child: Row(
            children: [
              Icon(Icons.photo_library_outlined, color: colors.primary),
              const SizedBox(width: NoorSpacing.sm),
              Expanded(child: Text('${gallery.length} photos', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
              Text('${gallery.where((item) => item.enabled).length} in rotation', style: theme.textTheme.labelMedium?.copyWith(color: colors.onSurfaceVariant)),
            ],
          ),
        ),
        const SizedBox(height: NoorSpacing.md),
        Row(
          children: [
            Expanded(child: Text('Folders', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
            TextButton.icon(
              onPressed: busy ? null : onCreateFolder,
              icon: const Icon(Icons.create_new_folder_outlined, size: 18),
              label: const Text('New folder'),
            ),
          ],
        ),
        const SizedBox(height: NoorSpacing.xs),
        SizedBox(
          height: 42,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: NoorSpacing.sm),
                child: FilterChip(label: Text('All · ${gallery.length}'), selected: selectedFolder == 'All', onSelected: (_) => onSelectFolder('All')),
              ),
              for (final folder in folders)
                Padding(
                  padding: const EdgeInsets.only(right: NoorSpacing.sm),
                  child: FilterChip(
                    avatar: const Icon(Icons.folder_outlined, size: 16),
                    label: Text('$folder · ${gallery.where((item) => item.collection == folder).length}'),
                    selected: selectedFolder == folder,
                    onSelected: (_) => onSelectFolder(folder),
                  ),
                ),
            ],
          ),
        ),
        if (selectedFolder != 'All' && selectedFolder != 'Unsorted')
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: PopupMenuButton<String>(
              tooltip: 'Folder options',
              onSelected: (value) {
                if (value == 'rename') onRenameFolder();
                if (value == 'delete') onDeleteFolder();
              },
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'rename', child: ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: Icon(Icons.edit_outlined), title: Text('Rename folder'))),
                PopupMenuItem(value: 'delete', child: ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: Icon(Icons.delete_outline_rounded), title: Text('Delete folder'))),
              ],
            ),
          ),
        const SizedBox(height: NoorSpacing.sm),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: NoorSpacing.md, vertical: NoorSpacing.sm),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.55)),
          ),
          child: Row(
            children: [
              Expanded(child: Text(selectedFolder == 'All' ? 'All photos' : selectedFolder, style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700))),
              Text('$selectedCount / $visibleCount selected', style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant)),
            ],
          ),
        ),
      ],
    );
  }
}