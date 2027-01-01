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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Your photographs',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'A personal collection, kept on this device.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: NoorSpacing.sm),
            FilledButton.icon(
              onPressed: busy ? null : onAdd,
              icon: const Icon(Icons.add_rounded, size: 19),
              label: const Text('Add photos'),
            ),
          ],
        ),
        const SizedBox(height: NoorSpacing.md),
        Container(
          padding: const EdgeInsets.all(NoorSpacing.md),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFE8EFE9), Color(0xFFF4F1E9)],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFD9E2D9)),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: const Color(0xFF125352),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Icon(
                  Icons.photo_library_outlined,
                  color: Color(0xFFF7F5EF),
                ),
              ),
              const SizedBox(width: NoorSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${gallery.length} personal photos',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: const Color(0xFF092D2D),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${gallery.where((item) => item.enabled).length} selected across your gallery',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: const Color(0xFF42625C),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.lock_outline_rounded,
                color: const Color(0xFF125352).withValues(alpha: 0.8),
              ),
            ],
          ),
        ),
        const SizedBox(height: NoorSpacing.lg),
        Row(
          children: [
            Expanded(
              child: Text(
                'Folders',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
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
                child: FilterChip(
                  label: Text('All · ${gallery.length}'),
                  selected: selectedFolder == 'All',
                  onSelected: (_) => onSelectFolder('All'),
                ),
              ),
              for (final folder in folders)
                Padding(
                  padding: const EdgeInsets.only(right: NoorSpacing.sm),
                  child: FilterChip(
                    avatar: const Icon(Icons.folder_outlined, size: 16),
                    label: Text(
                      '$folder · ${gallery.where((item) => item.collection == folder).length}',
                    ),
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
                PopupMenuItem(
                  value: 'rename',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.edit_outlined),
                    title: Text('Rename folder'),
                  ),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.delete_outline_rounded),
                    title: Text('Delete folder'),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: NoorSpacing.sm),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: NoorSpacing.md,
            vertical: NoorSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  selectedFolder == 'All' ? 'All gallery wallpapers' : selectedFolder,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '$selectedCount of $visibleCount selected in this folder',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
