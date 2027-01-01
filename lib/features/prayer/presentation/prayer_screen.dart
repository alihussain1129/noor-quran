import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../app/design_system/noor_tokens.dart';
import '../../../app/theme/noor_reader_palette.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../../../shared/widgets/noor_backdrop.dart';
import '../../../shared/widgets/noor_panel.dart';
import '../data/location_service.dart';
import '../data/prayer_calc.dart';
import '../data/prayer_settings.dart';
import 'manual_location_dialog.dart';
import 'next_prayer_line.dart';
import 'now_ticker.dart';
import 'prayer_labels.dart';
import 'prayer_settings_screen.dart';

class PrayerScreen extends ConsumerStatefulWidget {
  const PrayerScreen({super.key, this.now});

  /// Fixed time for tests; null means the real clock.
  final DateTime? now;

  @override
  ConsumerState<PrayerScreen> createState() => _PrayerScreenState();
}

class _PrayerScreenState extends ConsumerState<PrayerScreen> {
  bool _busy = false;
  LocationOutcome? _problem;

  Future<void> _locate() async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    final result = await ref.read(locationServiceProvider).fetch();
    if (!mounted) return;
    if (result.outcome == LocationOutcome.ok) {
      await ref
          .read(prayerSettingsProvider.notifier)
          .setLocation(result.latitude!, result.longitude!);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _problem = result.outcome == LocationOutcome.ok ? null : result.outcome;
    });
  }

  Future<void> _manualLocation() async {
    final result = await showManualLocationDialog(context);
    if (result == null || !mounted) return;
    await ref
        .read(prayerSettingsProvider.notifier)
        .setLocation(result.$1, result.$2);
    if (mounted) setState(() => _problem = null);
  }

  String _problemText(AppLocalizations l, LocationOutcome outcome) =>
      switch (outcome) {
        LocationOutcome.servicesOff => l.prayerServicesOff,
        LocationOutcome.denied => l.prayerDenied,
        LocationOutcome.deniedForever => l.prayerDeniedForever,
        _ => l.prayerUnavailable,
      };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = NoorReaderPalette.of(context);
    final settings = ref.watch(prayerSettingsProvider);

    return NoorBackdrop(
      palette: palette,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(
            l.tabPrayer,
            style: TextStyle(
              color: palette.text,
              fontWeight: FontWeight.w800,
              fontSize: 24,
            ),
          ),
          actions: [
            IconButton(
              tooltip: l.prayerSettings,
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PrayerSettingsScreen(),
                ),
              ),
              icon: Icon(Icons.tune_rounded, color: palette.text),
            ),
            const SizedBox(width: NoorSpacing.xs),
          ],
        ),
        body: NowTicker(
          fixed: widget.now,
          builder: (context, now) {
            final locale = Localizations.localeOf(context).toString();
            final day = prayerTimesFor(settings, now);
            final next = nextPrayerAfter(settings, now);
            final problem = _problem;
            return ListView(
              padding: const EdgeInsets.fromLTRB(
                NoorSpacing.md,
                NoorSpacing.xs,
                NoorSpacing.md,
                NoorSpacing.xl,
              ),
              children: [
                _LocationSummary(
                  palette: palette,
                  title: settings.hasLocation
                      ? l.prayerLocationSaved
                      : l.prayerLocationNeeded,
                  subtitle: settings.hasLocation
                      ? l.prayerLocationPrivate
                      : l.prayerLocationPrompt,
                  busy: _busy,
                  onUseLocation: _busy ? null : () => unawaited(_locate()),
                  onManualLocation: _busy ? null : _manualLocation,
                  actionLabel: settings.hasLocation
                      ? l.prayerChangeLocation
                      : l.prayerUseLocation,
                  manualLabel: l.prayerEnterManually,
                ),
                if (problem != null) ...[
                  const SizedBox(height: NoorSpacing.sm),
                  _InlineNotice(
                    palette: palette,
                    message: _problemText(l, problem),
                  ),
                ],
                if (settings.hasLocation) ...[
                  const SizedBox(height: NoorSpacing.md),
                  Text(
                    DateFormat.yMMMMEEEEd(locale).format(now),
                    style: TextStyle(
                      color: palette.muted,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: NoorSpacing.sm),
                  if (next != null)
                    _NextPrayerCard(
                      palette: palette,
                      title: l.nextPrayerTitle,
                      next: next,
                      now: now,
                      locale: locale,
                    ),
                  const SizedBox(height: NoorSpacing.lg),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l.prayerToday,
                          style: TextStyle(
                            color: palette.text,
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                          ),
                        ),
                      ),
                      Text(
                        l.prayerLocalCalculation,
                        style: TextStyle(color: palette.muted, fontSize: 11),
                      ),
                    ],
                  ),
                  const SizedBox(height: NoorSpacing.sm),
                  NoorPanel(
                    palette: palette,
                    padding: const EdgeInsets.symmetric(
                      horizontal: NoorSpacing.sm,
                      vertical: NoorSpacing.xs,
                    ),
                    child: Column(
                      children: [
                        for (final time in day)
                          _PrayerTimeRow(
                            palette: palette,
                            label: prayerLabel(l, time.kind),
                            time: DateFormat.jm(locale).format(time.time),
                            highlighted: next != null &&
                                next.time.isAtSameMomentAs(time.time),
                            isSunrise: !time.isPrayer,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: NoorSpacing.md),
                  _NotificationStatus(
                    palette: palette,
                    enabled: settings.alarmsEnabled,
                    label: settings.alarmsEnabled
                        ? l.prayerNotificationsOn
                        : l.prayerNotificationsOff,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const PrayerSettingsScreen(),
                      ),
                    ),
                  ),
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
                if (!settings.hasLocation)
                  Padding(
                    padding: const EdgeInsets.only(top: NoorSpacing.md),
                    child: Text(
                      l.prayerLocationAccuracyNote,
                      style: TextStyle(
                        color: palette.muted,
                        height: 1.45,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _LocationSummary extends StatelessWidget {
  const _LocationSummary({
    required this.palette,
    required this.title,
    required this.subtitle,
    required this.busy,
    required this.onUseLocation,
    required this.onManualLocation,
    required this.actionLabel,
    required this.manualLabel,
  });

  final NoorReaderPalette palette;
  final String title;
  final String subtitle;
  final bool busy;
  final VoidCallback? onUseLocation;
  final VoidCallback? onManualLocation;
  final String actionLabel;
  final String manualLabel;

  @override
  Widget build(BuildContext context) {
    return NoorPanel(
      palette: palette,
      padding: const EdgeInsets.all(NoorSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.location_on_outlined, color: palette.accentText),
              const SizedBox(width: NoorSpacing.sm),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: palette.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (onUseLocation != null)
                TextButton(
                  onPressed: onUseLocation,
                  child: busy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(actionLabel),
                ),
            ],
          ),
          Text(
            subtitle,
            style: TextStyle(color: palette.muted, height: 1.4, fontSize: 12),
          ),
          if (onManualLocation != null) ...[
            const SizedBox(height: NoorSpacing.xs),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: onManualLocation,
                icon: const Icon(Icons.edit_location_alt_outlined, size: 18),
                label: Text(manualLabel),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _NextPrayerCard extends StatelessWidget {
  const _NextPrayerCard({
    required this.palette,
    required this.title,
    required this.next,
    required this.now,
    required this.locale,
  });

  final NoorReaderPalette palette;
  final String title;
  final PrayerTime next;
  final DateTime now;
  final String locale;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(NoorSpacing.lg),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(NoorRadius.card),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.bgTop, palette.bgBottom],
        ),
        border: Border.all(color: palette.accent.withValues(alpha: 0.48)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: palette.muted,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: NoorSpacing.sm),
          Text(
            prayerLabel(AppLocalizations.of(context), next.kind),
            style: TextStyle(
              color: palette.text,
              fontSize: 27,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: NoorSpacing.xs),
          Text(
            DateFormat.jm(locale).format(next.time),
            style: TextStyle(
              color: palette.accentText,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: NoorSpacing.md),
          Text(
            formatCountdown(next.time.difference(now)),
            key: const ValueKey('next-prayer-countdown'),
            style: TextStyle(
              color: palette.text,
              fontSize: 34,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _PrayerTimeRow extends StatelessWidget {
  const _PrayerTimeRow({
    required this.palette,
    required this.label,
    required this.time,
    required this.highlighted,
    required this.isSunrise,
  });

  final NoorReaderPalette palette;
  final String label;
  final String time;
  final bool highlighted;
  final bool isSunrise;

  @override
  Widget build(BuildContext context) {
    final color = isSunrise ? palette.muted : palette.text;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: NoorSpacing.sm + 2,
        horizontal: NoorSpacing.sm,
      ),
      decoration: highlighted
          ? BoxDecoration(
              color: palette.accent.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(NoorRadius.chip),
            )
          : null,
      child: Row(
        children: [
          if (highlighted)
            Container(
              width: 3,
              height: 25,
              margin: const EdgeInsetsDirectional.only(end: NoorSpacing.sm),
              decoration: BoxDecoration(
                color: palette.accent,
                borderRadius: BorderRadius.circular(4),
              ),
            )
          else
            const SizedBox(width: 3 + NoorSpacing.sm),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: highlighted ? palette.accentText : color,
                fontWeight: highlighted ? FontWeight.w800 : FontWeight.w600,
                fontSize: 15,
              ),
            ),
          ),
          Text(
            time,
            style: TextStyle(
              color: highlighted ? palette.accentText : color,
              fontWeight: FontWeight.w700,
              fontSize: 15,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _NotificationStatus extends StatelessWidget {
  const _NotificationStatus({
    required this.palette,
    required this.enabled,
    required this.label,
    required this.onTap,
  });

  final NoorReaderPalette palette;
  final bool enabled;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(NoorRadius.chip),
      child: InkWell(
        borderRadius: BorderRadius.circular(NoorRadius.chip),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(NoorSpacing.md),
          child: Row(
            children: [
              Icon(
                enabled
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_off_outlined,
                color: palette.accentText,
              ),
              const SizedBox(width: NoorSpacing.sm),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: palette.text,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: palette.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _InlineNotice extends StatelessWidget {
  const _InlineNotice({required this.palette, required this.message});

  final NoorReaderPalette palette;
  final String message;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(NoorSpacing.md),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(NoorRadius.chip),
          border: Border.all(color: palette.line),
        ),
        child: Text(
          message,
          style: TextStyle(color: palette.accentText, height: 1.4),
        ),
      );
}
