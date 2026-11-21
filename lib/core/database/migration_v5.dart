import 'package:sqflite/sqflite.dart';

/// Additive only: a derived search index. It is rebuilt from quran_ayah and
/// never replaces it, so there is deliberately no foreign key.
Future<void> migrationV5(Database db) async {
  await db.execute('''
    CREATE TABLE quran_search (
      surah INTEGER NOT NULL,
      ayah INTEGER NOT NULL,
      norm_plain TEXT NOT NULL,
      norm_alef TEXT NOT NULL,
      PRIMARY KEY (surah, ayah)
    ) WITHOUT ROWID
  ''');
  await db.execute('''
    CREATE TABLE search_meta (
      key TEXT PRIMARY KEY,
      value TEXT NOT NULL
    )
  ''');
}
