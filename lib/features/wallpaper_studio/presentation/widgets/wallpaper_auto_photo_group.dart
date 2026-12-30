import 'package:flutter/material.dart';

import '../../data/wallpaper_library.dart';

class WallpaperAutoPhotoGroup extends StatelessWidget {
  const WallpaperAutoPhotoGroup({
    super.key,
    required this.title,
    required this.photos,
    required this.busy,
    required this.onSelectAll,
    required this.onClear,
    required this.onToggle,
  });

  final String title;
  final List<WallpaperImageEntry> photos;
  final bool busy;
  final VoidCallback onSelectAll;
  final VoidCallback onClear;
  final void Function(WallpaperImageEntry photo, bool selected) onToggle;

  @override
  Widget build(BuildContext context) {
    final selectedCount = photos.where((photo) => photo.enabled).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '$title · $selectedCount of ${photos.length} selected',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            if (photos.isNotEmpty) ...[
              TextButton(
                onPressed: busy ? null : onSelectAll,
                child: const Text('Select all'),
              ),
              TextButton(
                onPressed: busy ? null : onClear,
                child: const Text('Clear'),
              ),
            ],
          ],
        ),
        if (photos.isEmpty)
          const Text(
            'No gallery wallpapers added yet. Add photos from your phone in Wallpaper Studio.',
          )
        else
          for (final photo in photos)
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: photo.enabled,
              title: Text(
                photo.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: const Text('Saved privately on this device'),
              secondary: const Icon(Icons.image_outlined),
              onChanged: busy
                  ? null
                  : (checked) {
                      if (checked != null) onToggle(photo, checked);
                    },
            ),
      ],
    );
  }
}
