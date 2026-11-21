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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final db = await AppDatabase.open();
  await seedContentRegistry(db);
  await seedFontRegistry(db);
  await applyRegistryReviews(db);
  await seedScriptEditions(db);

  // The installer refuses unless the registry clears the source.
  try {
    await QuranInstaller.ensureInstalled(
      db,
      () => rootBundle.loadString(tanzilAssetPath),
    );
  } catch (e) {
    debugPrint('Quran install skipped: $e');
  }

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
