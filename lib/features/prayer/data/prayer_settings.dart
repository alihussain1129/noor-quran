import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/prefs.dart';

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
    this.latitude,
    this.longitude,
  });

  final PrayerMethod method;
  final bool hanafi;
  final double? latitude;
  final double? longitude;

  bool get hasLocation => latitude != null && longitude != null;

  PrayerSettings copyWith({
    PrayerMethod? method,
    bool? hanafi,
    double? latitude,
    double? longitude,
  }) => PrayerSettings(
    method: method ?? this.method,
    hanafi: hanafi ?? this.hanafi,
    latitude: latitude ?? this.latitude,
    longitude: longitude ?? this.longitude,
  );
}

const _kMethod = 'prayer.method';
const _kHanafi = 'prayer.hanafi';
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
      latitude: valid ? lat : null,
      longitude: valid ? lon : null,
    );
  }

  Future<void> setMethod(PrayerMethod m) async {
    state = state.copyWith(method: m);
    await ref.read(sharedPrefsProvider).setString(_kMethod, m.name);
  }

  Future<void> setHanafi(bool v) async {
    state = state.copyWith(hanafi: v);
    await ref.read(sharedPrefsProvider).setBool(_kHanafi, v);
  }

  Future<void> setLocation(double lat, double lon) async {
    state = state.copyWith(latitude: lat, longitude: lon);
    final p = ref.read(sharedPrefsProvider);
    await p.setDouble(_kLat, lat);
    await p.setDouble(_kLon, lon);
  }
}

final prayerSettingsProvider =
    NotifierProvider<PrayerSettingsNotifier, PrayerSettings>(
      PrayerSettingsNotifier.new,
    );
