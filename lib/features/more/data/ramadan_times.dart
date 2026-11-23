import '../../prayer/data/prayer_calc.dart';

/// Suhoor ends at Fajr. Iftar is at Maghrib.
class RamadanMark {
  const RamadanMark(this.isIftar, this.time);
  final bool isIftar;
  final DateTime time;
}

/// The next Fajr or Maghrib after [now], looking into tomorrow if needed.
/// [timesFor] gives the six prayer times of a day, in time order.
RamadanMark? nextRamadanMark(
  List<PrayerTime> Function(DateTime day) timesFor,
  DateTime now,
) {
  for (var d = 0; d < 2; d++) {
    final day = timesFor(DateTime(now.year, now.month, now.day + d));
    for (final p in day) {
      if (p.kind != PrayerKind.fajr && p.kind != PrayerKind.maghrib) continue;
      if (p.time.isAfter(now)) {
        return RamadanMark(p.kind == PrayerKind.maghrib, p.time);
      }
    }
  }
  return null;
}
