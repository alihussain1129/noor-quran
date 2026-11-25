import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/prayer/data/prayer_alarm_scheduler.dart';
import 'package:noor/features/prayer/data/prayer_calc.dart';
import 'package:noor/features/prayer/data/prayer_settings.dart';

const _s = PrayerSettings(latitude: 21.4225, longitude: 39.8262);

List<Map<String, Object>> _ids(List<Map<String, Object>> a, String prefix) =>
    a.where((e) => (e['id']! as String).startsWith(prefix)).toList();

DateTime _time(PrayerSettings s, DateTime day, PrayerKind k) =>
    prayerTimesFor(s, day).firstWhere((p) => p.kind == k).time;

void main() {
  final eve = DateTime(2027, 2, 7); // the day before Ramadan starts

  test('no suhoor or iftar alarms unless asked for', () {
    final a = buildPrayerAlarmSchedule(_s, eve, days: 3);
    expect(_ids(a, 'suhoor_'), isEmpty);
    expect(_ids(a, 'iftar_'), isEmpty);
  });

  test('none outside Ramadan', () {
    final a = buildPrayerAlarmSchedule(
      _s,
      DateTime(2026, 11, 25),
      days: 10,
      ramadanAlarms: true,
    );
    expect(_ids(a, 'suhoor_'), isEmpty);
    expect(_ids(a, 'iftar_'), isEmpty);
  });

  test('Ramadan days get a ringing suhoor and iftar alarm', () {
    final a = buildPrayerAlarmSchedule(_s, eve, days: 3, ramadanAlarms: true);
    final suhoor = _ids(a, 'suhoor_');
    final iftar = _ids(a, 'iftar_');
    expect(suhoor.length, 2);
    expect(iftar.length, 2);
    expect(suhoor.every((e) => e['ring'] == true), isTrue);
    expect(iftar.every((e) => e['ring'] == true), isTrue);
    final fajr = _time(_s, DateTime(2027, 2, 8), PrayerKind.fajr);
    final maghrib = _time(_s, DateTime(2027, 2, 8), PrayerKind.maghrib);
    expect(
      suhoor.first['timestamp'],
      fajr.subtract(const Duration(minutes: 30)).millisecondsSinceEpoch,
    );
    expect(iftar.first['timestamp'], maghrib.millisecondsSinceEpoch);
  });

  test('iftar replaces the plain Maghrib reminder on Ramadan days', () {
    final a = buildPrayerAlarmSchedule(_s, eve, days: 3, ramadanAlarms: true);
    // Only the eve of Ramadan keeps its plain Maghrib reminder.
    expect(_ids(a, 'maghrib_').length, 1);
  });

  test('the suhoor and iftar switches turn each alarm off', () {
    final noSuhoor = buildPrayerAlarmSchedule(
      const PrayerSettings(
        latitude: 21.4225,
        longitude: 39.8262,
        disabledPrayers: {'suhoor'},
      ),
      eve,
      days: 3,
      ramadanAlarms: true,
    );
    expect(_ids(noSuhoor, 'suhoor_'), isEmpty);
    expect(_ids(noSuhoor, 'iftar_').length, 2);

    final noIftar = buildPrayerAlarmSchedule(
      const PrayerSettings(
        latitude: 21.4225,
        longitude: 39.8262,
        disabledPrayers: {'iftar'},
      ),
      eve,
      days: 3,
      ramadanAlarms: true,
    );
    expect(_ids(noIftar, 'iftar_'), isEmpty);
    expect(_ids(noIftar, 'maghrib_').length, 3);
  });

  test('the suhoor lead time is used', () {
    const s = PrayerSettings(
      latitude: 21.4225,
      longitude: 39.8262,
      suhoorLeadMinutes: 45,
    );
    final a = buildPrayerAlarmSchedule(s, eve, days: 3, ramadanAlarms: true);
    final fajr = _time(s, DateTime(2027, 2, 8), PrayerKind.fajr);
    expect(
      _ids(a, 'suhoor_').first['timestamp'],
      fajr.subtract(const Duration(minutes: 45)).millisecondsSinceEpoch,
    );
  });
}
