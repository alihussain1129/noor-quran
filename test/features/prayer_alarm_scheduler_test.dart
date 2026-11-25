import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/prayer/data/prayer_alarm_scheduler.dart';
import 'package:noor/features/prayer/data/prayer_settings.dart';

void main() {
  test('builds future alarms for the five prayers, not sunrise', () {
    final now = DateTime(2026, 11, 23, 0, 0);
    const settings = PrayerSettings(latitude: 24.8607, longitude: 67.0011);

    final alarms = buildPrayerAlarmSchedule(settings, now, days: 2);

    expect(alarms, isNotEmpty);
    expect(alarms.length, 10);
    expect(
      alarms.every(
        (a) => (a['timestamp']! as int) > now.millisecondsSinceEpoch,
      ),
      isTrue,
    );
    expect(
      alarms.every((a) => !(a['title']! as String).contains('Sunrise')),
      isTrue,
    );
    final timestamps = alarms.map((a) => a['timestamp']! as int).toList();
    expect(timestamps, orderedEquals([...timestamps]..sort()));
    expect(alarms.map((a) => a['id']).toSet(), hasLength(alarms.length));
  });

  test('does not schedule without a saved location', () {
    expect(
      buildPrayerAlarmSchedule(const PrayerSettings(), DateTime(2026), days: 2),
      isEmpty,
    );
  });

  test('omits prayer times already passed today', () {
    final midnight = DateTime(2026, 11, 23);
    const settings = PrayerSettings(latitude: 24.8607, longitude: 67.0011);
    final all = buildPrayerAlarmSchedule(settings, midnight, days: 1);
    final later = buildPrayerAlarmSchedule(
      settings,
      DateTime(2026, 11, 23, 13, 0),
      days: 1,
    );
    expect(later.length, lessThan(all.length));
    expect(
      later.every(
        (a) =>
            (a['timestamp']! as int) >
            DateTime(2026, 11, 23, 13).millisecondsSinceEpoch,
      ),
      isTrue,
    );
  });
}
