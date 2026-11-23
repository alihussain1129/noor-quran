import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../../prayer/data/prayer_calc.dart';
import '../../prayer/data/prayer_settings.dart';
import '../../prayer/presentation/now_ticker.dart';
import '../data/islamic_calendar.dart';
import '../data/ramadan.dart';
import '../data/ramadan_times.dart';

class RamadanScreen extends ConsumerWidget {
  const RamadanScreen({super.key, this.now});

  /// Fixed time for tests; null means the real clock.
  final DateTime? now;

  String _away(int n) => n == 0
      ? 'today'
      : n == 1
      ? 'tomorrow'
      : 'in $n days';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final l = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final offset = ref.watch(hijriOffsetProvider);
    final s = ref.watch(prayerSettingsProvider);
    final clock = now ?? DateTime.now();
    final info = ramadanInfo(clock, offsetDays: offset);
    String greg(DateTime d) => DateFormat('EEE d MMM y', 'en').format(d);

    final day = s.hasLocation ? prayerTimesFor(s, clock) : const <PrayerTime>[];
    DateTime? at(PrayerKind k) {
      for (final p in day) {
        if (p.kind == k) return p.time;
      }
      return null;
    }

    final fajr = at(PrayerKind.fajr);
    final maghrib = at(PrayerKind.maghrib);
    String hm(DateTime t) => DateFormat.jm(locale).format(t);

    final String title;
    final String subtitle;
    if (info.isRamadan) {
      title = 'Day ${info.dayNumber} of Ramadan';
      subtitle = info.daysLeft == 0
          ? 'Last day of Ramadan in this calendar'
          : '${info.daysLeft} days left · ${info.length} days in this calendar';
    } else {
      title = 'Ramadan starts ${_away(info.daysUntilStart)}';
      subtitle = greg(info.start);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          l.itemRamadan,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 24),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(NoorSpacing.md),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(NoorSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 24,
                    ),
                  ),
                  const SizedBox(height: NoorSpacing.xs),
                  Text(subtitle, style: TextStyle(color: cs.primary)),
                ],
              ),
            ),
          ),
          const SizedBox(height: NoorSpacing.md),
          if (!s.hasLocation)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(NoorSpacing.md),
                child: Text(
                  'Set your location on the Prayer tab to see suhoor and '
                  'iftar times.',
                ),
              ),
            )
          else ...[
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.nights_stay_outlined),
                    title: const Text('Suhoor ends (Fajr)'),
                    trailing: Text(fajr == null ? '-' : hm(fajr)),
                  ),
                  ListTile(
                    leading: const Icon(Icons.wb_twilight_rounded),
                    title: const Text('Iftar (Maghrib)'),
                    trailing: Text(maghrib == null ? '-' : hm(maghrib)),
                  ),
                ],
              ),
            ),
            if (info.isRamadan)
              Padding(
                padding: const EdgeInsets.only(top: NoorSpacing.md),
                child: NowTicker(
                  fixed: now,
                  builder: (context, t) {
                    final m = nextRamadanMark((d) => prayerTimesFor(s, d), t);
                    if (m == null) return const SizedBox.shrink();
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(NoorSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              m.isIftar ? 'Iftar in' : 'Suhoor ends in',
                              style: TextStyle(color: cs.onSurfaceVariant),
                            ),
                            Text(
                              formatCountdown(m.time.difference(t)),
                              key: const ValueKey('ramadan-countdown'),
                              style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w700,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
          const SizedBox(height: NoorSpacing.md),
          Card(
            child: ListTile(
              title: const Text('Eid al-Fitr (calendar)'),
              subtitle: Text(greg(info.eid)),
              trailing: Text(_away(info.daysUntilEid)),
            ),
          ),
          const SizedBox(height: NoorSpacing.md),
          Text(
            'Dates come from the tabular Islamic calendar. The real start of '
            'Ramadan and Eid depends on local moon sighting and can be a day '
            'earlier or later where you live. The day number changes at '
            'midnight here. Suhoor and iftar times use your prayer method '
            'and location.',
            style: TextStyle(color: cs.onSurfaceVariant, height: 1.4),
          ),
          const SizedBox(height: NoorSpacing.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => context.push('/more/calendar'),
              icon: const Icon(Icons.tune_rounded),
              label: const Text('Adjust by moon sighting'),
            ),
          ),
        ],
      ),
    );
  }
}
