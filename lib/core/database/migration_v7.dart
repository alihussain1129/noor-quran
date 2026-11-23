import 'package:sqflite/sqflite.dart';

/// Additive only: installable duas packs.
///
/// Every pack points at a content_source row, so licence and attribution
/// always live in the registry. Removing a pack deletes only that pack's own
/// rows. Text columns are stored exactly as the pack file gave them.
Future<void> migrationV7(Database db) async {
  await db.execute('''
    CREATE TABLE dua_pack (
      id TEXT PRIMARY KEY,
      content_source_id TEXT NOT NULL REFERENCES content_source(id),
      title TEXT NOT NULL,
      publisher TEXT,
      edition TEXT,
      source_reference TEXT,
      checksum_sha256 TEXT NOT NULL,
      installed_on TEXT NOT NULL
    )
  ''');
  await db.execute('''
    CREATE TABLE dua_entry (
      pack_id TEXT NOT NULL
        REFERENCES dua_pack(id) ON DELETE CASCADE,
      entry_id TEXT NOT NULL,
      sort INTEGER NOT NULL,
      category TEXT NOT NULL,
      title TEXT,
      arabic TEXT NOT NULL,
      transliteration TEXT,
      translations_json TEXT,
      reference TEXT,
      PRIMARY KEY (pack_id, entry_id)
    )
  ''');
  await db.execute(
    'CREATE INDEX idx_dua_entry_category ON dua_entry(category, pack_id, sort)',
  );
}
