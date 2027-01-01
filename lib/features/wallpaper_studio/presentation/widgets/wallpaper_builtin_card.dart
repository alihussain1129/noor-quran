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
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0x99000000)],
                  stops: [0.58, 1],
                ),
              ),
            ),
            Positioned(
              top: 7,
              right: 7,
              child: Material(
                color: selected ? colors.primary : Colors.black54,
                shape: const CircleBorder(),
                child: IconButton(
                  tooltip: selected
                      ? 'Remove from automatic rotation'
                      : 'Include in automatic rotation',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(width: 38, height: 38),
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
              left: 9,
              right: 9,
              bottom: 9,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      categoryName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        shadows: [Shadow(blurRadius: 7, color: Colors.black87)],
                      ),
                    ),
                  ),
                  if (selected) ...[
                    const SizedBox(width: 4),
                    const Icon(Icons.check_circle_rounded,
                        color: Colors.white, size: 16),
                  ],
                ],
              ),
            ),
            if (selected)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(color: colors.primary, width: 2.5),
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}