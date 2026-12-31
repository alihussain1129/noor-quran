import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/storage/prefs.dart';
import 'wallpaper_settings.dart';

class WallpaperSettingsStore {
  WallpaperSettingsStore(this._prefs);

  final SharedPreferences _prefs;
  static const key = 'wallpaper.settings.v1';

  WallpaperSettings load() {
    final raw = _prefs.getString(key);
    if (raw == null) return const WallpaperSettings();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return WallpaperSettings.fromJson(decoded);
      }
    } catch (_) {
      // Corrupt data: fall through to the defaults.
    }
    return const WallpaperSettings();
  }

  Future<void> save(WallpaperSettings s) =>
      _prefs.setString(key, jsonEncode(s.toJson()));
}

final wallpaperSettingsStoreProvider = Provider<WallpaperSettingsStore>(
  (ref) => WallpaperSettingsStore(ref.watch(sharedPrefsProvider)),
);

class WallpaperSettingsNotifier extends Notifier<WallpaperSettings> {
  @override
  WallpaperSettings build() => ref.read(wallpaperSettingsStoreProvider).load();

  /// Applies an in-memory edit while a continuous control is being dragged.
  /// The UI rebuilds immediately, without writing preferences or refreshing
  /// the Android wallpaper for every pointer event.
  void preview(WallpaperSettings Function(WallpaperSettings current) change) {
    state = change(state);
  }

  /// Persists the latest preview after the user finishes the interaction.
  Future<void> persist() => ref.read(wallpaperSettingsStoreProvider).save(state);

  Future<void> update(
    WallpaperSettings Function(WallpaperSettings current) change,
  ) async {
    state = change(state);
    await persist();
  }

  Future<void> reset() => update((_) => const WallpaperSettings());
}

final wallpaperSettingsProvider =
    NotifierProvider<WallpaperSettingsNotifier, WallpaperSettings>(
      WallpaperSettingsNotifier.new,
    );
