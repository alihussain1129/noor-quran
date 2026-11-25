import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/prayer/data/prayer_alarm_scheduler.dart';
import 'package:noor/features/prayer/data/prayer_settings.dart';

void main() {
  test('prayers ring only when the switch is on', () {
    const off = PrayerSettings(latitude: 21.4225, longitude: 39.8262);
    const on = PrayerSettings(
      latitude: 21.4225,
      longitude: 39.8262,
      ringPrayers: true,
    );
    final now = DateTime(2026, 11, 25);
    final a = buildPrayerAlarmSchedule(off, now, days: 2);
    final b = buildPrayerAlarmSchedule(on, now, days: 2);
    expect(a, isNotEmpty);
    expect(a.every((e) => e['ring'] == null), isTrue);
    expect(b, isNotEmpty);
    expect(b.every((e) => e['ring'] == true), isTrue);
  });
}
