import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../../prayer/data/prayer_alarm_scheduler.dart';
import '../../prayer/data/prayer_settings.dart';
import 'hijri_widgets.dart';

/// Lets the five daily prayers ring like an alarm clock, with a tone you pick.
class PrayerRingCard extends ConsumerWidget {
  const PrayerRingCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(prayerSettingsProvider);
    final notifier = ref.read(prayerSettingsProvider.notifier);
    final colors = Theme.of(context).colorScheme;
    final l = AppLocalizations.of(context);
    final ready = settings.alarmsEnabled && settings.hasLocation;

    return SoftCard(
      padding: const EdgeInsets.symmetric(vertical: NoorSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            leading: const IconBadge(Icons.alarm_rounded),
            title: Text(
              l.prayerRingTitle,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text(l.prayerRingSubtitle),
          ),
          SwitchListTile.adaptive(
            title: Text(l.prayerRingEnabled),
            subtitle: Text(
              ready ? l.prayerRingReady : l.prayerRingNeedsNotifications,
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
            value: settings.ringPrayers,
            onChanged: ready
                ? (value) => unawaited(notifier.setRingPrayers(value))
                : null,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: NoorSpacing.md),
            child: Wrap(
              spacing: NoorSpacing.sm,
              children: [
                OutlinedButton.icon(
                  onPressed: () => unawaited(pickPrayerTone()),
                  icon: const Icon(Icons.music_note_rounded),
                  label: Text(l.prayerChooseTone),
                ),
                TextButton.icon(
                  onPressed: () => unawaited(testPrayerRing()),
                  icon: const Icon(Icons.notifications_active_rounded),
                  label: Text(l.prayerTestAlarm),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
