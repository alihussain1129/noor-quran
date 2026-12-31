import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/prayer/data/prayer_alarm_scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('disabled prayer alarms publish an empty schedule and request token',
      () async {
    final prefs = await SharedPreferences.getInstance();

    final result = await rebuildPrayerAlarmsInBackground(
      preferences: prefs,
      now: DateTime(2026, 11, 23),
      requestId: 'refresh-1',
    );

    expect(result, isTrue);
    expect(
      prefs.getString('noor.prayer.background_schedule_json'),
      '[]',
    );
    expect(
      prefs.getString('noor.prayer.background_request_id'),
      'refresh-1',
    );
  });

  test('background refresh rebuilds future prayer alarms from saved settings',
      () async {
    SharedPreferences.setMockInitialValues({
      'prayer.alarms.enabled': true,
      'prayer.lat': 24.8607,
      'prayer.lon': 67.0011,
      'prayer.method': 'karachi',
      'prayer.hanafi': true,
      'prayer.alarms.disabled': <String>[],
      'prayer.alarms.suhoor_lead': 30,
      'prayer.alarms.ring': false,
    });
    final prefs = await SharedPreferences.getInstance();

    final result = await rebuildPrayerAlarmsInBackground(
      preferences: prefs,
      now: DateTime(2026, 11, 23),
      requestId: 'refresh-2',
    );

    final raw = prefs.getString('noor.prayer.background_schedule_json');
    final alarms = jsonDecode(raw!) as List<dynamic>;
    expect(result, isTrue);
    expect(alarms, isNotEmpty);
    expect(
      alarms.every(
        (alarm) =>
            (alarm as Map<String, dynamic>)['timestamp'] as int >
            DateTime(2026, 11, 23).millisecondsSinceEpoch,
      ),
      isTrue,
    );
    expect(prefs.getString('noor.prayer.background_request_id'), 'refresh-2');
  });
}
