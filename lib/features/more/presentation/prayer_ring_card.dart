import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../prayer/data/prayer_alarm_scheduler.dart';
import '../../prayer/data/prayer_settings.dart';
import 'hijri_widgets.dart';

/// Lets the five daily prayers ring like an alarm clock, with a tone you pick.
class PrayerRingCard extends ConsumerWidget {
  const PrayerRingCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(prayerSettingsProvider);
    final n = ref.read(prayerSettingsProvider.notifier);
    final cs = Theme.of(context).colorScheme;
    final ready = s.alarmsEnabled && s.hasLocation;

    return SoftCard(
      padding: const EdgeInsets.symmetric(vertical: NoorSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ListTile(
            leading: IconBadge(Icons.alarm_rounded),
            title: Text(
              'Ring like an alarm',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text('Prayer times ring until you press Stop.'),
          ),
          SwitchListTile.adaptive(
            title: const Text('Prayers ring like an alarm'),
            subtitle: Text(
              ready
                  ? 'Instead of a quiet notification'
                  : 'Turn on prayer notifications first.',
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
            value: s.ringPrayers,
            onChanged: ready ? (v) => unawaited(n.setRingPrayers(v)) : null,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: NoorSpacing.md),
            child: Wrap(
              spacing: NoorSpacing.sm,
              children: [
                OutlinedButton.icon(
                  onPressed: () => unawaited(pickPrayerTone()),
                  icon: const Icon(Icons.music_note_rounded),
                  label: const Text('Choose prayer tone'),
                ),
                TextButton.icon(
                  onPressed: () => unawaited(testPrayerRing()),
                  icon: const Icon(Icons.notifications_active_rounded),
                  label: const Text('Test prayer alarm'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
