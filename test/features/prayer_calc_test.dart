import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/prayer/data/prayer_calc.dart';
import 'package:noor/features/prayer/data/prayer_settings.dart';

const _lahore = PrayerSettings(latitude: 31.5204, longitude: 74.3587);
final _day = DateTime(2026, 11, 21);

void main() {
  test('the six times come back in order', () {
    final t = prayerTimesFor(_lahore, _day);
    expect(t.map((e) => e.kind).toList(), PrayerKind.values);
    for (var i = 1; i < t.length; i++) {
      expect(
        t[i].time.isAfter(t[i - 1].time),
        isTrue,
        reason: '${t[i].kind} should be after ${t[i - 1].kind}',
      );
    }
  });

  test('Hanafi Asr is later than the standard Asr', () {
    final h = prayerTimesFor(_lahore.copyWith(hanafi: true), _day)[3];
    final s = prayerTimesFor(_lahore.copyWith(hanafi: false), _day)[3];
    expect(h.kind, PrayerKind.asr);
    expect(h.time.isAfter(s.time), isTrue);
  });

  test('no saved location gives no times', () {
    expect(prayerTimesFor(const PrayerSettings(), _day), isEmpty);
    expect(nextPrayerAfter(const PrayerSettings(), _day), isNull);
  });

  test('after Isha the next prayer is Fajr', () {
    final isha = prayerTimesFor(_lahore, _day).last.time;
    final now = isha.add(const Duration(minutes: 1));
    final next = nextPrayerAfter(_lahore, now);
    expect(next, isNotNull);
    expect(next!.kind, PrayerKind.fajr);
    expect(next.time.isAfter(now), isTrue);
  });

  test('sunrise is never the next prayer', () {
    final fajr = prayerTimesFor(_lahore, _day).first.time;
    final next = nextPrayerAfter(_lahore, fajr.add(const Duration(minutes: 1)));
    expect(next!.kind, PrayerKind.dhuhr);
  });

  test('countdown format', () {
    expect(
      formatCountdown(const Duration(hours: 1, minutes: 5, seconds: 9)),
      '01:05:09',
    );
    expect(formatCountdown(const Duration(seconds: -4)), '00:00:00');
  });
  test('prayer location validation rejects non-finite and out-of-range values', () {
    expect(areValidPrayerCoordinates(31.5204, 74.3587), isTrue);
    expect(areValidPrayerCoordinates(-90, -180), isTrue);
    expect(areValidPrayerCoordinates(90, 180), isTrue);
    expect(areValidPrayerCoordinates(double.nan, 74.0), isFalse);
    expect(areValidPrayerCoordinates(31.0, double.infinity), isFalse);
    expect(areValidPrayerCoordinates(90.1, 74.0), isFalse);
    expect(areValidPrayerCoordinates(31.0, -180.1), isFalse);
  });

}
