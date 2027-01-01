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

  Widget _metric(
    BuildContext context, {
    required String value,
    required String label,
    required IconData icon,
  }) {
    final theme = Theme.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(NoorSpacing.md),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.65)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 19, color: theme.colorScheme.primary),
            const SizedBox(height: NoorSpacing.sm),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _destination(
    BuildContext context, {
    required IconData icon,
    required String eyebrow,
    required String title,
    required String subtitle,
    required String trailing,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(NoorSpacing.md),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(icon, color: theme.colorScheme.onPrimaryContainer),
              ),
              const SizedBox(width: NoorSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      eyebrow.toUpperCase(),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: NoorSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    trailing,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: NoorSpacing.sm),
                  Icon(Icons.arrow_forward_rounded, size: 19, color: theme.colorScheme.primary),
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
    final totalLabel = builtinCount == null ? 'Built-in collection' : '$builtinCount photographs';
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        NoorSpacing.md,
        NoorSpacing.md,
        NoorSpacing.md,
        NoorSpacing.xl,
      ),
      children: [
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF174F4C), Color(0xFF092D2D)],
            ),
            borderRadius: BorderRadius.circular(26),
          ),
          child: Stack(
            children: [
              Positioned(
                right: -42,
                top: -52,
                child: Container(
                  width: 190,
                  height: 190,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0x55C6A66B), width: 1.2),
                  ),
                ),
              ),
              Positioned(
                right: 18,
                top: 22,
                child: Icon(
                  Icons.mosque_rounded,
                  size: 112,
                  color: const Color(0x24F7F5EF),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(NoorSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                      decoration: BoxDecoration(
                        color: const Color(0x22F7F5EF),
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(color: const Color(0x44F7F5EF)),
                      ),
                      child: const Text(
                        'NOOR  ·  PERSONAL SPACE',
                        style: TextStyle(
                          color: Color(0xFFE8D7B5),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.35,
                        ),
                      ),
                    ),
                    const SizedBox(height: NoorSpacing.lg),
                    const SizedBox(
                      width: 235,
                      child: Text(
                        'Your wallpaper,\nyour space.',
                        style: TextStyle(
                          color: Color(0xFFF7F5EF),
                          fontSize: 27,
                          height: 1.13,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.55,
                        ),
                      ),
                    ),
                    const SizedBox(height: NoorSpacing.sm),
                    const SizedBox(
                      width: 245,
                      child: Text(
                        'Explore Noor’s built-in collection, add your own photos, and personalise your live wallpaper.',
                        style: TextStyle(
                          color: Color(0xFFD8E5DE),
                          height: 1.45,
                        ),
                      ),
                    ),
                    const SizedBox(height: NoorSpacing.lg),
                    FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFF7F5EF),
                        foregroundColor: const Color(0xFF125352),
                      ),
                      onPressed: onBuiltInTap,
                      icon: const Icon(Icons.explore_outlined, size: 18),
                      label: const Text('Explore wallpapers'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: NoorSpacing.lg),
        Row(
          children: [
            Expanded(
              child: Text(
                'Your collection',
                style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            Text(
              'ON THIS DEVICE',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                letterSpacing: 1.0,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: NoorSpacing.sm),
        Row(
          children: [
            _metric(
              context,
              value: builtinCount?.toString() ?? '—',
              label: 'Built-in photos',
              icon: Icons.photo_library_outlined,
            ),
            const SizedBox(width: NoorSpacing.sm),
            _metric(
              context,
              value: importedPersonalCount.toString(),
              label: 'Personal photos',
              icon: Icons.collections_outlined,
            ),
            const SizedBox(width: NoorSpacing.sm),
            _metric(
              context,
              value: enabledPersonalCount.toString(),
              label: 'In rotation',
              icon: Icons.autorenew_rounded,
            ),
          ],
        ),
        const SizedBox(height: NoorSpacing.xl),
        Text(
          'Make it yours',
          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          'Choose a collection or fine-tune how your live wallpaper behaves.',
          style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: NoorSpacing.md),
        _destination(
          context,
          icon: Icons.landscape_outlined,
          eyebrow: 'Curated by Noor',
          title: 'Built-in photographs',
          subtitle: 'Mosques, gardens, skies and more',
          trailing: totalLabel,
          onTap: onBuiltInTap,
        ),
        const SizedBox(height: NoorSpacing.sm),
        _destination(
          context,
          icon: Icons.photo_library_outlined,
          eyebrow: 'Your private collection',
          title: 'My Wallpapers',
          subtitle: 'Import photos and organise folders',
          trailing: '$savedCount saved',
          onTap: onGalleryTap,
        ),
        const SizedBox(height: NoorSpacing.sm),
        _destination(
          context,
          icon: Icons.tune_rounded,
          eyebrow: 'Live experience',
          title: 'Live wallpaper & rotation',
          subtitle: 'Quran content, text style and automatic changes',
          trailing: 'Configure',
          onTap: onSettingsTap,
        ),
        const SizedBox(height: NoorSpacing.md),
        Container(
          padding: const EdgeInsets.all(NoorSpacing.md),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.shield_outlined, color: theme.colorScheme.primary, size: 20),
              const SizedBox(width: NoorSpacing.sm),
              Expanded(
                child: Text(
                  'Your personal photographs stay on this device. Noor keeps your original Gallery files unchanged.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
