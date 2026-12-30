import 'dart:typed_data';

import 'package:flutter/material.dart';

/// Presents a rendered built-in wallpaper preview with its category context.
class WallpaperBuiltinPreviewSheet extends StatelessWidget {
  const WallpaperBuiltinPreviewSheet({
    super.key,
    required this.imageBytes,
    required this.categoryName,
    required this.includesAyah,
  });

  final Uint8List imageBytes;
  final String categoryName;
  final bool includesAyah;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        height: MediaQuery.sizeOf(context).height * 0.86,
        margin: const EdgeInsets.all(12),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          children: [
            Expanded(
              child: Image.memory(imageBytes, fit: BoxFit.contain),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          categoryName,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          includesAyah
                              ? 'Photo with your current Ayah settings'
                              : 'Photo preview',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close preview',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
