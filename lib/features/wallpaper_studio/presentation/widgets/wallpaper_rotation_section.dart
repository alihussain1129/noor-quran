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

  String _durationLabel(int totalMinutes) {
    final days = totalMinutes ~/ 1440;
    final hours = (totalMinutes % 1440) ~/ 60;
    final minutes = totalMinutes % 60;
    return [
      if (days > 0) '$days ${days == 1 ? 'day' : 'days'}',
      if (hours > 0) '$hours ${hours == 1 ? 'hour' : 'hours'}',
      if (minutes > 0) '$minutes ${minutes == 1 ? 'minute' : 'minutes'}',
    ].join(' ');
  }

  Future<void> _editCustomInterval(BuildContext context) async {
    final days = TextEditingController(text: '${customIntervalMinutes ~/ 1440}');
    final hours = TextEditingController(
      text: '${(customIntervalMinutes % 1440) ~/ 60}',
    );
    final minutes = TextEditingController(
      text: '${customIntervalMinutes % 60}',
    );
    String? error;
    final result = await showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Custom wallpaper interval'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Choose how long each wallpaper should stay.'),
              const SizedBox(height: NoorSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: days,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Days'),
                    ),
                  ),
                  const SizedBox(width: NoorSpacing.sm),
                  Expanded(
                    child: TextField(
                      controller: hours,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Hours'),
                    ),
                  ),
                  const SizedBox(width: NoorSpacing.sm),
                  Expanded(
                    child: TextField(
                      controller: minutes,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Minutes'),
                    ),
                  ),
                ],
              ),
              if (error != null) ...[
                const SizedBox(height: NoorSpacing.sm),
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: NoorSpacing.sm),
              Text(
                'From 1 minute up to 365 days.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final d = int.tryParse(days.text.trim());
                final h = int.tryParse(hours.text.trim());
                final m = int.tryParse(minutes.text.trim());
                if (d == null ||
                    h == null ||
                    m == null ||
                    d < 0 ||
                    d > 365 ||
                    h < 0 ||
                    h > 23 ||
                    m < 0 ||
                    m > 59 ||
                    (d == 0 && h == 0 && m == 0)) {
                  setDialogState(() {
                    error = 'Enter 0–365 days, 0–23 hours and 0–59 minutes. '
                        'The total must be at least 1 minute.';
                  });
                  return;
                }
                final total = d * 1440 + h * 60 + m;
                if (total > WallpaperSettings.maximumCustomIntervalMinutes) {
                  setDialogState(() => error = 'The maximum is 365 days.');
                  return;
                }
                Navigator.pop(dialogContext, total);
              },
              child: const Text('Save interval'),
            ),
          ],
        ),
      ),
    );
    days.dispose();
    hours.dispose();
    minutes.dispose();
    if (result != null) onCustomIntervalMinutesChanged(result);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: NoorSpacing.md, bottom: NoorSpacing.sm),
          child: Row(
            children: [
              Container(
                width: 3,
                height: 17,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 9),
              Text(
                'Change schedule',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
            ],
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
                onSelected: customIntervalEnabled ? null : (_) => onChanged(option),
              ),
          ],
        ),
        if (customIntervalEnabled)
          Padding(
            padding: const EdgeInsets.only(top: NoorSpacing.sm),
            child: Text(
              'Preset schedules are paused while your custom interval is active.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
        const SizedBox(height: NoorSpacing.md),
        SwitchListTile(
          dense: true,
          visualDensity: VisualDensity.compact,
          contentPadding: const EdgeInsets.symmetric(horizontal: 8),
          title: const Text('Use a custom interval'),
          subtitle: const Text(
            'Set any interval from 1 minute up to 365 days. '
            'Your choice stays active until you change it.',
          ),
          value: customIntervalEnabled,
          onChanged: onCustomIntervalChanged,
        ),
        if (customIntervalEnabled) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(NoorSpacing.md),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 20,
                  color: Theme.of(context).colorScheme.onSecondaryContainer,
                ),
                const SizedBox(width: NoorSpacing.sm),
                Expanded(
                  child: Text(
                    'Your custom interval takes priority over the preset above. Turn it off to use the selected preset again.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context)
                              .colorScheme
                              .onSecondaryContainer,
                          height: 1.35,
                        ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: NoorSpacing.sm),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Change every ${_durationLabel(customIntervalMinutes)}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => _editCustomInterval(context),
                icon: const Icon(Icons.edit_rounded, size: 18),
                label: const Text('Choose time'),
              ),
            ],
          ),
          Text(
            'The countdown stays anchored to when you enable or change this interval. '
            'Background refreshes will not restart it.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        if (rotation == RotationInterval.byPrayer && !hasLocation)
          Container(
            margin: const EdgeInsets.only(top: NoorSpacing.sm),
            padding: const EdgeInsets.all(NoorSpacing.md),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.errorContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.location_off_outlined,
                  color: Theme.of(context).colorScheme.onErrorContainer,
                ),
                const SizedBox(width: NoorSpacing.sm),
                Expanded(
                  child: Text(
                    'Prayer-time rotation needs a saved location. Until you set one in the Prayer tab, Noor uses the 12-hour fallback.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onErrorContainer,
                          height: 1.35,
                        ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
