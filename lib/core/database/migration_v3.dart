import 'package:sqflite/sqflite.dart';

/// Additive only: new tables for script editions and Content Sync state.
/// quran_ayah (the Tanzil text) is not touched.
Future<void> migrationV3(Database db) async {
  // One row per installed script edition (e.g. Tanzil Uthmani, QF IndoPak).
  await db.execute('''
    CREATE TABLE script_edition (
      id TEXT PRIMARY KEY,
      source_id TEXT NOT NULL REFERENCES content_source(id),
      script TEXT NOT NULL,
      display_name TEXT NOT NULL,
      font_family TEXT,
      numbering TEXT,
      installed INTEGER NOT NULL DEFAULT 0,
      verification_status TEXT NOT NULL DEFAULT 'unverified'
    )
  ''');

  // Word-level text keyed by edition, never by array or line position.
  await db.execute('''
    CREATE TABLE quran_word (
      edition_id TEXT NOT NULL REFERENCES script_edition(id),
      surah INTEGER NOT NULL,
      ayah INTEGER NOT NULL,
      position INTEGER NOT NULL,
      text TEXT NOT NULL,
      char_type TEXT NOT NULL,
      PRIMARY KEY (edition_id, surah, ayah, position)
    ) WITHOUT ROWID
  ''');

  // One row per environment: prelive and production never share state.
  // Checkpoint only. Never store client secrets or access tokens here.
  await db.execute('''
    CREATE TABLE sync_state (
      environment TEXT PRIMARY KEY,
      resource_filter TEXT NOT NULL,
      sync_token TEXT,
      last_attempt_at TEXT,
      last_success_at TEXT,
      last_error TEXT
    )
  ''');

  await db.execute('''
    CREATE TABLE sync_resource (
      environment TEXT NOT NULL REFERENCES sync_state(environment),
      resource_group TEXT NOT NULL,
      resource_id TEXT NOT NULL,
      record_count INTEGER,
      snapshot_applied_at TEXT,
      last_mutation_sequence INTEGER,
      PRIMARY KEY (environment, resource_group, resource_id)
    )
  ''');
}
