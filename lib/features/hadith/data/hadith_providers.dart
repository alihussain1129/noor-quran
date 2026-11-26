import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'hadith_installer.dart';
import 'hadith_store.dart';

const hadithDbFileName = 'hadith.db';

/// Opens the Hadith database, installing the bundled one first if none exists.
///
/// Only an owner-confirmed database is ever installed, and an existing
/// database is never replaced. A missing or invalid database retains the
/// existing empty-state experience.
final hadithStoreProvider = FutureProvider<HadithStore?>((ref) async {
  final dbDir = await getDatabasesPath();
  try {
    await installBundledHadithIfMissing(
      databasesPath: dbDir,
      fileName: hadithDbFileName,
    );
  } catch (_) {
    // Installation problems fall back to the empty state.
  }
  final path = p.join(dbDir, hadithDbFileName);
  final store = await HadithStore.open(path);
  if (store != null) {
    ref.onDispose(store.close);
  }
  return store;
});
