import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/prefs.dart';
import 'prayer_alarm_scheduler.dart';

enum PrayerMethod {
  karachi,
  muslimWorldLeague,
  ummAlQura,
  egyptian,
  northAmerica,
  moonsighting,
}

extension PrayerMethodLabel on PrayerMethod {
  /// Proper names of the authorities, shown as they are.
  String get label => switch (this) {
    PrayerMethod.karachi => 'University of Islamic Sciences, Karachi',
    PrayerMethod.muslimWorldLeague => 'Muslim World League',
    PrayerMethod.ummAlQura => 'Umm al-Qura, Makkah',
    PrayerMethod.egyptian => 'Egyptian General Authority of Survey',
    PrayerMethod.northAmerica => 'ISNA (North America)',
    PrayerMethod.moonsighting => 'Moonsighting Committee',
  };
}

class PrayerSettings {
  const PrayerSettings({
    this.method = PrayerMethod.karachi,
    this.hanafi = true,
    this.alarmsEnabled = false,
    this.disabledPrayers = const <String>{},
    this.latitude,
    this.longitude,
  });

  final PrayerMethod method;
  final bool hanafi;
  final bool alarmsEnabled;

  /// PrayerKind names (e.g. 'fajr') whose notification is switched off.
  final Set<String> disabledPrayers;
  final double? latitude;
  final double? longitude;

  bool get hasLocation => latitude != null && longitude != null;

  PrayerSettings copyWith({
    PrayerMethod? method,
    bool? hanafi,
    bool? alarmsEnabled,
    Set<String>? disabledPrayers,
    double? latitude,
    double? longitude,
  }) => PrayerSettings(
    method: method ?? this.method,
    hanafi: hanafi ?? this.hanafi,
    alarmsEnabled: alarmsEnabled ?? this.alarmsEnabled,
    disabledPrayers: disabledPrayers ?? this.disabledPrayers,
    latitude: latitude ?? this.latitude,
    longitude: longitude ?? this.longitude,
  );
}

const _kMethod = 'prayer.method';
const _kHanafi = 'prayer.hanafi';
const _kAlarmsEnabled = 'prayer.alarms.enabled';
const _kDisabledPrayers = 'prayer.alarms.disabled';
const _kLat = 'prayer.lat';
const _kLon = 'prayer.lon';

/// Stored on this device only. Nothing here is ever sent anywhere.
class PrayerSettingsNotifier extends Notifier<PrayerSettings> {
  @override
  PrayerSettings build() {
    final p = ref.watch(sharedPrefsProvider);
    final name = p.getString(_kMethod);
    var method = PrayerMethod.karachi;
    for (final m in PrayerMethod.values) {
      if (m.name == name) method = m;
    }
    final lat = p.getDouble(_kLat);
    final lon = p.getDouble(_kLon);
    final valid =
        lat != null &&
        lon != null &&
        lat >= -90 &&
        lat <= 90 &&
        lon >= -180 &&
        lon <= 180;
    return PrayerSettings(
      method: method,
      hanafi: p.getBool(_kHanafi) ?? true,
      alarmsEnabled: p.getBool(_kAlarmsEnabled) ?? false,
      disabledPrayers: (p.getStringList(_kDisabledPrayers) ?? const <String>[])
          .toSet(),
      latitude: valid ? lat : null,
      longitude: valid ? lon : null,
    );
  }

  Future<void> setMethod(PrayerMethod m) async {
    state = state.copyWith(method: m);
    await ref.read(sharedPrefsProvider).setString(_kMethod, m.name);
    await _refreshAlarmsIfEnabled();
  }

  Future<void> setHanafi(bool v) async {
    state = state.copyWith(hanafi: v);
    await ref.read(sharedPrefsProvider).setBool(_kHanafi, v);
    await _refreshAlarmsIfEnabled();
  }

  Future<void> setLocation(double lat, double lon) async {
    state = state.copyWith(latitude: lat, longitude: lon);
    final p = ref.read(sharedPrefsProvider);
    await p.setDouble(_kLat, lat);
    await p.setDouble(_kLon, lon);
    await _refreshAlarmsIfEnabled();
  }

  Future<String?> setAlarmsEnabled(bool enabled) async {
    state = state.copyWith(alarmsEnabled: enabled);
    await ref.read(sharedPrefsProvider).setBool(_kAlarmsEnabled, enabled);
    if (!enabled) {
      await cancelPrayerAlarms();
      return null;
    }
    final result = await schedulePrayerAlarms(state);
    if (result == 'scheduled' || result == 'scheduled_inexact') return result;
    state = state.copyWith(alarmsEnabled: false);
    await ref.read(sharedPrefsProvider).setBool(_kAlarmsEnabled, false);
    return result;
  }

  Future<void> setPrayerEnabled(String kindName, bool enabled) async {
    final next = {...state.disabledPrayers};
    if (enabled) {
      next.remove(kindName);
    } else {
      next.add(kindName);
    }
    state = state.copyWith(disabledPrayers: next);
    await ref
        .read(sharedPrefsProvider)
        .setStringList(_kDisabledPrayers, (next.toList()..sort()));
    await _refreshAlarmsIfEnabled();
  }

  Future<void> _refreshAlarmsIfEnabled() async {
    if (state.alarmsEnabled && state.hasLocation) {
      await schedulePrayerAlarms(state);
    }
  }
}

final prayerSettingsProvider =
    NotifierProvider<PrayerSettingsNotifier, PrayerSettings>(
      PrayerSettingsNotifier.new,
    );
