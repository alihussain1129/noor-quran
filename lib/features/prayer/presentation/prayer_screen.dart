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
import 'manual_location_dialog.dart';
import '../data/prayer_calc.dart';
import '../data/prayer_settings.dart';
import 'next_prayer_line.dart';
import 'now_ticker.dart';
import 'prayer_labels.dart';
import 'prayer_alarm_panel.dart';
import '../../more/presentation/prayer_ring_card.dart';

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
    final r = await ref.read(locationServiceProvider).fetch();
    if (!mounted) return;
    if (r.outcome == LocationOutcome.ok) {
      await ref
          .read(prayerSettingsProvider.notifier)
          .setLocation(r.latitude!, r.longitude!);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _problem = r.outcome == LocationOutcome.ok ? null : r.outcome;
    });
  }

  String _problemText(AppLocalizations l, LocationOutcome o) => switch (o) {
    LocationOutcome.servicesOff => l.prayerServicesOff,
    LocationOutcome.denied => l.prayerDenied,
    LocationOutcome.deniedForever => l.prayerDeniedForever,
    _ => l.prayerUnavailable,
  };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final p = NoorReaderPalette.of(context);
    final s = ref.watch(prayerSettingsProvider);
    final problem = _problem;

    final problemText = problem == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(bottom: NoorSpacing.sm),
            child: Text(
              _problemText(l, problem),
              style: TextStyle(color: p.accentText, height: 1.4),
            ),
          );

    return NoorBackdrop(
      palette: p,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(
            l.tabPrayer,
            style: TextStyle(
              color: p.text,
              fontWeight: FontWeight.w800,
              fontSize: 24,
            ),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(NoorSpacing.md),
          children: [
            if (!s.hasLocation)
              NoorPanel(
                palette: p,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l.prayerLocationNeeded,
                      style: TextStyle(color: p.muted, height: 1.45),
                    ),
                    const SizedBox(height: NoorSpacing.md),
                    ?problemText,
                    FilledButton.icon(
                      onPressed: _busy ? null : () => unawaited(_locate()),
                      icon: _busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.my_location_rounded),
                      label: Text(l.prayerUseLocation),
                    ),
                    TextButton.icon(
                      onPressed: _busy
                          ? null
                          : () async {
                              final r = await showManualLocationDialog(context);
                              if (r == null || !mounted) return;
                              await ref
                                  .read(prayerSettingsProvider.notifier)
                                  .setLocation(r.$1, r.$2);
                            },
                      icon: const Icon(Icons.edit_location_alt_outlined),
                      label: const Text('Enter location manually'),
                    ),
                  ],
                ),
              )
            else ...[
              NowTicker(
                fixed: widget.now,
                builder: (context, now) {
                  final next = nextPrayerAfter(s, now);
                  final day = prayerTimesFor(s, now);
                  final locale = Localizations.localeOf(context).toString();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (next != null)
                        NoorPanel(
                          palette: p,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l.nextPrayerTitle,
                                style: TextStyle(
                                  color: p.muted,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              NextPrayerDisplay(
                                palette: p,
                                next: next,
                                now: now,
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: NoorSpacing.md),
                      NoorPanel(
                        palette: p,
                        padding: const EdgeInsets.symmetric(
                          horizontal: NoorSpacing.sm,
                          vertical: NoorSpacing.sm,
                        ),
                        child: Column(
                          children: [
                            for (final t in day)
                              _TimeRow(
                                palette: p,
                                label: prayerLabel(l, t.kind),
                                time: DateFormat.jm(locale).format(t.time),
                                highlighted:
                                    next != null && next.time == t.time,
                                dim: !t.isPrayer,
                              ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: NoorSpacing.sm),
              ?problemText,
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: _busy ? null : () => unawaited(_locate()),
                  icon: Icon(Icons.my_location_rounded, color: p.accentText),
                  label: Text(
                    l.prayerUpdateLocation,
                    style: TextStyle(color: p.accentText),
                  ),
                ),
              ),
              const SizedBox(height: NoorSpacing.sm),
              NoorPanel(
                palette: p,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.prayerMethod,
                      style: TextStyle(
                        color: p.text,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: NoorSpacing.sm),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final m in PrayerMethod.values)
                          _Choice(
                            palette: p,
                            label: m.label,
                            selected: s.method == m,
                            onTap: () => unawaited(
                              ref
                                  .read(prayerSettingsProvider.notifier)
                                  .setMethod(m),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: NoorSpacing.md),
                    Text(
                      l.prayerAsrSetting,
                      style: TextStyle(
                        color: p.text,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: NoorSpacing.sm),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        _Choice(
                          palette: p,
                          label: l.prayerAsrHanafi,
                          selected: s.hanafi,
                          onTap: () => unawaited(
                            ref
                                .read(prayerSettingsProvider.notifier)
                                .setHanafi(true),
                          ),
                        ),
                        _Choice(
                          palette: p,
                          label: l.prayerAsrStandard,
                          selected: !s.hanafi,
                          onTap: () => unawaited(
                            ref
                                .read(prayerSettingsProvider.notifier)
                                .setHanafi(false),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: NoorSpacing.md),
              NoorPanel(
                palette: p,
                child: SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: s.alarmsEnabled,
                  title: Text(
                    'Prayer time notifications',
                    style: TextStyle(
                      color: p.text,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  subtitle: Text(
                    'Notify at Fajr, Dhuhr, Asr, Maghrib and Isha. '
                    'Works after closing Noor and after a device restart.',
                    style: TextStyle(color: p.muted, height: 1.4),
                  ),
                  onChanged: (enabled) async {
                    final result = await ref
                        .read(prayerSettingsProvider.notifier)
                        .setAlarmsEnabled(enabled);
                    if (!context.mounted) return;
                    final message = switch (result) {
                      null => 'Prayer notifications turned off.',
                      'scheduled' => 'Prayer notifications scheduled.',
                      'scheduled_inexact' =>
                        'Notifications scheduled. Android may deliver them '
                            'a little late; allow exact alarms for better timing.',
                      'notification_permission_required' => 'Allow Noor to send notifications, then enable this again.',
                      'location_required' => 'Set your location before enabling prayer notifications.',
                      'no_future_prayers' => 'No future prayer times could be calculated. Check your location.',
                      _ => 'Prayer notifications could not be scheduled.',
                    };
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(message)));
                  },
                ),
              ),
              const SizedBox(height: NoorSpacing.md),
              const PrayerAlarmPanel(),
              const SizedBox(height: NoorSpacing.md),
              const PrayerRingCard(),
              const SizedBox(height: NoorSpacing.md),
              Text(
                l.prayerDisclaimer,
                style: TextStyle(color: p.muted, height: 1.45, fontSize: 12.5),
              ),
              const SizedBox(height: NoorSpacing.lg),
            ],
          ],
        ),
      ),
    );
  }
}

class _TimeRow extends StatelessWidget {
  const _TimeRow({
    required this.palette,
    required this.label,
    required this.time,
    required this.highlighted,
    required this.dim,
  });
  final NoorReaderPalette palette;
  final String label;
  final String time;
  final bool highlighted;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final color = dim ? p.muted : p.text;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
      decoration: highlighted
          ? BoxDecoration(
              color: p.accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            )
          : null,
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: highlighted ? p.accentText : color,
                fontWeight: highlighted ? FontWeight.w800 : FontWeight.w600,
                fontSize: 16,
              ),
            ),
          ),
          Text(
            time,
            style: TextStyle(
              color: highlighted ? p.accentText : color,
              fontWeight: FontWeight.w700,
              fontSize: 16,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.palette,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final NoorReaderPalette palette;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      backgroundColor: Colors.transparent,
      selectedColor: p.accent.withValues(alpha: 0.35),
      side: BorderSide(color: selected ? p.accent : p.line),
      labelStyle: TextStyle(color: p.text, fontSize: 13),
    );
  }
}
