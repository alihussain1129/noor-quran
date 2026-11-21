import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../app/theme/noor_reader_palette.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../data/prayer_calc.dart';
import '../data/prayer_settings.dart';
import 'now_ticker.dart';
import 'prayer_labels.dart';

/// Prayer name, its time and a live countdown.
class NextPrayerDisplay extends StatelessWidget {
  const NextPrayerDisplay({
    super.key,
    required this.palette,
    required this.next,
    required this.now,
  });
  final NoorReaderPalette palette;
  final PrayerTime next;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final l = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${prayerLabel(l, next.kind)} · ${DateFormat.jm(locale).format(next.time)}',
          style: TextStyle(
            color: p.accentText,
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
        Text(
          formatCountdown(next.time.difference(now)),
          key: const ValueKey('next-prayer-countdown'),
          style: TextStyle(
            color: p.text,
            fontSize: 22,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

/// Used on Home: the next prayer, or an honest prompt when no location is set.
class NextPrayerLine extends ConsumerWidget {
  const NextPrayerLine({super.key, required this.palette, this.now});
  final NoorReaderPalette palette;

  /// Fixed time for tests; null means the real clock.
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = palette;
    final l = AppLocalizations.of(context);
    final s = ref.watch(prayerSettingsProvider);
    if (!s.hasLocation) {
      return Text(
        l.nextPrayerSetup,
        style: TextStyle(color: p.muted, height: 1.4, fontSize: 13),
      );
    }
    return NowTicker(
      fixed: now,
      builder: (context, t) {
        final next = nextPrayerAfter(s, t);
        if (next == null) return const SizedBox.shrink();
        return NextPrayerDisplay(palette: p, next: next, now: t);
      },
    );
  }
}
