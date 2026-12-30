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
    final selectedCount = visibleGallery.where((item) => item.enabled).length;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.all(NoorSpacing.md),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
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
                        style: Theme.of(context).textTheme.labelLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: busy ||
                              selectedCount == visibleGallery.length
                          ? null
                          : () => onSetGroupEnabled(visibleGallery, true),
                      icon: const Icon(Icons.select_all_rounded, size: 17),
                      label: const Text('Select all'),
                    ),
                    TextButton(
                      onPressed: busy || selectedCount == 0
                          ? null
                          : () => onSetGroupEnabled(visibleGallery, false),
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
              NoorSpacing.md,
              0,
              NoorSpacing.md,
              NoorSpacing.md,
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
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            NoorSpacing.md,
            0,
            NoorSpacing.md,
            NoorSpacing.lg,
          ),
          sliver: SliverToBoxAdapter(
            child: FilledButton.icon(
              onPressed: busy ? null : onAdd,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: const Text('Add photos from Gallery'),
            ),
          ),
        ),
      ],
    );
  }
}
