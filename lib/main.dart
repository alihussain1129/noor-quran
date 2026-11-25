import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart' show Database;

import 'app/app.dart';
import 'core/content/content_providers.dart';
import 'core/content/quran_installer.dart';
import 'core/content/registry_reviews.dart';
import 'core/content/registry_seed.dart';
import 'core/content/script_editions.dart';
import 'core/content/font_registry.dart';
import 'core/content/tanzil_constants.dart';
import 'core/database/app_database.dart';
import 'core/storage/prefs.dart';
import 'features/wallpaper_studio/data/wallpaper_auto_worker.dart';
import 'features/prayer/data/prayer_settings.dart';
import 'features/prayer/data/prayer_alarm_scheduler.dart';
import 'features/more/data/islamic_calendar.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final db = await AppDatabase.open();
  await seedContentRegistry(db);
  await seedFontRegistry(db);
  await seedScriptEditions(db);
  await applyRegistryReviews(db);

  // The installer refuses unless the registry clears the source.
  try {
    await _quickEnsureInstalled(
      db,
      () => rootBundle.loadString(tanzilAssetPath),
    );
  } catch (e) {
    debugPrint('Quran install skipped: $e');
  }

  _deferredStartup(prefs, db);

  runApp(
    ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        databaseProvider.overrideWithValue(db),
      ],
      child: const NoorApp(),
    ),
  );
}

/// Work that is not needed to draw the first screen. It runs shortly after
/// the app is visible so the first screen appears sooner.
void _deferredStartup(SharedPreferences prefs, Database db) {
  Future<void>.delayed(const Duration(seconds: 2), () {
    // Full integrity check of the stored Quran text, now that the first
    // screen is already showing. A failure reinstalls from the bundled file.
    unawaited(
      QuranInstaller.ensureInstalled(
        db,
        () => rootBundle.loadString(tanzilAssetPath),
      ).catchError((Object e) {
        debugPrint('Quran verification failed: $e');
      }),
    );
    unawaited(autoWallpaperOnAppStart(prefs, db));

    // Android's boot receiver restores the last saved alarm schedule. Refresh
    // the rolling schedule at every app start so prayer settings/time changes
    // are reflected without toggling alarms off and on.
    final prayerContainer = ProviderContainer(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
    );
    unawaited(
      restorePrayerAlarms(
        prayerContainer.read(prayerSettingsProvider),
        hijriOffset: prayerContainer.read(hijriOffsetProvider),
      ).whenComplete(prayerContainer.dispose),
    );
  });
}

/// Skips the slow full check when the quick check already passes. The full
/// check still runs shortly after the first screen (see _deferredStartup).
Future<void> _quickEnsureInstalled(
  Database db,
  Future<String> Function() loadText,
) async {
  if (await QuranInstaller.isInstalledQuick(db)) {
    return;
  }
  await QuranInstaller.ensureInstalled(db, loadText);
}
