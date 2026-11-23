import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../wallpaper_studio/data/hijri.dart';
import '../../wallpaper_studio/data/wallpaper_settings_store.dart';

/// -1, 0 or +1 day. This is the wallpaper's own Hijri offset, so the calendar
/// and the wallpaper always show the same date. Moon sighting can differ from
/// the calendar's arithmetic by a day, so the user can adjust it.
class HijriOffsetNotifier extends Notifier<int> {
  @override
  int build() => ref.watch(wallpaperSettingsProvider).hijriOffset;

  Future<void> set(int value) {
    final v = value.clamp(-1, 1).toInt();
    return ref
        .read(wallpaperSettingsProvider.notifier)
        .update((s) => s.copyWith(hijriOffset: v));
  }
}

final hijriOffsetProvider = NotifierProvider<HijriOffsetNotifier, int>(
  HijriOffsetNotifier.new,
);

class HijriDay {
  const HijriDay(this.hijri, this.date);
  final HijriDate hijri;
  final DateTime date;
}

/// Every day of the Hijri month that contains [today], with its Gregorian date.
List<HijriDay> hijriMonthOf(DateTime today, {int offsetDays = 0}) {
  final t = DateTime(today.year, today.month, today.day);
  final h = hijriFromGregorian(t, offsetDays: offsetDays);
  final start = DateTime(t.year, t.month, t.day - (h.day - 1));
  final out = <HijriDay>[];
  for (var i = 0; i < 31; i++) {
    final d = DateTime(start.year, start.month, start.day + i);
    final hd = hijriFromGregorian(d, offsetDays: offsetDays);
    if (hd.month != h.month) break;
    out.add(HijriDay(hd, d));
  }
  return out;
}

class IslamicEvent {
  const IslamicEvent(this.name, this.month, this.day);
  final String name;
  final int month;
  final int day;
}

/// Only dates that are not disputed between communities. Dates observed
/// differently (for example Mawlid or 15 Sha'ban) are deliberately left out.
const islamicEvents = <IslamicEvent>[
  IslamicEvent('Islamic New Year', 1, 1),
  IslamicEvent('Day of Ashura', 1, 10),
  IslamicEvent('First day of Ramadan', 9, 1),
  IslamicEvent('Eid al-Fitr', 10, 1),
  IslamicEvent('Day of Arafah', 12, 9),
  IslamicEvent('Eid al-Adha', 12, 10),
];

class UpcomingEvent {
  const UpcomingEvent(this.event, this.hijri, this.date, this.daysAway);
  final IslamicEvent event;
  final HijriDate hijri;
  final DateTime date;
  final int daysAway;
}

/// The next occurrence of each event, soonest first. Today counts (0 days).
List<UpcomingEvent> upcomingEvents(
  DateTime today, {
  int offsetDays = 0,
  int horizonDays = 400,
}) {
  final t = DateTime(today.year, today.month, today.day);
  final found = <String, UpcomingEvent>{};
  for (
    var i = 0;
    i <= horizonDays && found.length < islamicEvents.length;
    i++
  ) {
    final d = DateTime(t.year, t.month, t.day + i);
    final h = hijriFromGregorian(d, offsetDays: offsetDays);
    for (final e in islamicEvents) {
      if (e.month == h.month && e.day == h.day && !found.containsKey(e.name)) {
        found[e.name] = UpcomingEvent(e, h, d, i);
      }
    }
  }
  return found.values.toList()..sort((a, b) => a.date.compareTo(b.date));
}
