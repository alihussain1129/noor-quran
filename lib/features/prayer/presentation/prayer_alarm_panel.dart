import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../data/prayer_alarm_scheduler.dart';
import '../data/prayer_settings.dart';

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
    final status = await prayerAlarmStatus();
    if (!mounted) return;
    setState(() => _status = status);
  }

  Widget _statusRow(
    BuildContext context, {
    required bool ok,
    required String okText,
    required String warningText,
    VoidCallback? fix,
    String? fixLabel,
  }) {
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      dense: true,
      leading: Icon(
        ok ? Icons.check_circle_outline_rounded : Icons.warning_amber_rounded,
        color: ok ? colors.primary : colors.error,
      ),
      title: Text(ok ? okText : warningText),
      trailing: (!ok && fix != null)
          ? TextButton(onPressed: fix, child: Text(fixLabel!))
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(prayerSettingsProvider);
    final notifier = ref.read(prayerSettingsProvider.notifier);
    final status = _status;
    final l = AppLocalizations.of(context);
    final prayers = <(String, String)>[
      ('fajr', l.prayerFajr),
      ('dhuhr', l.prayerDhuhr),
      ('asr', l.prayerAsr),
      ('maghrib', l.prayerMaghrib),
      ('isha', l.prayerIsha),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: NoorSpacing.xs),
        child: Column(
          children: [
            for (final (kind, label) in prayers)
              SwitchListTile.adaptive(
                dense: true,
                title: Text(label),
                value: !settings.disabledPrayers.contains(kind),
                onChanged: settings.alarmsEnabled
                    ? (value) => notifier.setPrayerEnabled(kind, value)
                    : null,
              ),
            if (!settings.alarmsEnabled)
              Padding(
                padding: const EdgeInsets.all(NoorSpacing.md),
                child: Text(l.prayerAlarmTurnOnFirst),
              ),
            if (status != null && status.available) ...[
              const Divider(),
              _statusRow(
                context,
                ok: status.notifications,
                okText: l.prayerAlarmNotificationsAllowed,
                warningText: l.prayerAlarmNotificationsBlocked,
              ),
              _statusRow(
                context,
                ok: status.exactAlarm,
                okText: l.prayerAlarmExactAllowed,
                warningText: l.prayerAlarmExactBlocked,
                fix: openExactAlarmSettings,
                fixLabel: l.prayerAlarmAllow,
              ),
              _statusRow(
                context,
                ok: status.batteryUnrestricted,
                okText: l.prayerAlarmBatteryAllowed,
                warningText: l.prayerAlarmBatteryRestricted,
                fix: openBatterySettings,
                fixLabel: l.prayerAlarmOpen,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
