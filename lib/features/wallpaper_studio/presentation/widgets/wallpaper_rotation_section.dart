import 'package:flutter/material.dart';

import '../../data/wallpaper_settings.dart';
import '../../../../app/design_system/noor_tokens.dart';

String _rotationLabel(RotationInterval rotation) => switch (rotation) {
  RotationInterval.manual => 'Manual (never changes)',
  RotationInterval.every12h => 'Every 12 hours',
  RotationInterval.daily => 'Daily',
  RotationInterval.weekly => 'Weekly',
  RotationInterval.byPrayer => 'At each prayer time',
};

/// Presents wallpaper timing choices without owning settings persistence.
class WallpaperRotationSection extends StatelessWidget {
  const WallpaperRotationSection({
    super.key,
    required this.rotation,
    required this.hasLocation,
    required this.onChanged,
  });

  final RotationInterval rotation;
  final bool hasLocation;
  final ValueChanged<RotationInterval> onChanged;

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
            'When to change',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Wrap(
          spacing: NoorSpacing.sm,
          runSpacing: NoorSpacing.sm,
          children: [
            for (final option in RotationInterval.values)
              ChoiceChip(
                label: Text(_rotationLabel(option)),
                selected: rotation == option,
                onSelected: (_) => onChanged(option),
              ),
          ],
        ),
        if (rotation == RotationInterval.byPrayer && !hasLocation)
          const Padding(
            padding: EdgeInsets.only(top: NoorSpacing.sm),
            child: Text(
              'No location is saved yet, so it will change every 12 hours. '
              'Set your location in the Prayer tab.',
            ),
          ),
      ],
    );
  }
}
