import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart' show Database;
import 'package:workmanager/workmanager.dart';

import '../../../core/content/content_providers.dart';
import '../../../core/database/app_database.dart';
import '../../../core/storage/prefs.dart';
import 'live_wallpaper_channel.dart';
import 'wallpaper_auto_engine.dart';
import 'wallpaper_settings.dart';
import 'wallpaper_settings_store.dart';
import '../../prayer/data/prayer_alarm_scheduler.dart';

const kAutoTaskName = 'noor.wallpaper.auto';
const kWallpaperDateRefreshTaskName = 'noor.wallpaper.date-refresh';

/// Runs in the background (also with the app closed and after a restart).
/// Android decides the exact time; the wallpaper itself switches on schedule.json
/// by the clock, so a late run never makes a change late.
@pragma('vm:entry-point')
void noorBackgroundDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      WidgetsFlutterBinding.ensureInitialized();
      ui.DartPluginRegistrant.ensureInitialized();
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      if (task == kPrayerAlarmRefreshTaskName) {
        return await rebuildPrayerAlarmsInBackground(
          preferences: prefs,
          requestId: inputData?['request_id'] as String?,
        );
      }
      if (task == kWallpaperDateRefreshTaskName) {
        final hasLegacySnapshot =
            prefs.getString(liveWallpaperSnapshotPreferenceKey) != null;
        final hasKnownGenerationRoot =
            (prefs.getString(kAutoRootKey)?.isNotEmpty ?? false);
        if (!hasLegacySnapshot && !hasKnownGenerationRoot) return true;
        final container = ProviderContainer(
          overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
        );
        try {
          final settings = container.read(wallpaperSettingsProvider);
          final automaticScheduleIsActive =
              (prefs.getBool(kAutoEnabledKey) ?? false) &&
              (settings.rotation != RotationInterval.manual ||
                  settings.customIntervalEnabled);
          if (automaticScheduleIsActive) {
            final result = await refreshScheduledWallpaperDateData(
              container,
              prefs,
            );
            return result.ok;
          }
          if (prefs.getBool(kAutoEnabledKey) ?? false) {
            await clearAutoWallpaperSchedule(prefs);
          }
          final result = await refreshWallpaperDateData(container);
          return result.ok;
        } finally {
          container.dispose();
        }
      }
      if (task != kAutoTaskName) return false;
      if (!(prefs.getBool(kAutoEnabledKey) ?? false)) {
        return true;
      }
      // Its own connection: closing it must never close the app's database.
      final db = await AppDatabase.open(singleInstance: false);
      try {
        final container = ProviderContainer(
          overrides: [
            sharedPrefsProvider.overrideWithValue(prefs),
            databaseProvider.overrideWithValue(db),
          ],
        );
        try {
          await runAutoWallpaper(container);
        } finally {
          container.dispose();
        }
      } finally {
        await db.close();
      }
      return true;
    } catch (_) {
      return false;
    }
  });
}

/// Keeps manual live wallpapers' Hijri and prayer data current after
/// midnight, even when automatic wallpaper rotation is disabled.
Future<void> registerWallpaperDateRefreshJob() async {
  await Workmanager().registerPeriodicTask(
    kWallpaperDateRefreshTaskName,
    kWallpaperDateRefreshTaskName,
    frequency: const Duration(minutes: 15),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.replace,
  );
}

Future<String?> _registerBackgroundJob() async {
  try {
    await Workmanager().initialize(noorBackgroundDispatcher);
    await Workmanager().registerPeriodicTask(
      kAutoTaskName,
      kAutoTaskName,
      frequency: const Duration(minutes: 15),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.replace,
    );
    return null;
  } catch (e) {
    return 'The background job could not start ($e).';
  }
}

/// Turns automatic change on, starts the background job and plans now.
Future<AutoRunResult> enableAutoWallpaper(
  ProviderContainer container, {
  required int width,
  required int height,
}) async {
  final prefs = container.read(sharedPrefsProvider);
  await prefs.setBool(kAutoEnabledKey, true);
  await prefs.setInt(kAutoWidthKey, width);
  await prefs.setInt(kAutoHeightKey, height);
  final root = await liveWallpaperGenerationRoot();
  if (root != null && root.isNotEmpty) {
    await prefs.setString(kAutoRootKey, root);
  }
  final warning = await _registerBackgroundJob();
  final r = await runAutoWallpaper(container, force: true);
  return warning == null ? r : AutoRunResult(r.ok, '${r.message} $warning');
}

/// Turns it off and goes back to the wallpaper set in Wallpaper Studio.
Future<void> disableAutoWallpaper(SharedPreferences prefs) async {
  await prefs.setBool(kAutoEnabledKey, false);
  try {
    await Workmanager().cancelByUniqueName(kAutoTaskName);
  } catch (_) {
    // It was not registered.
  }
  // Freeze the currently active generation instead of leaving old future
  // prayer-time slots in schedule.json.
  await clearAutoWallpaperSchedule(prefs);
}

/// Called once when the app opens: keeps the schedule topped up.
Future<void> autoWallpaperOnAppStart(
  SharedPreferences prefs,
  Database db,
) async {
  try {
    if (!(prefs.getBool(kAutoEnabledKey) ?? false)) {
      return;
    }
    await Future<void>.delayed(const Duration(seconds: 4));
    await _registerBackgroundJob();
    final container = ProviderContainer(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        databaseProvider.overrideWithValue(db),
      ],
    );
    try {
      await runAutoWallpaper(container);
    } finally {
      container.dispose();
    }
  } catch (_) {
    // Never block or crash the app because of this.
  }
}
