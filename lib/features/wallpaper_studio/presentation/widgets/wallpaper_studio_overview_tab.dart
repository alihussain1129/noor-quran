import 'package:flutter/material.dart';

import '../../../../app/design_system/noor_tokens.dart';

class WallpaperStudioOverviewTab extends StatelessWidget {
  const WallpaperStudioOverviewTab({
    super.key, required this.builtinCount, required this.savedCount,
    required this.enabledPersonalCount, required this.importedPersonalCount,
    required this.onBuiltInTap, required this.onGalleryTap, required this.onSettingsTap,
    this.featuredAsset, this.enabledBuiltinCount = 0, this.rotationEnabled = false,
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(NoorSpacing.md, NoorSpacing.md, NoorSpacing.md, NoorSpacing.xl),
      children: [
        Text('A quieter space for your screen', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -.45)),
        const SizedBox(height: 5),
        Text('Choose a background that feels like yours.', style: theme.textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant)),
        const SizedBox(height: NoorSpacing.md),
        ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: SizedBox(
            height: 236,
            child: Stack(fit: StackFit.expand, children: [
              if (featuredAsset != null)
                Image.asset(featuredAsset!, fit: BoxFit.cover, errorBuilder: (_, _, _) => _fallback())
              else _fallback(),
              const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x12000000), Color(0xD9082523)]))),
              Positioned(left: 18, right: 18, bottom: 18, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: rotationEnabled ? const Color(0xFFE4EEDC) : const Color(0xFFF1E8D7),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Text(
                    rotationEnabled ? 'AUTOMATIC ROTATION ON' : 'AUTOMATIC ROTATION OFF',
                    style: const TextStyle(
                      color: Color(0xFF173F38), fontSize: 10,
                      fontWeight: FontWeight.w900, letterSpacing: .35,
                    ),
                  ),
                ),
                const SizedBox(height: 7),
                Container(padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6), decoration: BoxDecoration(color: const Color(0xFFE9D7A8), borderRadius: BorderRadius.circular(30)), child: Text('${builtinCount ?? 142} built-in backgrounds', style: const TextStyle(color: Color(0xFF173F38), fontSize: 11, fontWeight: FontWeight.w800))),
                const SizedBox(height: 9),
                const Text('Find your background', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -.3)),
                const SizedBox(height: 3),
                const Text('Explore the collection and choose what belongs in your rotation.', style: TextStyle(color: Colors.white, fontSize: 12, height: 1.35)),
                const SizedBox(height: 10),
                InkWell(onTap: onBuiltInTap, borderRadius: BorderRadius.circular(24), child: const Padding(padding: EdgeInsets.symmetric(vertical: 4), child: Row(mainAxisSize: MainAxisSize.min, children: [Text('Explore collection', style: TextStyle(color: Color(0xFFE9D7A8), fontWeight: FontWeight.w800)), SizedBox(width: 6), Icon(Icons.arrow_forward_rounded, color: Color(0xFFE9D7A8), size: 17)]))),
              ])),
            ]),
          ),
        ),
        const SizedBox(height: NoorSpacing.lg),
        Row(children: [Expanded(child: Text('Your library', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -.35))), TextButton(onPressed: onGalleryTap, child: const Text('Manage'))]),
        const SizedBox(height: NoorSpacing.sm),
        Container(padding: const EdgeInsets.symmetric(horizontal: NoorSpacing.md, vertical: NoorSpacing.md), decoration: BoxDecoration(color: colors.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: colors.outlineVariant.withValues(alpha: .65))), child: Row(children: [Expanded(child: _stat(context, builtinCount?.toString() ?? '—', 'Built-in')), _divider(context), Expanded(child: _stat(context, importedPersonalCount.toString(), 'Personal')), _divider(context), Expanded(child: _stat(context, totalInRotation.toString(), 'In rotation'))])),
        const SizedBox(height: NoorSpacing.lg),
        Text('Manage your wallpapers', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -.35)),
        const SizedBox(height: NoorSpacing.sm),
        _ActionTile(icon: Icons.photo_library_outlined, title: 'My Wallpapers', subtitle: 'Your photos, folders and collections', trailing: '$savedCount saved', onTap: onGalleryTap),
        const SizedBox(height: NoorSpacing.sm),
        _ActionTile(icon: Icons.tune_rounded, title: 'Live Wallpaper', subtitle: 'Content, text appearance and rotation', trailing: 'Settings', onTap: onSettingsTap),
        const SizedBox(height: NoorSpacing.md),
        Container(padding: const EdgeInsets.all(NoorSpacing.md), decoration: BoxDecoration(color: colors.surfaceContainerLow, borderRadius: BorderRadius.circular(16)), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(Icons.shield_outlined, size: 19, color: colors.primary), const SizedBox(width: NoorSpacing.sm), Expanded(child: Text('Your personal photos stay on this device. Original Gallery files are left unchanged.', style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant, height: 1.4)))])),
      ],
    );
  }

  Widget _stat(BuildContext context, String value, String label) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(value, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900, color: Theme.of(context).colorScheme.primary, letterSpacing: -.7)), const SizedBox(height: 3), Text(label, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant))]);
  Widget _divider(BuildContext context) => Container(width: 1, height: 42, margin: const EdgeInsets.symmetric(horizontal: NoorSpacing.sm), color: Theme.of(context).colorScheme.outlineVariant);
  Widget _fallback() => const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF7D9C8B), Color(0xFF174D46), Color(0xFF082E2B)])), child: Center(child: Icon(Icons.mosque_rounded, color: Color(0x66FFFFFF), size: 86)));
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({required this.icon, required this.title, required this.subtitle, required this.trailing, required this.onTap});
  final IconData icon; final String title; final String subtitle; final String trailing; final VoidCallback onTap;
  @override Widget build(BuildContext context) {
    final theme = Theme.of(context); final colors = theme.colorScheme;
    return Material(color: colors.surface, borderRadius: BorderRadius.circular(18), child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(18), child: Padding(padding: const EdgeInsets.all(NoorSpacing.md), child: Row(children: [
      Container(width: 46, height: 46, decoration: BoxDecoration(color: colors.primaryContainer, borderRadius: BorderRadius.circular(15)), child: Icon(icon, color: colors.onPrimaryContainer)),
      const SizedBox(width: NoorSpacing.md),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)), const SizedBox(height: 3), Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant))])),
      const SizedBox(width: NoorSpacing.xs),
      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text(trailing, style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant)), const SizedBox(height: 4), Icon(Icons.chevron_right_rounded, color: colors.primary)]),
    ]))));
  }
}