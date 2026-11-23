import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/prayer/data/prayer_alarm_scheduler.dart';
import 'package:noor/features/prayer/data/prayer_settings.dart';

void main() {
  final now = DateTime(2026, 11, 23, 0, 0);
  const lahore = PrayerSettings(latitude: 31.5204, longitude: 74.3587);

  List<String> kinds(PrayerSettings s) => [
    for (final a in buildPrayerAlarmSchedule(s, now, days: 2))
      (a['id']! as String).split('_').first,
  ];

  test('all five prayers are scheduled by default, never sunrise', () {
    final k = kinds(lahore);
    expect(k.toSet(), {'fajr', 'dhuhr', 'asr', 'maghrib', 'isha'});
    expect(k, hasLength(10));
  });

  test('a switched-off prayer is left out, the others stay', () {
    final k = kinds(lahore.copyWith(disabledPrayers: {'fajr', 'isha'}));
    expect(k.toSet(), {'dhuhr', 'asr', 'maghrib'});
    expect(k, hasLength(6));
  });

  test('everything off gives an empty schedule', () {
    final all = lahore.copyWith(
      disabledPrayers: {'fajr', 'dhuhr', 'asr', 'maghrib', 'isha'},
    );
    expect(buildPrayerAlarmSchedule(all, now, days: 2), isEmpty);
  });

  test('no past times and no duplicate ids', () {
    final list = buildPrayerAlarmSchedule(lahore, now, days: 3);
    final ids = list.map((a) => a['id']).toSet();
    expect(ids.length, list.length);
    for (final a in list) {
      expect((a['timestamp']! as int) > now.millisecondsSinceEpoch, isTrue);
    }
  });
}
