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
    final hasCategory = selectedCategoryId != 'all';
    final matchingCategories = categories.where((item) => item.id == selectedCategoryId);
    final selectedName = !hasCategory
        ? 'All photographs'
        : matchingCategories.isEmpty
            ? 'Collection'
            : categoryNames[matchingCategories.first.id] ?? matchingCategories.first.defaultName;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'A collection of places and moments',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          'Explore Noor’s curated photographs. Select the ones you want to include in automatic rotation.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            height: 1.4,
          ),
        ),
        const SizedBox(height: NoorSpacing.md),
        Container(
          padding: const EdgeInsets.all(NoorSpacing.md),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.55),
            ),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.collections_bookmark_outlined,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: NoorSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$totalCount photographs',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '${categories.length} curated collections',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '$selectedCount of $totalCount',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: NoorSpacing.md),
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: LinearProgressIndicator(
                  minHeight: 6,
                  value: totalCount == 0 ? 0 : selectedCount / totalCount,
                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                ),
              ),
              const SizedBox(height: NoorSpacing.xs),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Selected across all collections',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: busy || selectedCount == totalCount
                        ? null
                        : onSelectAll,
                    child: const Text('Select all'),
                  ),
                  TextButton(
                    onPressed: busy || selectedCount == 0 ? null : onClear,
                    child: const Text('Clear'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: NoorSpacing.lg),
        Row(
          children: [
            Expanded(
              child: Text(
                'Browse collections',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (hasCategory)
              PopupMenuButton<String>(
                tooltip: 'Collection options',
                enabled: !categoryNamesLoading,
                onSelected: (value) {
                  if (value == 'rename') onRenameCategory();
                  if (value == 'reset') onResetCategoryName();
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: 'rename',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.edit_outlined),
                      title: Text('Rename collection'),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'reset',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.restart_alt_rounded),
                      title: Text('Reset name'),
                    ),
                  ),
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
                child: ChoiceChip(
                  label: const Text('All'),
                  selected: selectedCategoryId == 'all',
                  onSelected: (_) => onSelectCategory('all'),
                ),
              ),
              for (final category in categories)
                Padding(
                  padding: const EdgeInsets.only(right: NoorSpacing.sm),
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
        const SizedBox(height: NoorSpacing.sm),
        Row(
          children: [
            Expanded(
              child: Text(
                selectedName,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              'Tap a photo to preview',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
