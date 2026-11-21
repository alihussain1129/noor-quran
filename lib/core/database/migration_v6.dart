import 'package:sqflite/sqflite.dart';

/// Additive only: installable translation and tafseer packs.
///
/// Every pack must point at a content_source row, so licence and attribution
/// always live in the registry. There is deliberately no foreign key to
/// quran_ayah: replacing the Quran text can never delete a pack, and removing
/// a pack deletes only that pack's own rows.
Future<void> migrationV6(Database db) async {
  await db.execute('''
    CREATE TABLE translation_pack (
      id TEXT PRIMARY KEY,
      content_source_id TEXT NOT NULL REFERENCES content_source(id),
      language TEXT NOT NULL,
      direction TEXT NOT NULL CHECK (direction IN ('rtl', 'ltr')),
      title TEXT NOT NULL,
      translator TEXT NOT NULL,
      publisher TEXT,
      edition TEXT,
      source_reference TEXT,
      checksum_sha256 TEXT NOT NULL,
      installed_on TEXT NOT NULL
    )
  ''');
  await db.execute('''
    CREATE TABLE translation_text (
      pack_id TEXT NOT NULL
        REFERENCES translation_pack(id) ON DELETE CASCADE,
      surah INTEGER NOT NULL CHECK (surah BETWEEN 1 AND 114),
      ayah INTEGER NOT NULL CHECK (ayah >= 1),
      text TEXT NOT NULL,
      PRIMARY KEY (pack_id, surah, ayah)
    )
  ''');

  await db.execute('''
    CREATE TABLE tafseer_pack (
      id TEXT PRIMARY KEY,
      content_source_id TEXT NOT NULL REFERENCES content_source(id),
      language TEXT NOT NULL,
      direction TEXT NOT NULL CHECK (direction IN ('rtl', 'ltr')),
      title TEXT NOT NULL,
      author TEXT NOT NULL,
      publisher TEXT,
      edition TEXT,
      text_format TEXT NOT NULL
        CHECK (text_format IN ('plain', 'markdown', 'html')),
      source_reference TEXT,
      checksum_sha256 TEXT NOT NULL,
      installed_on TEXT NOT NULL
    )
  ''');
  // A tafseer entry often explains a run of ayahs, so it stores a range.
  await db.execute('''
    CREATE TABLE tafseer_entry (
      pack_id TEXT NOT NULL
        REFERENCES tafseer_pack(id) ON DELETE CASCADE,
      surah INTEGER NOT NULL CHECK (surah BETWEEN 1 AND 114),
      ayah_start INTEGER NOT NULL CHECK (ayah_start >= 1),
      ayah_end INTEGER NOT NULL,
      body TEXT NOT NULL,
      PRIMARY KEY (pack_id, surah, ayah_start),
      CHECK (ayah_end >= ayah_start)
    )
  ''');
}
