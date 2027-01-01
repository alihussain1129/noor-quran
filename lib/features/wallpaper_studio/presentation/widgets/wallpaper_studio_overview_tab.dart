import 'package:flutter/material.dart';

import '../../../../app/design_system/noor_tokens.dart';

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
    this.featuredAsset,
    this.enabledBuiltinCount = 0,
    this.rotationEnabled = false,
  });

  final int? builtinCount;
  final int savedCount;
  final int enabledPersonalCount;
  final int importedPersonalCount;
  final int enabledBuiltinCount;
  final bool rotationEnabled;
  final String? featuredAsset;
  final VoidCallback onBuiltInTap;
  final VoidCallback onGalleryTap;
  final VoidCallback onSettingsTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final totalInRotation = enabledPersonalCount + enabledBuiltinCount;
    final totalBuiltIn = builtinCount ?? 142;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        NoorSpacing.md,
        NoorSpacing.md,
        NoorSpacing.md,
        NoorSpacing.xl,
      ),
      children: [
        Text(
          'Your wallpaper space',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -.4,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Discover backgrounds and shape your live screen.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: NoorSpacing.md),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: SizedBox(
            height: 184,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (featuredAsset != null)
                  Image.asset(
                    featuredAsset!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => _fallback(),
                  )
                else
                  _fallback(),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x08000000), Color(0xD9082523)],
                    ),
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 15,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            rotationEnabled
                                ? Icons.autorenew_rounded
                                : Icons.wallpaper_outlined,
                            color: const Color(0xFFE9D7A8),
                            size: 15,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            rotationEnabled
                                ? 'AUTOMATIC ROTATION ON'
                                : 'YOUR PERSONAL WALLPAPER SPACE',
                            style: const TextStyle(
                              color: Color(0xFFE9D7A8),
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: .45,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 7),
                      const Text(
                        'A beautiful view, every day.',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -.35,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '$totalBuiltIn built-in backgrounds to explore',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 7),
                      InkWell(
                        onTap: onBuiltInTap,
                        borderRadius: BorderRadius.circular(20),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Explore backgrounds',
                                style: TextStyle(
                                  color: Color(0xFFE9D7A8),
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                              SizedBox(width: 5),
                              Icon(
                                Icons.arrow_forward_rounded,
                                color: Color(0xFFE9D7A8),
                                size: 16,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: NoorSpacing.lg),
        Row(
          children: [
            Expanded(
              child: Text(
                'Your collection',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            TextButton(
              onPressed: onGalleryTap,
              child: const Text('Manage'),
            ),
          ],
        ),
        const SizedBox(height: NoorSpacing.xs),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: NoorSpacing.md,
            vertical: NoorSpacing.md,
          ),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(17),
            border: Border.all(
              color: colors.outlineVariant.withValues(alpha: .65),
            ),
          ),
          child: Row(
            children: [
              Expanded(child: _stat(context, '$totalBuiltIn', 'Built-in')),
              _divider(context),
              Expanded(
                child: _stat(context, '$importedPersonalCount', 'Personal'),
              ),
              _divider(context),
              Expanded(child: _stat(context, '$totalInRotation', 'Selected')),
            ],
          ),
        ),
        const SizedBox(height: NoorSpacing.lg),
        Text(
          'Studio settings',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: NoorSpacing.sm),
        _ActionTile(
          icon: Icons.photo_library_outlined,
          title: 'My Wallpapers',
          subtitle: 'Your photos and folders',
          trailing: '$savedCount saved',
          onTap: onGalleryTap,
        ),
        const SizedBox(height: NoorSpacing.sm),
        _ActionTile(
          icon: Icons.tune_rounded,
          title: 'Live Wallpaper',
          subtitle: 'Content, appearance and rotation',
          trailing: 'Configure',
          onTap: onSettingsTap,
        ),
        const SizedBox(height: NoorSpacing.md),
        Container(
          padding: const EdgeInsets.all(NoorSpacing.md),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(15),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.shield_outlined,
                size: 18,
                color: colors.primary,
              ),
              const SizedBox(width: NoorSpacing.sm),
              Expanded(
                child: Text(
                  'Your personal photos stay on this device. Original Gallery files are never changed.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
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

  Widget _stat(BuildContext context, String value, String label) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w900,
            color: theme.colorScheme.primary,
            letterSpacing: -.5,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _divider(BuildContext context) => Container(
        width: 1,
        height: 37,
        margin: const EdgeInsets.symmetric(horizontal: NoorSpacing.sm),
        color: Theme.of(context).colorScheme.outlineVariant,
      );

  Widget _fallback() => const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF7D9C8B),
              Color(0xFF174D46),
              Color(0xFF082E2B),
            ],
          ),
        ),
        child: Center(
          child: Icon(
            Icons.mosque_rounded,
            color: Color(0x66FFFFFF),
            size: 78,
          ),
        ),
      );
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: NoorSpacing.md,
            vertical: NoorSpacing.sm + 2,
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: colors.onPrimaryContainer, size: 20),
              ),
              const SizedBox(width: NoorSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: NoorSpacing.xs),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    trailing,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: colors.primary,
                    size: 20,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
