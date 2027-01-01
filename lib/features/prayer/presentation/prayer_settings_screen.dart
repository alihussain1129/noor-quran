import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../app/theme/noor_reader_palette.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../../../shared/widgets/noor_backdrop.dart';
import '../../../shared/widgets/noor_panel.dart';
import '../../more/presentation/prayer_ring_card.dart';
import '../data/prayer_settings.dart';
import 'prayer_alarm_panel.dart';

class PrayerSettingsScreen extends ConsumerWidget {
  const PrayerSettingsScreen({super.key});

  Future<void> _setNotifications(
    BuildContext context,
    WidgetRef ref,
    bool enabled,
  ) async {
    final result = await ref
        .read(prayerSettingsProvider.notifier)
        .setAlarmsEnabled(enabled);
    if (!context.mounted) return;
    final l = AppLocalizations.of(context);
    final message = switch (result) {
      null => l.prayerNotificationOff,
      'scheduled' => l.prayerNotificationScheduled,
      'scheduled_inexact' => l.prayerNotificationScheduledInexact,
      'notification_permission_required' =>
        l.prayerNotificationPermissionRequired,
      'location_required' => l.prayerNotificationLocationRequired,
      'no_future_prayers' => l.prayerNotificationNoFuture,
      _ => l.prayerNotificationFailed,
    };
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final palette = NoorReaderPalette.of(context);
    final settings = ref.watch(prayerSettingsProvider);
    final notifier = ref.read(prayerSettingsProvider.notifier);

    return NoorBackdrop(
      palette: palette,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(
            l.prayerSettings,
            style: TextStyle(color: palette.text, fontWeight: FontWeight.w800),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(
            NoorSpacing.md,
            NoorSpacing.sm,
            NoorSpacing.md,
            NoorSpacing.xl,
          ),
          children: [
            _SectionHeading(
              title: l.prayerCalculation,
              subtitle: l.prayerCalculationDescription,
              palette: palette,
            ),
            NoorPanel(
              palette: palette,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.prayerMethod,
                    style: TextStyle(
                      color: palette.text,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: NoorSpacing.sm),
                  DropdownButtonHideUnderline(
                    child: DropdownButton<PrayerMethod>(
                      value: settings.method,
                      isExpanded: true,
                      dropdownColor: palette.surface,
                      iconEnabledColor: palette.accentText,
                      style: TextStyle(color: palette.text, fontSize: 14),
                      items: [
                        for (final method in PrayerMethod.values)
                          DropdownMenuItem(
                            value: method,
                            child: Text(
                              method.label,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (method) {
                        if (method != null) notifier.setMethod(method);
                      },
                    ),
                  ),
                  Divider(color: palette.line, height: NoorSpacing.lg),
                  Text(
                    l.prayerAsrSetting,
                    style: TextStyle(
                      color: palette.text,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: NoorSpacing.sm),
                  SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment<bool>(
                        value: true,
                        label: Text(l.prayerAsrHanafi),
                      ),
                      ButtonSegment<bool>(
                        value: false,
                        label: Text(l.prayerAsrStandard),
                      ),
                    ],
                    selected: {settings.hanafi},
                    onSelectionChanged: (values) =>
                        notifier.setHanafi(values.first),
                  ),
                ],
              ),
            ),
            const SizedBox(height: NoorSpacing.lg),
            _SectionHeading(
              title: l.prayerNotifications,
              subtitle: l.prayerNotificationsDescription,
              palette: palette,
            ),
            NoorPanel(
              palette: palette,
              padding: const EdgeInsets.symmetric(vertical: NoorSpacing.xs),
              child: SwitchListTile.adaptive(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: NoorSpacing.sm,
                ),
                value: settings.alarmsEnabled,
                title: Text(
                  l.prayerEnableNotifications,
                  style: TextStyle(
                    color: palette.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  settings.alarmsEnabled
                      ? l.prayerNotificationsOn
                      : l.prayerNotificationsOff,
                  style: TextStyle(color: palette.muted, height: 1.35),
                ),
                onChanged: (value) => _setNotifications(context, ref, value),
              ),
            ),
            if (settings.alarmsEnabled) ...[
              const SizedBox(height: NoorSpacing.sm),
              const PrayerAlarmPanel(),
            ],
            if (settings.alarmsEnabled && settings.hasLocation) ...[
              const SizedBox(height: NoorSpacing.md),
              const PrayerRingCard(),
            ],
            const SizedBox(height: NoorSpacing.md),
            Text(
              l.prayerDisclaimer,
              style: TextStyle(
                color: palette.muted,
                height: 1.45,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.title,
    required this.subtitle,
    required this.palette,
  });

  final String title;
  final String subtitle;
  final NoorReaderPalette palette;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: NoorSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                color: palette.text,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: NoorSpacing.xs),
            Text(
              subtitle,
              style: TextStyle(
                color: palette.muted,
                height: 1.4,
                fontSize: 12,
              ),
            ),
          ],
        ),
      );
}
