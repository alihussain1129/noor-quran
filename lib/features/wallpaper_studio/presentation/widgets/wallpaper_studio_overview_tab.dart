import 'package:flutter/material.dart';

import '../../../../app/design_system/noor_tokens.dart';

/// Overview tab for Wallpaper Studio. Navigation and live counts are supplied
/// by the owning screen so this widget stays presentation-only.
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

  Widget _statPill(BuildContext context, String label, IconData icon) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16),
            const SizedBox(width: 6),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      );

  Widget _action({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) =>
      Card(
        margin: const EdgeInsets.only(bottom: NoorSpacing.sm),
        child: ListTile(
          leading: Icon(icon),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(subtitle),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: onTap,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final countLabel = builtinCount == null ? null : '$builtinCount photos';
    return ListView(
      padding: const EdgeInsets.all(NoorSpacing.md),
      children: [
        Container(
          padding: const EdgeInsets.all(NoorSpacing.lg),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: [
                Theme.of(context).colorScheme.secondaryContainer,
                Theme.of(context).colorScheme.surfaceContainerHigh,
              ],
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant
                  .withValues(alpha: 0.55),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.wallpaper_rounded, size: 30),
              const SizedBox(height: 12),
              Text(
                'Your wallpaper studio',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              const Text(
                'Build a calm, personal wallpaper from Noor’s built-in photographs and your own private Gallery collection.',
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  if (countLabel != null) ...[
                    _statPill(
                      context,
                      countLabel,
                      Icons.auto_awesome_outlined,
                    ),
                    const SizedBox(width: 8),
                  ],
                  _statPill(
                    context,
                    '$savedCount saved',
                    Icons.photo_library_outlined,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '$enabledPersonalCount personal photos selected for automatic rotation',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 4),
              Text(
                '$importedPersonalCount personal photos saved on this device',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        const SizedBox(height: NoorSpacing.lg),
        _action(
          icon: Icons.collections_bookmark_outlined,
          title: 'Built-in photographs',
          subtitle: builtinCount == null
              ? 'Explore and select Noor’s built-in photographs.'
              : 'Explore and select the $builtinCount built-in photographs.',
          onTap: onBuiltInTap,
        ),
        _action(
          icon: Icons.photo_library_outlined,
          title: 'My Gallery',
          subtitle: 'Manage saved photos and choose what rotates.',
          onTap: onGalleryTap,
        ),
        _action(
          icon: Icons.tune_rounded,
          title: 'Live wallpaper settings',
          subtitle: 'Configure content, clock, appearance and automatic changes.',
          onTap: onSettingsTap,
        ),
      ],
    );
  }
}
