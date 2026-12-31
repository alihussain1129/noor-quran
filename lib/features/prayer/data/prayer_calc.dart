import 'package:adhan_dart/adhan_dart.dart' as adhan;

import 'prayer_settings.dart';

enum PrayerKind { fajr, sunrise, dhuhr, asr, maghrib, isha }

class PrayerTime {
  const PrayerTime(this.kind, this.time);
  final PrayerKind kind;
  final DateTime time;

  /// Sunrise is shown in the list but is not a prayer.
  bool get isPrayer => kind != PrayerKind.sunrise;
}

adhan.CalculationParameters _params(PrayerSettings s) {
  final params = switch (s.method) {
    PrayerMethod.karachi => adhan.CalculationMethodParameters.karachi(),
    PrayerMethod.muslimWorldLeague =>
      adhan.CalculationMethodParameters.muslimWorldLeague(),
    PrayerMethod.ummAlQura => adhan.CalculationMethodParameters.ummAlQura(),
    PrayerMethod.egyptian => adhan.CalculationMethodParameters.egyptian(),
    PrayerMethod.northAmerica =>
      adhan.CalculationMethodParameters.northAmerica(),
    PrayerMethod.moonsighting =>
      adhan.CalculationMethodParameters.moonsightingCommittee(),
  };
  // "Standard" is the library's other Asr rule (shadow length of one).
  params.madhab = s.hanafi
      ? adhan.Madhab.hanafi
      : adhan.Madhab.values.firstWhere((m) => m != adhan.Madhab.hanafi);
  return params;
}

/// The six times for [date], in local time. Empty when no location is saved.
List<PrayerTime> prayerTimesFor(PrayerSettings s, DateTime date) {
  final lat = s.latitude;
  final lon = s.longitude;
  if (lat == null || lon == null || !areValidPrayerCoordinates(lat, lon)) {
    return const [];
  }
  final t = adhan.PrayerTimes(
    coordinates: adhan.Coordinates(lat, lon),
    date: DateTime(date.year, date.month, date.day),
    calculationParameters: _params(s),
    precision: false,
  );
  return [
    PrayerTime(PrayerKind.fajr, t.fajr.toLocal()),
    PrayerTime(PrayerKind.sunrise, t.sunrise.toLocal()),
    PrayerTime(PrayerKind.dhuhr, t.dhuhr.toLocal()),
    PrayerTime(PrayerKind.asr, t.asr.toLocal()),
    PrayerTime(PrayerKind.maghrib, t.maghrib.toLocal()),
    PrayerTime(PrayerKind.isha, t.isha.toLocal()),
  ];
}

/// The next of the five prayers after [now], looking into tomorrow if needed.
PrayerTime? nextPrayerAfter(PrayerSettings s, DateTime now) {
  for (var d = 0; d < 2; d++) {
    final day = prayerTimesFor(s, DateTime(now.year, now.month, now.day + d));
    for (final p in day) {
      if (p.isPrayer && p.time.isAfter(now)) return p;
    }
  }
  return null;
}

String formatCountdown(Duration d) {
  final total = d.isNegative ? 0 : d.inSeconds;
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(total ~/ 3600)}:${two(total % 3600 ~/ 60)}:${two(total % 60)}';
}
