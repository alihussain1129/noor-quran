import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
    await QuranInstaller.ensureInstalled(
      db,
      () => rootBundle.loadString(tanzilAssetPath),
    );
  } catch (e) {
    debugPrint('Quran install skipped: $e');
  }

  unawaited(autoWallpaperOnAppStart(prefs, db));

  // Android's boot receiver restores the last saved alarm schedule. Refresh
  // the rolling schedule at every app start so prayer settings/time changes
  // are reflected without requiring the user to toggle alarms off and on.
  final prayerContainer = ProviderContainer(
    overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
  );
  unawaited(
    restorePrayerAlarms(
      prayerContainer.read(prayerSettingsProvider),
      hijriOffset: prayerContainer.read(hijriOffsetProvider),
    ).whenComplete(prayerContainer.dispose),
  );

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
