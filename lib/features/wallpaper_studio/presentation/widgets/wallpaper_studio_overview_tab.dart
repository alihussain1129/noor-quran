import 'package:flutter/material.dart';

import '../../../../app/design_system/noor_tokens.dart';

/// Editorial overview for the Wallpaper Studio. Actions and live counts are
/// supplied by the owning screen; this widget does not own persistence.
class WallpaperStudioOverviewTab extends StatelessWidget {
  const WallpaperStudioOverviewTab({
    super.key,
    required this.builtinCount,
    required this.savedCount,
    required this.enabledPersonalCount,
    required this.importedPersonalCount,
    required this.onBuiltInTap,
    required this.onGalleryTap,
    required this.onSettingsTap,
  });

  final int? builtinCount;
  final int savedCount;
  final int enabledPersonalCount;
  final int importedPersonalCount;
  final VoidCallback onBuiltInTap;
  final VoidCallback onGalleryTap;
  final VoidCallback onSettingsTap;

  Widget _destination(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required String trailing,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(NoorSpacing.md),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: colors.primary),
              ),
              const SizedBox(width: NoorSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 3),
                    Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
                  ],
                ),
              ),
              const SizedBox(width: NoorSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(trailing, style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant)),
                  const SizedBox(height: 4),
                  Icon(Icons.arrow_forward_rounded, size: 18, color: colors.primary),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final totalLabel = builtinCount == null ? 'Built-in collection' : '$builtinCount photos';

    return ListView(
      padding: const EdgeInsets.fromLTRB(NoorSpacing.md, NoorSpacing.lg, NoorSpacing.md, NoorSpacing.xl),
      children: [
        Text('Wallpaper Studio', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5)),
        const SizedBox(height: NoorSpacing.xs),
        Text('A quieter, more personal look for your screen.', style: theme.textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant)),
        const SizedBox(height: NoorSpacing.lg),
        Material(
          color: colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            onTap: onBuiltInTap,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.all(NoorSpacing.lg),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Find your background', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                        const SizedBox(height: NoorSpacing.xs),
                        Text('Browse the built-in collection and choose what belongs in your rotation.', style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant, height: 1.4)),
                        const SizedBox(height: NoorSpacing.md),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('Explore collection', style: theme.textTheme.labelLarge?.copyWith(color: colors.primary, fontWeight: FontWeight.w700)),
                            const SizedBox(width: 5),
                            Icon(Icons.arrow_forward_rounded, size: 17, color: colors.primary),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: NoorSpacing.sm),
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(color: colors.primaryContainer, borderRadius: BorderRadius.circular(17)),
                    child: Icon(Icons.wallpaper_outlined, size: 27, color: colors.onPrimaryContainer),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: NoorSpacing.xl),
        Text('Your library', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: NoorSpacing.sm),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: NoorSpacing.md, vertical: NoorSpacing.md),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.55)),
          ),
          child: Row(
            children: [
              Expanded(child: _summary(context, builtinCount?.toString() ?? '—', 'Built-in')),
              _separator(context),
              Expanded(child: _summary(context, importedPersonalCount.toString(), 'Personal')),
              _separator(context),
              Expanded(child: _summary(context, enabledPersonalCount.toString(), 'In rotation')),
            ],
          ),
        ),
        const SizedBox(height: NoorSpacing.xl),
        Text('Manage', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: NoorSpacing.sm),
        _destination(context, icon: Icons.photo_library_outlined, title: 'My Wallpapers', subtitle: 'Your photos and organised folders', trailing: '$savedCount saved', onTap: onGalleryTap),
        const SizedBox(height: NoorSpacing.sm),
        _destination(context, icon: Icons.tune_rounded, title: 'Live wallpaper & rotation', subtitle: 'Content, text appearance and schedule', trailing: 'Settings', onTap: onSettingsTap),
        const SizedBox(height: NoorSpacing.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.shield_outlined, size: 18, color: colors.onSurfaceVariant),
            const SizedBox(width: NoorSpacing.sm),
            Expanded(child: Text('Your personal photos stay on this device. Original Gallery files are left unchanged.', style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant, height: 1.4))),
          ],
        ),
        const SizedBox(height: NoorSpacing.sm),
        Text(totalLabel, style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant)),
      ],
    );
  }

  Widget _summary(BuildContext context, String value, String label) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: theme.colorScheme.primary)),
        const SizedBox(height: 2),
        Text(label, style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
      ],
    );
  }

  Widget _separator(BuildContext context) => Container(
        width: 1,
        height: 34,
        margin: const EdgeInsets.symmetric(horizontal: NoorSpacing.sm),
        color: Theme.of(context).colorScheme.outlineVariant,
      );
}