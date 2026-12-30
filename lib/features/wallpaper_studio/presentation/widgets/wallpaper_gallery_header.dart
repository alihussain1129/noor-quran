import 'package:flutter/material.dart';

import '../../../../app/design_system/noor_tokens.dart';
import '../../data/wallpaper_library.dart';

/// Gallery summary and folder navigation. Folder mutations remain owned by
/// WallpaperLibraryScreen and are exposed here as callbacks.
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
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'My Gallery',
                    style: theme.textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${gallery.length} personal photos · ${folders.length} folders',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: busy ? null : onAdd,
              icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
              label: const Text('Add photos'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Your photos stay private on this device. Original Gallery files are never changed.',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: NoorSpacing.md),
        Container(
          padding: const EdgeInsets.all(NoorSpacing.md),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                theme.colorScheme.secondaryContainer,
                theme.colorScheme.surfaceContainerHigh,
              ],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.55),
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.photo_library_outlined,
                color: theme.colorScheme.onSecondaryContainer,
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
              onPressed: busy ? null : onCreateFolder,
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
                  selected: selectedFolder == 'All',
                  onSelected: (_) => onSelectFolder('All'),
                ),
              ),
              for (final folder in folders)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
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
              onSelected: (value) {
                if (value == 'rename') onRenameFolder();
                if (value == 'delete') onDeleteFolder();
              },
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'rename', child: Text('Rename folder')),
                PopupMenuItem(value: 'delete', child: Text('Delete folder')),
              ],
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.more_horiz_rounded, size: 18),
                    SizedBox(width: 4),
                    Text('Folder options'),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                selectedFolder == 'All'
                    ? 'All gallery wallpapers'
                    : selectedFolder,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            Text(
              '$selectedCount / $visibleCount selected',
              style: theme.textTheme.labelMedium,
            ),
          ],
        ),
      ],
    );
  }
}
