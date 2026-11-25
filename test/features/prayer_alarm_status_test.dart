import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/prayer/data/prayer_alarm_scheduler.dart';
import 'package:noor/features/prayer/data/prayer_settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.noor.noor/prayer_alarms');
  final calls = <String>[];
  Object? statusReply;

  setUp(() {
    calls.clear();
    statusReply = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call.method);
          return call.method == 'status' ? statusReply : null;
        });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('with every prayer off, an older schedule is cancelled', () async {
    const s = PrayerSettings(
      latitude: 31.5204,
      longitude: 74.3587,
      disabledPrayers: {
        'fajr',
        'dhuhr',
        'asr',
        'maghrib',
        'isha',
        'suhoor',
        'iftar',
      },
    );
    final r = await schedulePrayerAlarms(s, now: DateTime(2026, 11, 23));
    expect(r, 'no_future_prayers');
    expect(calls, ['cancel']);
  });

  test('prayers off but Ramadan alarms on still sends a schedule', () async {
    const s = PrayerSettings(
      latitude: 31.5204,
      longitude: 74.3587,
      disabledPrayers: {'fajr', 'dhuhr', 'asr', 'maghrib', 'isha'},
    );
    final r = await schedulePrayerAlarms(s, now: DateTime(2026, 11, 23));
    expect(r, isNot('no_future_prayers'));
    expect(calls, ['schedule']);
  });

  test('without a location nothing is scheduled or cancelled', () async {
    final r = await schedulePrayerAlarms(
      const PrayerSettings(),
      now: DateTime(2026, 11, 23),
    );
    expect(r, 'location_required');
    expect(calls, isEmpty);
  });

  test('status is read from the native side', () async {
    statusReply = {
      'notifications': true,
      'exactAlarm': false,
      'batteryUnrestricted': false,
    };
    final st = await prayerAlarmStatus();
    expect(st.available, isTrue);
    expect(st.notifications, isTrue);
    expect(st.exactAlarm, isFalse);
    expect(st.batteryUnrestricted, isFalse);
  });

  test('a missing native side is reported as unavailable', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    expect((await prayerAlarmStatus()).available, isFalse);
  });
}
