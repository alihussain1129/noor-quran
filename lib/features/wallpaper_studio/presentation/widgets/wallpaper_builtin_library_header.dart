import 'package:flutter/material.dart';

import '../../../../app/design_system/noor_tokens.dart';
import '../../data/builtin_wallpaper_catalog.dart';

/// Presents built-in wallpaper library counts, category filters, and actions.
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
    final hasCategory = selectedCategoryId != 'all';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Built-in photographs',
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          '$totalCount photographs across ${categories.length} categories. '
          'Select the images you want included in automatic rotation. '
          'New photographs are not selected automatically.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: NoorSpacing.sm),
        Row(
          children: [
            Expanded(
              child: Text(
                '$selectedCount of $totalCount selected',
                style: Theme.of(context)
                    .textTheme
                    .labelLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            TextButton(
              onPressed:
                  busy || selectedCount == totalCount ? null : onSelectAll,
              child: const Text('Select all'),
            ),
            TextButton(
              onPressed: busy || selectedCount == 0 ? null : onClear,
              child: const Text('Clear'),
            ),
          ],
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: const Text('All'),
                  selected: selectedCategoryId == 'all',
                  onSelected: (_) => onSelectCategory('all'),
                ),
              ),
              for (final category in categories)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(
                      categoryNames[category.id] ?? category.defaultName,
                    ),
                    selected: selectedCategoryId == category.id,
                    onSelected: (_) => onSelectCategory(category.id),
                  ),
                ),
            ],
          ),
        ),
        if (hasCategory) ...[
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed:
                    categoryNamesLoading ? null : onResetCategoryName,
                icon: const Icon(Icons.restart_alt_rounded, size: 18),
                label: const Text('Reset name'),
              ),
              TextButton.icon(
                onPressed: categoryNamesLoading ? null : onRenameCategory,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Rename category'),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
