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
    required this.customIntervalEnabled,
    required this.customIntervalMinutes,
    required this.onCustomIntervalChanged,
    required this.onCustomIntervalMinutesChanged,
  });

  final RotationInterval rotation;
  final bool hasLocation;
  final ValueChanged<RotationInterval> onChanged;
  final bool customIntervalEnabled;
  final int customIntervalMinutes;
  final ValueChanged<bool> onCustomIntervalChanged;
  final ValueChanged<int> onCustomIntervalMinutesChanged;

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
        const SizedBox(height: NoorSpacing.md),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Use a custom interval'),
          subtitle: const Text(
            'Change the wallpaper at your chosen interval continuously.',
          ),
          value: customIntervalEnabled,
          onChanged: onCustomIntervalChanged,
        ),
        if (customIntervalEnabled) ...[
          Row(
            children: [
              const Expanded(child: Text('Change every')),
              Text(
                '$customIntervalMinutes ${customIntervalMinutes == 1 ? 'minute' : 'minutes'}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          Slider(
            value: customIntervalMinutes.toDouble(),
            min: 1,
            max: 1440,
            divisions: 1439,
            label: '$customIntervalMinutes min',
            onChanged: (value) => onCustomIntervalMinutesChanged(value.round()),
          ),
          Text(
            'Your custom interval stays active until you change this setting. Choose from 1 minute to 24 hours.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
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
