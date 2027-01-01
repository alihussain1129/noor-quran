import 'package:flutter/material.dart';

import '../../../../app/design_system/noor_tokens.dart';
import '../../data/wallpaper_library.dart';
import 'wallpaper_gallery_header.dart';

/// Displays the personal wallpaper collection and its folder controls.
class WallpaperMyWallpapersTab extends StatelessWidget {
  const WallpaperMyWallpapersTab({
    super.key,
    required this.gallery,
    required this.visibleGallery,
    required this.folders,
    required this.selectedFolder,
    required this.busy,
    required this.onAdd,
    required this.onCreateFolder,
    required this.onSelectFolder,
    required this.onRenameFolder,
    required this.onDeleteFolder,
    required this.onSetGroupEnabled,
    required this.itemBuilder,
  });

  final List<WallpaperImageEntry> gallery;
  final List<WallpaperImageEntry> visibleGallery;
  final List<String> folders;
  final String selectedFolder;
  final bool busy;
  final VoidCallback onAdd;
  final VoidCallback onCreateFolder;
  final ValueChanged<String> onSelectFolder;
  final VoidCallback onRenameFolder;
  final VoidCallback onDeleteFolder;
  final Future<void> Function(List<WallpaperImageEntry>, bool)
      onSetGroupEnabled;
  final Widget Function(WallpaperImageEntry) itemBuilder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final selectedCount = visibleGallery.where((item) => item.enabled).length;

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            NoorSpacing.md,
            NoorSpacing.md,
            NoorSpacing.md,
            NoorSpacing.sm,
          ),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WallpaperGalleryHeader(
                  gallery: gallery,
                  folders: folders,
                  selectedFolder: selectedFolder,
                  busy: busy,
                  selectedCount: selectedCount,
                  visibleCount: visibleGallery.length,
                  onAdd: onAdd,
                  onCreateFolder: onCreateFolder,
                  onSelectFolder: onSelectFolder,
                  onRenameFolder: onRenameFolder,
                  onDeleteFolder: onDeleteFolder,
                ),
                const SizedBox(height: NoorSpacing.md),
                if (gallery.isEmpty)
                  _emptyState(
                    context,
                    icon: Icons.photo_library_outlined,
                    title: 'Your collection is empty',
                    description:
                        'Add photos from your phone. They stay in your personal collection on this device.',
                    action: FilledButton.tonalIcon(
                      onPressed: busy ? null : onAdd,
                      icon: const Icon(Icons.add_photo_alternate_outlined),
                      label: const Text('Add photos'),
                    ),
                  )
                else if (visibleGallery.isEmpty)
                  _emptyState(
                    context,
                    icon: Icons.folder_open_outlined,
                    title: 'This folder is empty',
                    description:
                        'Add photos here, or move existing wallpapers into this folder.',
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: NoorSpacing.md,
                      vertical: NoorSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: NoorSpacing.sm,
                      runSpacing: 2,
                      children: [
                        Text(
                          '$selectedCount of ${visibleGallery.length} in rotation',
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Wrap(
                          spacing: NoorSpacing.xs,
                          children: [
                            TextButton(
                              onPressed: busy || selectedCount == visibleGallery.length
                                  ? null
                                  : () => onSetGroupEnabled(visibleGallery, true),
                              child: const Text('Include all'),
                            ),
                            TextButton(
                              onPressed: busy || selectedCount == 0
                                  ? null
                                  : () => onSetGroupEnabled(visibleGallery, false),
                              child: const Text('Clear'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (visibleGallery.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              NoorSpacing.md,
              NoorSpacing.xs,
              NoorSpacing.md,
              NoorSpacing.xl,
            ),
            sliver: SliverGrid(
              delegate: SliverChildBuilderDelegate(
                (context, index) => itemBuilder(visibleGallery[index]),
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
      ],
    );
  }

  Widget _emptyState(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String description,
    Widget? action,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(NoorSpacing.xl),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Icon(icon, size: 32, color: colors.primary),
          const SizedBox(height: NoorSpacing.sm),
          Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: NoorSpacing.xs),
          Text(
            description,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
              height: 1.4,
            ),
          ),
          if (action != null) ...[
            const SizedBox(height: NoorSpacing.md),
            action,
          ],
        ],
      ),
    );
  }
}