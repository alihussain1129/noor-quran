import 'package:flutter/material.dart';

import '../../data/builtin_wallpaper_catalog.dart';

/// Presentation-only card for a built-in wallpaper. Selection and preview
/// operations remain owned by WallpaperLibraryScreen.
class WallpaperBuiltinCard extends StatelessWidget {
  const WallpaperBuiltinCard({
    super.key,
    required this.entry,
    required this.categoryName,
    required this.selected,
    required this.busy,
    required this.onPreview,
    required this.onToggle,
  });

  final BuiltinWallpaperEntry entry;
  final String categoryName;
  final bool selected;
  final bool busy;
  final VoidCallback onPreview;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPreview,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              entry.asset,
              fit: BoxFit.cover,
              cacheWidth: 360,
              cacheHeight: 540,
              filterQuality: FilterQuality.low,
              gaplessPlayback: true,
            ),
            Positioned(
              top: 6,
              right: 6,
              child: Material(
                color: selected ? colors.primary : Colors.black54,
                shape: const CircleBorder(),
                child: IconButton(
                  tooltip: selected
                      ? 'Remove from automatic rotation'
                      : 'Include in automatic rotation',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(
                    width: 38,
                    height: 38,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: busy ? null : onToggle,
                  icon: Icon(
                    selected ? Icons.check_rounded : Icons.add_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 8,
              right: 8,
              bottom: 8,
              child: Text(
                categoryName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  shadows: [
                    Shadow(
                      blurRadius: 6,
                      color: Colors.black,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
