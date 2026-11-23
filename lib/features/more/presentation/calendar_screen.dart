import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../../wallpaper_studio/data/hijri.dart';
import '../data/islamic_calendar.dart';

class CalendarScreen extends ConsumerWidget {
  const CalendarScreen({super.key, this.today});

  /// For tests; the real date is used when null.
  final DateTime? today;

  String _away(int n) => n == 0
      ? 'Today'
      : n == 1
      ? 'Tomorrow'
      : 'In $n days';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final l = AppLocalizations.of(context);
    final offset = ref.watch(hijriOffsetProvider);
    final now = today ?? DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    final h = hijriFromGregorian(day, offsetDays: offset);
    final month = hijriMonthOf(day, offsetDays: offset);
    final upcoming = upcomingEvents(day, offsetDays: offset);
    String greg(DateTime d, [String f = 'EEEE, d MMMM y']) =>
        DateFormat(f, 'en').format(d);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          l.itemCalendar,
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
                    '${h.day} ${h.monthName} ${h.year} AH',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 24,
                    ),
                  ),
                  const SizedBox(height: NoorSpacing.xs),
                  Text(
                    h.monthNameAr,
                    textDirection: TextDirection.rtl,
                    style: const TextStyle(fontSize: 20),
                  ),
                  const SizedBox(height: NoorSpacing.sm),
                  Text(greg(day), style: TextStyle(color: cs.primary)),
                ],
              ),
            ),
          ),
          const SizedBox(height: NoorSpacing.md),
          Text(
            'Adjust by local moon sighting',
            style: TextStyle(
              color: cs.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: NoorSpacing.sm),
          SegmentedButton<int>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: -1, label: Text('-1 day')),
              ButtonSegment(value: 0, label: Text('As calculated')),
              ButtonSegment(value: 1, label: Text('+1 day')),
            ],
            selected: {offset},
            onSelectionChanged: (s) =>
                ref.read(hijriOffsetProvider.notifier).set(s.first),
          ),
          const SizedBox(height: NoorSpacing.sm),
          Text(
            'These dates come from the tabular Islamic calendar, which is '
            'arithmetic. The real start of a month depends on local moon '
            'sighting and can be a day earlier or later where you live.',
            style: TextStyle(color: cs.onSurfaceVariant, height: 1.4),
          ),
          const SizedBox(height: NoorSpacing.lg),
          Text(
            'Upcoming dates',
            style: TextStyle(
              color: cs.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          Card(
            child: Column(
              children: [
                for (final e in upcoming)
                  ListTile(
                    title: Text(e.event.name),
                    subtitle: Text(
                      '${e.hijri.day} ${e.hijri.monthName} ${e.hijri.year} · '
                      '${greg(e.date, 'EEE d MMM y')}',
                    ),
                    trailing: Text(_away(e.daysAway)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: NoorSpacing.md),
          Card(
            child: ExpansionTile(
              title: Text('${h.monthName} ${h.year}'),
              children: [
                for (final d in month)
                  ListTile(
                    dense: true,
                    selected: d.date == day,
                    leading: Text('${d.hijri.day}'),
                    title: Text(greg(d.date, 'EEE d MMM y')),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
