import '../../wallpaper_studio/data/hijri.dart';

const _ramadanMonth = 9;

DateTime _addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

int _daysBetween(DateTime a, DateTime b) => DateTime.utc(
  b.year,
  b.month,
  b.day,
).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

/// Ramadan as the Hijri calendar in Noor shows it (tabular, plus the user's
/// -1/0/+1 moon-sighting offset). The real start depends on local sighting,
/// so the screen must say these dates can differ by a day.
class RamadanInfo {
  const RamadanInfo({
    required this.start,
    required this.length,
    required this.today,
  });

  /// First day of Ramadan: this year's while in Ramadan, otherwise the next.
  final DateTime start;

  /// 29 or 30, as the calendar counts it.
  final int length;

  final DateTime today;

  DateTime get lastDay => _addDays(start, length - 1);

  /// First day of Shawwal: Eid al-Fitr in the calendar.
  DateTime get eid => _addDays(start, length);

  bool get isRamadan {
    final n = _daysBetween(start, today);
    return n >= 0 && n < length;
  }

  /// 1-based day of Ramadan, or null outside Ramadan.
  int? get dayNumber => isRamadan ? _daysBetween(start, today) + 1 : null;

  /// Zero or negative while Ramadan is running.
  int get daysUntilStart => _daysBetween(today, start);

  int get daysUntilEid => _daysBetween(today, eid);

  int? get daysLeft => isRamadan ? length - dayNumber! : null;

  /// The day suhoor and iftar times belong to: today while Ramadan is running,
  /// otherwise the first day of Ramadan.
  DateTime get timesDay => isRamadan ? today : start;
}

RamadanInfo ramadanInfo(DateTime today, {int offsetDays = 0}) {
  final t = DateTime(today.year, today.month, today.day);
  final h = hijriFromGregorian(t, offsetDays: offsetDays);
  DateTime? start;
  if (h.month == _ramadanMonth) {
    start = _addDays(t, -(h.day - 1));
  } else {
    for (var i = 1; i <= 400; i++) {
      final d = _addDays(t, i);
      final hd = hijriFromGregorian(d, offsetDays: offsetDays);
      if (hd.month == _ramadanMonth && hd.day == 1) {
        start = d;
        break;
      }
    }
  }
  if (start == null) {
    throw StateError('No Ramadan found within 400 days');
  }
  var length = 30;
  for (var i = 1; i <= 30; i++) {
    final hd = hijriFromGregorian(_addDays(start, i), offsetDays: offsetDays);
    if (hd.month != _ramadanMonth) {
      length = i;
      break;
    }
  }
  return RamadanInfo(start: start, length: length, today: t);
}
