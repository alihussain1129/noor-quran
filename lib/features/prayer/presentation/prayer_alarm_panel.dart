import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../data/prayer_alarm_scheduler.dart';
import '../data/prayer_settings.dart';

const _prayers = <(String, String)>[
  ('fajr', 'Fajr'),
  ('dhuhr', 'Dhuhr'),
  ('asr', 'Asr'),
  ('maghrib', 'Maghrib'),
  ('isha', 'Isha'),
];

/// Per-prayer switches and an honest status of what Android allows.
class PrayerAlarmPanel extends ConsumerStatefulWidget {
  const PrayerAlarmPanel({super.key});

  @override
  ConsumerState<PrayerAlarmPanel> createState() => _PrayerAlarmPanelState();
}

class _PrayerAlarmPanelState extends ConsumerState<PrayerAlarmPanel>
    with WidgetsBindingObserver {
  PrayerAlarmStatus? _status;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final s = await prayerAlarmStatus();
    if (!mounted) return;
    setState(() => _status = s);
  }

  Widget _row(
    BuildContext context, {
    required bool ok,
    required String okText,
    required String badText,
    VoidCallback? fix,
    String fixLabel = 'Fix',
  }) {
    final cs = Theme.of(context).colorScheme;
    return ListTile(
      dense: true,
      leading: Icon(
        ok ? Icons.check_circle_outline_rounded : Icons.warning_amber_rounded,
        color: ok ? cs.primary : cs.error,
      ),
      title: Text(ok ? okText : badText),
      trailing: (!ok && fix != null)
          ? TextButton(onPressed: fix, child: Text(fixLabel))
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(prayerSettingsProvider);
    final notifier = ref.read(prayerSettingsProvider.notifier);
    final st = _status;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: NoorSpacing.sm),
        child: Column(
          children: [
            for (final (kind, label) in _prayers)
              SwitchListTile.adaptive(
                dense: true,
                title: Text(label),
                value: !settings.disabledPrayers.contains(kind),
                onChanged: settings.alarmsEnabled
                    ? (v) => notifier.setPrayerEnabled(kind, v)
                    : null,
              ),
            if (!settings.alarmsEnabled)
              const Padding(
                padding: EdgeInsets.all(NoorSpacing.md),
                child: Text(
                  'Turn on prayer notifications first. If Android asks for '
                  'permission, allow it and switch notifications on again.',
                ),
              ),
            if (st != null && st.available) ...[
              const Divider(),
              _row(
                context,
                ok: st.notifications,
                okText: 'Notifications are allowed',
                badText: 'Notifications are blocked, so no alert can show',
              ),
              _row(
                context,
                ok: st.exactAlarm,
                okText: 'Exact alarms are allowed',
                badText: 'Exact alarms are not allowed: alerts may arrive late',
                fix: openExactAlarmSettings,
                fixLabel: 'Allow',
              ),
              _row(
                context,
                ok: st.batteryUnrestricted,
                okText: 'Battery use is unrestricted',
                badText:
                    'Battery optimisation is on: some phones delay or block '
                    'alerts',
                fix: openBatterySettings,
                fixLabel: 'Open',
              ),
            ],
          ],
        ),
      ),
    );
  }
}
