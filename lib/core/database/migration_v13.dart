import 'package:sqflite/sqflite.dart';

/// Stores verified recitation timing payloads independently of download
/// records, so timing learned while streaming remains available offline.
Future<void> migrationV13(Database db) async {
  await db.execute('''
    CREATE TABLE quran_audio_timing_cache (
      reciter_id TEXT NOT NULL,
      surah INTEGER NOT NULL CHECK (surah BETWEEN 1 AND 114),
      kind TEXT NOT NULL CHECK (kind IN ('ayah', 'word')),
      source_key TEXT NOT NULL,
      payload_json TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      PRIMARY KEY (reciter_id, surah, kind, source_key)
    )
  ''');
}
