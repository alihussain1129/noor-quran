import 'package:sqflite/sqflite.dart';

/// Additive only: user bookmarks. No foreign key to quran_ayah on purpose, so
/// replacing Quran content can never cascade-delete a user's bookmarks.
Future<void> migrationV4(Database db) async {
  await db.execute('''
    CREATE TABLE bookmark (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      surah INTEGER NOT NULL CHECK (surah BETWEEN 1 AND 114),
      ayah INTEGER NOT NULL CHECK (ayah >= 1),
      created_at TEXT NOT NULL,
      UNIQUE (surah, ayah)
    )
  ''');
}
