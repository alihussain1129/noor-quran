import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart' show Database;
import 'package:workmanager/workmanager.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'app/app.dart';
import 'app/noor_splash.dart';
import 'core/content/content_providers.dart';
import 'core/content/quran_installer.dart';
import 'core/content/registry_reviews.dart';
import 'core/content/registry_seed.dart';
import 'core/content/script_editions.dart';
import 'core/content/bundled_content.dart';
import 'core/content/bundled_duas.dart';
import 'core/content/font_registry.dart';
import 'core/fonts/indopak_font_download_service.dart';
import 'core/content/tanzil_constants.dart';
import 'core/database/app_database.dart';
import 'core/backup/noor_backup_service.dart';
import 'core/storage/prefs.dart';
import 'features/wallpaper_studio/data/wallpaper_auto_worker.dart';
import 'features/prayer/data/prayer_settings.dart';
import 'features/prayer/data/prayer_alarm_scheduler.dart';
import 'features/more/data/islamic_calendar.dart';
import 'features/quran/data/search_repository.dart';

Future<void> main() async {
  final sw = Stopwatch()..start();
  WidgetsFlutterBinding.ensureInitialized();
  // Paint the branded first frame before initializing the audio service or
  // opening local databases. The splash remains visible during boot work.
  runApp(const NoorSplash());
  // Audio notification setup is optional for opening the reader and other
  // offline features. A plugin/service failure must not leave Noor stuck on
  // the splash screen when the device has no network or audio service access.
  try {
    await JustAudioBackground.init(
      androidNotificationChannelId: 'com.noor.noor.channel.quran_audio',
      androidNotificationChannelName: 'Quran recitation',
      androidNotificationOngoing: true,
    ).timeout(const Duration(seconds: 8));
  } catch (e) {
    debugPrint('Noor audio background initialization deferred: $e');
  }
  final prefs = await SharedPreferences.getInstance();
  try {
    await NoorBackupService.recoverInterruptedRestore(prefs);
  } catch (e) {
    // Never open a potentially half-restored database. The marker and safety
    // snapshot remain available for the next recovery attempt.
    debugPrint('Noor restore recovery needs attention: $e');
    rethrow;
  }
  debugPrint('NOORPERF before db open ${sw.elapsedMilliseconds}ms');
  final db = await AppDatabase.open();
  debugPrint('NOORPERF db open ${sw.elapsedMilliseconds}ms');

  await seedContentRegistry(db);
  await seedFontRegistry(db);
  await seedScriptEditions(db);
  // Register a previously downloaded, checksum-verified IndoPak font before
  // the reader can render the selected edition. No network request at startup.
  try {
    final indopakFont = IndopakFontDownloadService(database: db);
    if (await indopakFont.isInstalled()) {
      await indopakFont.loadCached();
    }
  } catch (e) {
    // Do not leave a stale "installed" flag that could enable a script whose
    // runtime font registration failed.
    await db.update(
      'content_version',
      {'installed': 0},
      where: 'id = ?',
      whereArgs: [qfIndopakFontVersionId],
    );
    await db.update(
      'script_edition',
      {'installed': 0},
      where: 'id = ?',
      whereArgs: [qfIndopakEditionId],
    );
    debugPrint('Cached IndoPak font could not be loaded: $e');
  }
  await applyRegistryReviews(db);
  debugPrint('NOORPERF seeds done ${sw.elapsedMilliseconds}ms');

  // Install the built-in dua libraries before providers read the database.
  // Pending source status is preserved; installation is not licence clearance.
  final duaResults = await installBundledDuas(
    db,
    loadAsset: rootBundle.loadString,
  );
  for (final result in duaResults) {
    if (!result.ok) debugPrint('Bundled dua install: ${result.message}');
  }

  // Apply the small bundled licence-review records before the first screen
  // can request Tafseer. The larger content installation remains deferred.
  try {
    await applyBundledOwnerReviews(db);
  } catch (e) {
    debugPrint('Bundled owner reviews could not be applied: $e');
  }

  // The installer refuses unless the registry clears the source.
  try {
    await _quickEnsureInstalled(
      db,
      () => rootBundle.loadString(tanzilAssetPath),
    );
  } catch (e) {
    debugPrint('Quran install skipped: $e');
  }

  debugPrint('NOORPERF content install done ${sw.elapsedMilliseconds}ms');
  _deferredStartup(prefs, db);

  runApp(
    ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        databaseProvider.overrideWithValue(db),
      ],
      child: NoorApp(
        showWelcome: !(prefs.getBool('noor_welcome_completed_v1') ?? false),
      ),
    ),
  );
}

/// Work that is not needed to draw the first screen. It runs shortly after
/// the app is visible so the first screen appears sooner.
void _deferredStartup(SharedPreferences prefs, Database db) {
  Future<void>.delayed(const Duration(seconds: 2), () {
    // Background scheduling and stale-temp cleanup are not prerequisites for
    // opening Noor. Defer them until the real app is already visible so a
    // slow Android background service cannot hold the user on the splash.
    unawaited(
      _initializeBackgroundJobs().then((_) => autoWallpaperOnAppStart(prefs, db)),
    );
    // Full integrity check of the stored Quran text, now that the first
    // screen is already showing. A failure reinstalls from the bundled file.
    unawaited(
      QuranInstaller.ensureInstalled(
        db,
        () => rootBundle.loadString(tanzilAssetPath),
      ).then((_) => SearchRepository(db).ensureIndex()).catchError((Object e) {
        debugPrint('Quran verification/search preparation failed: $e');
      }),
    );
    // Tafseer packs bundled in the APK install here, once, after first paint.
    unawaited(installBundledContent(db));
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

Future<void> _initializeBackgroundJobs() async {
  // Persist the background Dart entry point even when automatic wallpapers
  // are disabled; Android uses it to rebuild prayer alarms after time changes.
  try {
    await Workmanager()
        .initialize(noorBackgroundDispatcher)
        .timeout(const Duration(seconds: 8));
    await registerWallpaperDateRefreshJob()
        .timeout(const Duration(seconds: 8));
  } catch (e) {
    debugPrint('Noor background dispatcher initialization skipped: $e');
  }
  try {
    await NoorBackupService.cleanupStaleTemporaryFiles()
        .timeout(const Duration(seconds: 4));
  } catch (e) {
    debugPrint('Noor temporary backup cleanup skipped: $e');
  }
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
