import 'package:flutter/material.dart';

import '../../../../app/design_system/noor_tokens.dart';
import '../../data/wallpaper_settings.dart';

/// Presents the content-source choice and its availability status.
class WallpaperContentModeSection extends StatelessWidget {
  const WallpaperContentModeSection({
    super.key,
    required this.mode,
    required this.hadithStatus,
    required this.onChanged,
  });

  final ContentMode mode;
  final String hadithStatus;
  final ValueChanged<ContentMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(
            top: NoorSpacing.lg,
            bottom: NoorSpacing.sm,
          ),
          child: Text(
            'What to show',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        SegmentedButton<ContentMode>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: ContentMode.quran, label: Text('Quran')),
            ButtonSegment(value: ContentMode.hadith, label: Text('Hadith')),
            ButtonSegment(value: ContentMode.mixed, label: Text('Mixed')),
          ],
          selected: {mode},
          onSelectionChanged: (selection) => onChanged(selection.first),
        ),
        const SizedBox(height: NoorSpacing.sm),
        Text(hadithStatus),
      ],
    );
  }
}
