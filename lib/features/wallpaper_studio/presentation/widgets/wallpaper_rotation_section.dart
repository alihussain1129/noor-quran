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
    required this.testIntervalEnabled,
    required this.testIntervalMinutes,
    required this.onTestIntervalChanged,
    required this.onTestIntervalMinutesChanged,
  });

  final RotationInterval rotation;
  final bool hasLocation;
  final ValueChanged<RotationInterval> onChanged;
  final bool testIntervalEnabled;
  final int testIntervalMinutes;
  final ValueChanged<bool> onTestIntervalChanged;
  final ValueChanged<int> onTestIntervalMinutesChanged;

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
          title: const Text('Test wallpaper changes'),
          subtitle: const Text(
            'Temporarily change the wallpaper at a shorter interval, then '
            'return automatically to your selected schedule.',
          ),
          value: testIntervalEnabled,
          onChanged: onTestIntervalChanged,
        ),
        if (testIntervalEnabled) ...[
          Row(
            children: [
              const Expanded(child: Text('Test interval')),
              Text(
                '$testIntervalMinutes ${testIntervalMinutes == 1 ? 'minute' : 'minutes'}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          Slider(
            value: testIntervalMinutes.toDouble(),
            min: 1,
            max: 60,
            divisions: 59,
            label: '$testIntervalMinutes min',
            onChanged: (value) => onTestIntervalMinutesChanged(value.round()),
          ),
          Text(
            'The test runs for up to ${WallpaperSettings.maximumTestChanges} changes. '
            'After that, your normal schedule resumes. Set 1 minute for the fastest test.',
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
