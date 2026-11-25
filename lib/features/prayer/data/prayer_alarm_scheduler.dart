import 'dart:convert';

import 'package:flutter/services.dart';

import '../../more/data/ramadan.dart';
import 'prayer_calc.dart';
import 'prayer_settings.dart';

const _channel = MethodChannel('com.noor.noor/prayer_alarms');

/// Build a rolling schedule. Android stores this list and arms only the next
/// event; the receiver advances to the next timestamp after each alarm.
/// The list is regenerated whenever the app opens or prayer settings change.
///
/// With [ramadanAlarms] on, every day of Ramadan also gets a Suhoor alarm
/// ([PrayerSettings.suhoorLeadMinutes] before Fajr) and an Iftar alarm at
/// Maghrib. Both are marked `ring: true`, so Android rings them like an alarm
/// clock. On those days the Iftar alarm replaces the plain Maghrib reminder,
/// because Android arms one alarm at a time and two at the same minute would
/// clash.
List<Map<String, Object>> buildPrayerAlarmSchedule(
  PrayerSettings settings,
  DateTime now, {
  int days = 370,
  bool ramadanAlarms = false,
  int hijriOffset = 0,
}) {
  if (!settings.hasLocation || days < 1) return const [];

  final suhoorOn =
      ramadanAlarms && !settings.disabledPrayers.contains('suhoor');
  final iftarOn = ramadanAlarms && !settings.disabledPrayers.contains('iftar');

  final alarms = <Map<String, Object>>[];
  for (var offset = 0; offset < days; offset++) {
    final date = DateTime(now.year, now.month, now.day + offset);
    final ramadanDay =
        (suhoorOn || iftarOn) &&
        ramadanInfo(date, offsetDays: hijriOffset).isRamadan;
    for (final prayer in prayerTimesFor(settings, date)) {
      if (!prayer.isPrayer) continue;

      if (ramadanDay && suhoorOn && prayer.kind == PrayerKind.fajr) {
        final at = prayer.time.subtract(
          Duration(minutes: settings.suhoorLeadMinutes),
        );
        if (at.isAfter(now)) {
          alarms.add({
            'id': 'suhoor_${at.millisecondsSinceEpoch}',
            'timestamp': at.millisecondsSinceEpoch,
            'title': 'Noor • Suhoor',
            'body': 'Suhoor ends in ${settings.suhoorLeadMinutes} minutes.',
            'ring': true,
          });
        }
      }
      if (ramadanDay && iftarOn && prayer.kind == PrayerKind.maghrib) {
        if (prayer.time.isAfter(now)) {
          alarms.add({
            'id': 'iftar_${prayer.time.millisecondsSinceEpoch}',
            'timestamp': prayer.time.millisecondsSinceEpoch,
            'title': 'Noor • Iftar',
            'body': 'It is time for iftar and Maghrib prayer.',
            'ring': true,
          });
        }
        continue;
      }

      if (!prayer.time.isAfter(now)) continue;
      if (settings.disabledPrayers.contains(prayer.kind.name)) continue;
      final name = switch (prayer.kind) {
        PrayerKind.fajr => 'Fajr',
        PrayerKind.dhuhr => 'Dhuhr',
        PrayerKind.asr => 'Asr',
        PrayerKind.maghrib => 'Maghrib',
        PrayerKind.isha => 'Isha',
        PrayerKind.sunrise => 'Sunrise',
      };
      alarms.add({
        'id': '${prayer.kind.name}_${prayer.time.millisecondsSinceEpoch}',
        'timestamp': prayer.time.millisecondsSinceEpoch,
        'title': 'Noor • $name',
        'body': 'It is time for $name prayer.',
        if (settings.ringPrayers) 'ring': true,
      });
    }
  }
  alarms.sort(
    (a, b) => (a['timestamp']! as int).compareTo(b['timestamp']! as int),
  );
  return alarms;
}

/// Returns `scheduled`, `scheduled_inexact`, `notification_permission_required`,
/// or `unavailable`. No network access or account is involved.
Future<String> schedulePrayerAlarms(
  PrayerSettings settings, {
  DateTime? now,
  int hijriOffset = 0,
}) async {
  if (!settings.hasLocation) return 'location_required';
  final alarms = buildPrayerAlarmSchedule(
    settings,
    now ?? DateTime.now(),
    ramadanAlarms: true,
    hijriOffset: hijriOffset,
  );
  if (alarms.isEmpty) {
    // Nothing left to schedule (for example every prayer switched off): make
    // sure an older schedule is not left armed.
    await cancelPrayerAlarms();
    return 'no_future_prayers';
  }
  try {
    return await _channel.invokeMethod<String>('schedule', {
          'alarmsJson': jsonEncode(alarms),
        }) ??
        'unavailable';
  } on MissingPluginException {
    return 'unavailable';
  } on PlatformException {
    return 'unavailable';
  }
}

Future<void> cancelPrayerAlarms() async {
  try {
    await _channel.invokeMethod<void>('cancel');
  } on MissingPluginException {
    // Prayer alarms are Android-only.
  } on PlatformException {
    // The UI state remains off; the next app start can reconcile it.
  }
}

Future<void> restorePrayerAlarms(
  PrayerSettings settings, {
  int hijriOffset = 0,
}) async {
  if (settings.alarmsEnabled && settings.hasLocation) {
    await schedulePrayerAlarms(settings, hijriOffset: hijriOffset);
  }
}

/// What Android currently allows. [available] is false off Android or when the
/// native side is missing; the other fields are then not meaningful.
class PrayerAlarmStatus {
  const PrayerAlarmStatus({
    required this.available,
    this.notifications = true,
    this.exactAlarm = true,
    this.batteryUnrestricted = false,
  });

  final bool available;
  final bool notifications;
  final bool exactAlarm;
  final bool batteryUnrestricted;
}

Future<PrayerAlarmStatus> prayerAlarmStatus() async {
  try {
    final m = await _channel.invokeMapMethod<String, Object?>('status');
    if (m == null) return const PrayerAlarmStatus(available: false);
    return PrayerAlarmStatus(
      available: true,
      notifications: m['notifications'] == true,
      exactAlarm: m['exactAlarm'] == true,
      batteryUnrestricted: m['batteryUnrestricted'] == true,
    );
  } on MissingPluginException {
    return const PrayerAlarmStatus(available: false);
  } on PlatformException {
    return const PrayerAlarmStatus(available: false);
  }
}

Future<void> openExactAlarmSettings() => _open('openExactAlarmSettings');

Future<void> openBatterySettings() => _open('openBatterySettings');

Future<void> _open(String method) async {
  try {
    await _channel.invokeMethod<void>(method);
  } on MissingPluginException {
    // Android only.
  } on PlatformException {
    // Nothing to open.
  }
}

/// Rings the Suhoor and Iftar alarm right now, so you can hear it.
Future<void> testRamadanAlarm() => _open('testRing');

/// Opens the phone's alarm sound picker for the Ramadan alarms.
Future<void> pickRamadanTone() => _open('pickTone');

/// Opens the phone's alarm sound picker for the five prayers.
Future<void> pickPrayerTone() => _open('pickPrayerTone');

/// Rings a prayer alarm right now, so you can hear it.
Future<void> testPrayerRing() => _open('testPrayerRing');
