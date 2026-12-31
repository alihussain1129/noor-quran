import 'package:sqflite_common/sqlite_api.dart';

/// Typed, overlap-allowed tafseer blocks (pack format
/// "noor-tafseer-blocks-pack"). Additive: the v1 tafseer tables are untouched.
/// Block text is stored exactly as the source gave it.
Future<void> migrationV8(Database db) async {
  await db.execute('''
    CREATE TABLE tafseer_block_pack (
      id TEXT PRIMARY KEY,
      source_id TEXT NOT NULL,
      title TEXT NOT NULL,
      author TEXT NOT NULL,
      translator TEXT,
      language TEXT NOT NULL,
      publisher TEXT,
      edition TEXT,
      version TEXT,
      source_url TEXT,
      source_last_update TEXT,
      retrieved_at_utc TEXT,
      attribution TEXT NOT NULL,
      licence_note TEXT,
      raw_sha256 TEXT,
      block_count INTEGER NOT NULL
    )
  ''');
  await db.execute('''
    CREATE TABLE tafseer_block (
      pack_id TEXT NOT NULL
        REFERENCES tafseer_block_pack(id) ON DELETE CASCADE,
      block_id INTEGER NOT NULL,
      pos INTEGER NOT NULL,
      surah INTEGER NOT NULL,
      ayah_start INTEGER NOT NULL,
      ayah_end INTEGER NOT NULL,
      type TEXT NOT NULL,
      text TEXT NOT NULL,
      PRIMARY KEY (pack_id, block_id)
    )
  ''');
  await db.execute(
    'CREATE INDEX idx_tafseer_block_lookup '
    'ON tafseer_block(pack_id, surah, ayah_start, ayah_end)',
  );
}
