import 'package:sqflite/sqflite.dart';

/// Stores user-requested Quran recitation downloads and verified verse timings.
///
/// A row represents one reciter's recording of one Surah. This migration
/// does not approve any provider, reciter, recording, or licence.
Future<void> migrationV11(Database db) async {
  await db.execute('''
    CREATE TABLE quran_audio_download (
      reciter_id TEXT NOT NULL,
      surah INTEGER NOT NULL CHECK (surah BETWEEN 1 AND 114),
      reciter_name TEXT NOT NULL,
      source_id TEXT REFERENCES content_source(id) ON DELETE SET NULL,
      source_record_id TEXT,
      source_url TEXT CHECK (
        source_url IS NULL OR source_url LIKE 'https://%'
      ),
      local_path TEXT,
      status TEXT NOT NULL DEFAULT 'queued'
        CHECK (status IN ('queued', 'downloading', 'downloaded', 'failed')),
      expected_bytes INTEGER CHECK (
        expected_bytes IS NULL OR expected_bytes >= 0
      ),
      downloaded_bytes INTEGER NOT NULL DEFAULT 0
        CHECK (downloaded_bytes >= 0),
      duration_ms INTEGER CHECK (
        duration_ms IS NULL OR duration_ms >= 0
      ),
      audio_format TEXT,
      checksum_sha256 TEXT,
      source_updated_at TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      PRIMARY KEY (reciter_id, surah)
    )
  ''');

  await db.execute('''
    CREATE INDEX idx_quran_audio_status
    ON quran_audio_download(status)
  ''');

  await db.execute('''
    CREATE TABLE quran_audio_verse_timing (
      reciter_id TEXT NOT NULL,
      surah INTEGER NOT NULL,
      ayah INTEGER NOT NULL CHECK (ayah >= 1),
      start_ms INTEGER NOT NULL CHECK (start_ms >= 0),
      end_ms INTEGER NOT NULL CHECK (end_ms > start_ms),
      PRIMARY KEY (reciter_id, surah, ayah),
      FOREIGN KEY (reciter_id, surah)
        REFERENCES quran_audio_download(reciter_id, surah)
        ON DELETE CASCADE
    )
  ''');

  await db.execute('''
    CREATE INDEX idx_quran_audio_timing_position
    ON quran_audio_verse_timing(reciter_id, surah, start_ms)
  ''');
}
