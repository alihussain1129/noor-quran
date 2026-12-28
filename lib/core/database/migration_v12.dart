import 'package:sqflite/sqflite.dart';

/// Adds verse-level storage for additional script editions.
///
/// The original quran_ayah table remains the untouched default Uthmani
/// edition. Additional scripts are stored independently and can be installed
/// or removed without affecting bookmarks, progress, search, or the default
/// Quran text.
Future<void> migrationV12(Database db) async {
  await db.execute('''
    CREATE TABLE quran_ayah_edition (
      edition_id TEXT NOT NULL REFERENCES script_edition(id) ON DELETE CASCADE,
      surah INTEGER NOT NULL CHECK (surah BETWEEN 1 AND 114),
      ayah INTEGER NOT NULL CHECK (ayah >= 1),
      text TEXT NOT NULL,
      PRIMARY KEY (edition_id, surah, ayah)
    ) WITHOUT ROWID
  ''');

  await db.execute('''
    CREATE INDEX idx_quran_ayah_edition_lookup
    ON quran_ayah_edition(edition_id, surah, ayah)
  ''');
}
