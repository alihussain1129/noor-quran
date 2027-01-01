import 'package:flutter/material.dart';

import '../../../../app/design_system/noor_tokens.dart';
import '../../data/builtin_wallpaper_catalog.dart';

/// Collection overview, category navigation and selection actions.
class WallpaperBuiltinLibraryHeader extends StatelessWidget {
  const WallpaperBuiltinLibraryHeader({
    super.key,
    required this.categories,
    required this.categoryNames,
    required this.selectedCategoryId,
    required this.selectedCount,
    required this.totalCount,
    required this.busy,
    required this.categoryNamesLoading,
    required this.onSelectCategory,
    required this.onSelectAll,
    required this.onClear,
    required this.onResetCategoryName,
    required this.onRenameCategory,
  });

  final List<BuiltinWallpaperCategory> categories;
  final Map<String, String> categoryNames;
  final String selectedCategoryId;
  final int selectedCount;
  final int totalCount;
  final bool busy;
  final bool categoryNamesLoading;
  final ValueChanged<String> onSelectCategory;
  final VoidCallback onSelectAll;
  final VoidCallback onClear;
  final VoidCallback onResetCategoryName;
  final VoidCallback onRenameCategory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final hasCategory = selectedCategoryId != 'all';
    final matching = categories.where((item) => item.id == selectedCategoryId);
    final selectedName = !hasCategory
        ? 'All wallpapers'
        : matching.isEmpty
            ? 'Collection'
            : categoryNames[matching.first.id] ?? matching.first.defaultName;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Built-in wallpapers', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.3)),
        const SizedBox(height: NoorSpacing.xs),
        Text('Explore the collection and choose which designs join automatic rotation.', style: theme.textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant, height: 1.4)),
        const SizedBox(height: NoorSpacing.md),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: NoorSpacing.md, vertical: NoorSpacing.sm),
          decoration: BoxDecoration(color: colors.surfaceContainerLow, borderRadius: BorderRadius.circular(18)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: NoorSpacing.sm,
                runSpacing: NoorSpacing.xs,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('$totalCount wallpapers', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text('${categories.length} collections', style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
                    ],
                  ),
                  Text('$selectedCount selected', style: theme.textTheme.labelLarge?.copyWith(color: colors.primary, fontWeight: FontWeight.w700)),
                ],
              ),
              const SizedBox(height: NoorSpacing.md),
              Row(
                children: [
                  Expanded(child: Text('Include in rotation', style: theme.textTheme.labelMedium?.copyWith(color: colors.onSurfaceVariant))),
                  TextButton(onPressed: busy || selectedCount == totalCount ? null : onSelectAll, child: const Text('Select all')),
                  TextButton(onPressed: busy || selectedCount == 0 ? null : onClear, child: const Text('Clear')),
                ],
              ),
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: LinearProgressIndicator(
                  minHeight: 5,
                  value: totalCount == 0 ? 0 : selectedCount / totalCount,
                  backgroundColor: colors.surfaceContainerHighest,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: NoorSpacing.md),
        Row(
          children: [
            Expanded(child: Text('Collections', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
            if (hasCategory)
              PopupMenuButton<String>(
                tooltip: 'Collection options',
                enabled: !categoryNamesLoading && !busy,
                onSelected: (value) {
                  if (value == 'rename') onRenameCategory();
                  if (value == 'reset') onResetCategoryName();
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'rename', child: ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: Icon(Icons.edit_outlined), title: Text('Rename collection'))),
                  PopupMenuItem(value: 'reset', child: ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: Icon(Icons.restart_alt_rounded), title: Text('Reset name'))),
                ],
              ),
          ],
        ),
        const SizedBox(height: NoorSpacing.xs),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.only(right: NoorSpacing.sm),
                child: ChoiceChip(label: Text('All · $totalCount'), selected: selectedCategoryId == 'all', onSelected: busy ? null : (_) => onSelectCategory('all')),
              ),
              for (final category in categories)
                Padding(
                  padding: const EdgeInsets.only(right: NoorSpacing.sm),
                  child: ChoiceChip(
                    label: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 190),
                      child: Text(
                        '${categoryNames[category.id] ?? category.defaultName} · ${category.wallpaperIds.length}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    selected: selectedCategoryId == category.id,
                    onSelected: busy ? null : (_) => onSelectCategory(category.id),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: NoorSpacing.sm),
        Row(
          children: [
            Expanded(child: Text(selectedName, style: theme.textTheme.labelLarge?.copyWith(color: colors.onSurfaceVariant, fontWeight: FontWeight.w700))),
            Text('Tap to preview', style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant)),
          ],
        ),
      ],
    );
  }
}