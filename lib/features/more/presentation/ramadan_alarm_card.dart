import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../prayer/data/prayer_alarm_scheduler.dart';
import '../../prayer/data/prayer_settings.dart';
import 'hijri_widgets.dart';

/// Suhoor and iftar alarm switches. They ring like an alarm clock, and only
/// during Ramadan.
class RamadanAlarmCard extends ConsumerWidget {
  const RamadanAlarmCard({super.key});

  static const _leads = [15, 30, 45, 60];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(prayerSettingsProvider);
    final n = ref.read(prayerSettingsProvider.notifier);
    final cs = Theme.of(context).colorScheme;
    final ready = s.alarmsEnabled && s.hasLocation;
    final lead = _leads.contains(s.suhoorLeadMinutes)
        ? s.suhoorLeadMinutes
        : 30;

    return SoftCard(
      padding: const EdgeInsets.symmetric(vertical: NoorSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ListTile(
            leading: IconBadge(Icons.alarm_rounded),
            title: Text(
              'Ramadan alarms',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text(
              'They ring like an alarm clock, during Ramadan only.',
            ),
          ),
          if (!ready)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                NoorSpacing.md,
                0,
                NoorSpacing.md,
                NoorSpacing.sm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    s.hasLocation
                        ? 'Turn on prayer notifications on the Prayer tab first.'
                        : 'Add your location in the Prayer tab first.',
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                  const SizedBox(height: NoorSpacing.sm),
                  FilledButton.tonalIcon(
                    onPressed: () => context.go('/prayer'),
                    icon: const Icon(Icons.access_time_rounded),
                    label: const Text('Open Prayer tab'),
                  ),
                ],
              ),
            )
          else ...[
            SwitchListTile.adaptive(
              title: const Text('Suhoor alarm'),
              subtitle: const Text('Rings before Fajr'),
              value: !s.disabledPrayers.contains('suhoor'),
              onChanged: (v) => n.setPrayerEnabled('suhoor', v),
            ),
            ListTile(
              title: const Text('Suhoor alarm rings'),
              trailing: DropdownButton<int>(
                value: lead,
                underline: const SizedBox.shrink(),
                items: [
                  for (final m in _leads)
                    DropdownMenuItem(
                      value: m,
                      child: Text('$m min before Fajr'),
                    ),
                ],
                onChanged: (v) {
                  if (v != null) unawaited(n.setSuhoorLead(v));
                },
              ),
            ),
            SwitchListTile.adaptive(
              title: const Text('Iftar alarm'),
              subtitle: const Text(
                'Rings at Maghrib and replaces its reminder',
              ),
              value: !s.disabledPrayers.contains('iftar'),
              onChanged: (v) => n.setPrayerEnabled('iftar', v),
            ),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: NoorSpacing.md),
            child: Wrap(
              spacing: NoorSpacing.sm,
              children: [
                OutlinedButton.icon(
                  onPressed: () => unawaited(testRamadanAlarm()),
                  icon: const Icon(Icons.notifications_active_rounded),
                  label: const Text('Test the alarm now'),
                ),
                TextButton.icon(
                  onPressed: () => unawaited(openBatterySettings()),
                  icon: const Icon(Icons.battery_saver_rounded),
                  label: const Text('Battery settings'),
                ),
                TextButton.icon(
                  onPressed: () => unawaited(pickRamadanTone()),
                  icon: const Icon(Icons.music_note_rounded),
                  label: const Text('Choose alarm tone'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
