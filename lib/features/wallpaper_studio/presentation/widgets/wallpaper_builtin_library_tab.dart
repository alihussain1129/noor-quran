import 'package:flutter/material.dart';

import '../../../../app/design_system/noor_tokens.dart';
import '../../data/builtin_wallpaper_catalog.dart';
import '../../data/wallpaper_settings.dart';
import 'wallpaper_builtin_card.dart';
import 'wallpaper_builtin_library_header.dart';

/// Displays the built-in wallpaper catalogue and its selection controls.
class WallpaperBuiltinLibraryTab extends StatelessWidget {
  const WallpaperBuiltinLibraryTab({
    super.key,
    required this.catalogFuture,
    required this.categoryNamesFuture,
    required this.settings,
    required this.selectedCategoryId,
    required this.busy,
    required this.onSelectCategory,
    required this.onSelectAll,
    required this.onClear,
    required this.onResetCategoryName,
    required this.onRenameCategory,
    required this.onPreview,
    required this.onToggle,
  });

  final Future<BuiltinWallpaperCatalog> catalogFuture;
  final Future<Map<String, String>> categoryNamesFuture;
  final WallpaperSettings settings;
  final String selectedCategoryId;
  final bool busy;
  final ValueChanged<String> onSelectCategory;
  final Future<void> Function(BuiltinWallpaperCatalog) onSelectAll;
  final Future<void> Function() onClear;
  final Future<void> Function(
    BuiltinWallpaperCatalog,
    BuiltinWallpaperCategory,
  ) onResetCategoryName;
  final Future<void> Function(
    BuiltinWallpaperCatalog,
    BuiltinWallpaperCategory,
    String,
  ) onRenameCategory;
  final Future<void> Function(
    BuildContext,
    BuiltinWallpaperEntry,
    String,
  ) onPreview;
  final Future<void> Function(String) onToggle;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<BuiltinWallpaperCatalog>(
      future: catalogFuture,
      builder: (context, catalogSnapshot) {
        if (catalogSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (catalogSnapshot.hasError || !catalogSnapshot.hasData) {
          return Center(
            child: Text(
              'Built-in wallpapers could not be loaded: ${catalogSnapshot.error}',
            ),
          );
        }
        final catalog = catalogSnapshot.data!;
        return FutureBuilder<Map<String, String>>(
          future: categoryNamesFuture,
          builder: (context, namesSnapshot) {
            final names = namesSnapshot.data ??
                {for (final category in catalog.categories)
                  category.id: category.defaultName};
            final visible = catalog.images
                .where(
                  (image) =>
                      selectedCategoryId == 'all' ||
                      image.categoryId == selectedCategoryId,
                )
                .toList(growable: false);
            final validIds =
                catalog.images.map((image) => image.id).toSet();
            final selected = settings.selectedBuiltinWallpaperIds
                .where(validIds.contains)
                .toSet();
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
                    child: WallpaperBuiltinLibraryHeader(
                      categories: catalog.categories,
                      categoryNames: names,
                      selectedCategoryId: selectedCategoryId,
                      selectedCount: selected.length,
                      totalCount: catalog.images.length,
                      busy: busy,
                      categoryNamesLoading: namesSnapshot.connectionState ==
                          ConnectionState.waiting,
                      onSelectCategory: onSelectCategory,
                      onSelectAll: () => onSelectAll(catalog),
                      onClear: onClear,
                      onResetCategoryName: () {
                        final category = catalog.categories.firstWhere(
                          (item) => item.id == selectedCategoryId,
                        );
                        onResetCategoryName(catalog, category);
                      },
                      onRenameCategory: () {
                        final category = catalog.categories.firstWhere(
                          (item) => item.id == selectedCategoryId,
                        );
                        onRenameCategory(
                          catalog,
                          category,
                          names[category.id] ?? category.defaultName,
                        );
                      },
                    ),
                  ),
                ),
                if (visible.isEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      NoorSpacing.md,
                      NoorSpacing.sm,
                      NoorSpacing.md,
                      NoorSpacing.md,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(NoorSpacing.lg),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.photo_outlined,
                              size: 34,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            const SizedBox(height: NoorSpacing.sm),
                            Text(
                              'No photographs in this collection',
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: NoorSpacing.xs),
                            Text(
                              'Choose another collection to explore the built-in wallpapers.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.all(NoorSpacing.md),
                    sliver: SliverGrid(
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final entry = visible[index];
                      final categoryName =
                          names[entry.categoryId] ?? entry.categoryId;
                      return WallpaperBuiltinCard(
                        entry: entry,
                        categoryName: categoryName,
                        selected: selected.contains(entry.id),
                        busy: busy,
                        onPreview: () =>
                            onPreview(context, entry, categoryName),
                        onToggle: () => onToggle(entry.id),
                      );
                    }, childCount: visible.length),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 230,
                      crossAxisSpacing: NoorSpacing.sm,
                      mainAxisSpacing: NoorSpacing.sm,
                      childAspectRatio: 0.62,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
