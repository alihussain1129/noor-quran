import 'dart:io';

import 'package:flutter/material.dart';

import '../../data/wallpaper_library.dart';

/// A single personal wallpaper card. Mutations stay in the owning screen;
/// this widget only presents the item and forwards user actions.
class WallpaperGalleryCard extends StatelessWidget {
  const WallpaperGalleryCard({
    super.key,
    required this.item,
    required this.busy,
    required this.onToggle,
    required this.onMove,
    required this.onRemove,
  });

  final WallpaperImageEntry item;
  final bool busy;
  final VoidCallback onToggle;
  final VoidCallback onMove;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      color: cs.surfaceContainerLow,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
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
                  cacheWidth: 360,
                  cacheHeight: 540,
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
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: item.enabled ? cs.primary : Colors.black54,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      item.enabled ? 'In rotation' : 'Excluded',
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
            padding: const EdgeInsets.fromLTRB(9, 7, 8, 1),
            child: Text(
              item.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(9, 0, 8, 1),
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
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 0, 2, 3),
            child: Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    onPressed: busy ? null : onToggle,
                    icon: Icon(
                      item.enabled
                          ? Icons.check_circle_outline
                          : Icons.add_circle_outline,
                      size: 16,
                    ),
                    label: Text(item.enabled ? 'Selected' : 'Include'),
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Organize wallpaper',
                  enabled: !busy,
                  onSelected: (value) {
                    if (value == 'move') onMove();
                    if (value == 'delete') onRemove();
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: 'move',
                      child: ListTile(
                        leading: Icon(Icons.drive_file_move_outline),
                        title: Text('Move to folder'),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: ListTile(
                        leading: Icon(Icons.delete_outline_rounded),
                        title: Text('Delete from Noor'),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
