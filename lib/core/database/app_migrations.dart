import 'package:sqflite/sqflite.dart';

import 'migration.dart';
import 'migration_v3.dart';
import 'migration_v4.dart';
import 'migration_v5.dart';
import 'migration_v6.dart';
import 'migration_v7.dart';
import 'migration_v8.dart';
import 'migration_v9.dart';
import 'migration_v10.dart';
import 'migration_v11.dart';
import 'migration_v12.dart';
import 'migration_v13.dart';

Future<void> _v1(Database db) async {
  // Where a piece of content comes from.
  await db.execute('''
    CREATE TABLE content_source (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      owner TEXT,
      url TEXT,
      category TEXT NOT NULL,
      notes TEXT
    )
  ''');

  // Licence record per source. NULL permission = unknown (never assume).
  await db.execute('''
    CREATE TABLE content_licence (
      id TEXT PRIMARY KEY,
      source_id TEXT NOT NULL
        REFERENCES content_source(id) ON DELETE CASCADE,
      licence_name TEXT,
      licence_url TEXT,
      attribution TEXT,
      redistribution_allowed INTEGER,
      offline_storage_allowed INTEGER,
      update_policy TEXT,
      verification_status TEXT NOT NULL DEFAULT 'unverified',
      verified_on TEXT,
      notes TEXT
    )
  ''');
  await db.execute(
    'CREATE INDEX idx_licence_source ON content_licence(source_id)',
  );

  // Installed/available copies of a resource.
  await db.execute('''
    CREATE TABLE content_version (
      id TEXT PRIMARY KEY,
      source_id TEXT NOT NULL REFERENCES content_source(id),
      resource_kind TEXT NOT NULL,
      language TEXT,
      version TEXT,
      retrieved_on TEXT,
      checksum_sha256 TEXT,
      installed INTEGER NOT NULL DEFAULT 0
    )
  ''');
  await db.execute(
    'CREATE INDEX idx_version_source ON content_version(source_id)',
  );
}

Future<void> _v2(Database db) async {
  // The Quran text, one row per verse. Source is always a registry source.
  await db.execute('''
    CREATE TABLE quran_ayah (
      surah INTEGER NOT NULL,
      ayah INTEGER NOT NULL,
      text TEXT NOT NULL,
      source_id TEXT NOT NULL REFERENCES content_source(id),
      PRIMARY KEY (surah, ayah)
    )
  ''');
  await db.execute('CREATE INDEX idx_ayah_source ON quran_ayah(source_id)');
}

/// Append new Migration(n, ...) entries here. Never edit an old one.
final List<Migration> appMigrations = [
  const Migration(1, _v1),
  const Migration(2, _v2),
  const Migration(3, migrationV3),
  const Migration(4, migrationV4),
  const Migration(5, migrationV5),
  const Migration(6, migrationV6),
  const Migration(7, migrationV7),
  const Migration(8, migrationV8),
  const Migration(9, migrationV9),
  const Migration(10, migrationV10),
  const Migration(11, migrationV11),
  const Migration(12, migrationV12),
  const Migration(13, migrationV13),
];
