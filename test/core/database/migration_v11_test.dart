import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/database/app_database.dart';
import 'package:noor/core/database/app_migrations.dart';
import 'package:noor/core/database/migration.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  final factory = databaseFactoryFfi;

  test('v11 creates audio download and verse timing tables', () async {
    final db = await AppDatabase.open(
      factory: factory,
      path: inMemoryDatabasePath,
    );

    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    );
    final names = tables.map((row) => row['name']).toSet();

    expect(names, contains('quran_audio_download'));
    expect(names, contains('quran_audio_verse_timing'));
    expect(await db.getVersion(), latestVersion(appMigrations));

    await db.close();
  });

  test('v11 preserves existing data and supports timing cleanup', () async {
    final dir = Directory.systemTemp.createTempSync('noor_mig11');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/test.db';

    final beforeV11 = appMigrations.where((m) => m.version <= 10).toList();

    var db = await AppDatabase.open(
      factory: factory,
      path: path,
      migrations: beforeV11,
    );

    await db.execute('CREATE TABLE user_sentinel (value TEXT NOT NULL)');
    await db.insert('user_sentinel', {'value': 'preserve-me'});
    await db.close();

    db = await AppDatabase.open(
      factory: factory,
      path: path,
      migrations: appMigrations,
    );

    final now = DateTime.utc(2026, 11, 29).toIso8601String();

    await db.insert('quran_audio_download', {
      'reciter_id': 'test-reciter',
      'surah': 1,
      'reciter_name': 'Test Reciter',
      'status': 'downloaded',
      'source_url': 'https://example.invalid/audio.mp3',
      'local_path': '/private/noor/quran_audio/test.mp3',
      'expected_bytes': 1000,
      'downloaded_bytes': 1000,
      'duration_ms': 60000,
      'audio_format': 'mp3',
      'created_at': now,
      'updated_at': now,
    });

    await db.insert('quran_audio_verse_timing', {
      'reciter_id': 'test-reciter',
      'surah': 1,
      'ayah': 1,
      'start_ms': 0,
      'end_ms': 5000,
    });

    expect(await db.query('quran_audio_download'), hasLength(1));
    expect(await db.query('quran_audio_verse_timing'), hasLength(1));

    await db.delete(
      'quran_audio_download',
      where: 'reciter_id = ? AND surah = ?',
      whereArgs: ['test-reciter', 1],
    );

    expect(await db.query('quran_audio_verse_timing'), isEmpty);

    final sentinel = await db.query('user_sentinel');
    expect(sentinel.single['value'], 'preserve-me');
    expect(await db.getVersion(), latestVersion(appMigrations));

    await db.close();
  });

  test('v11 rejects invalid Surah numbers and non-HTTPS sources', () async {
    final db = await AppDatabase.open(
      factory: factory,
      path: inMemoryDatabasePath,
    );
    final now = DateTime.utc(2026, 11, 29).toIso8601String();

    Future<void> insertAudio({required int surah, String? sourceUrl}) {
      return db.insert('quran_audio_download', {
        'reciter_id': 'test-reciter-$surah',
        'surah': surah,
        'reciter_name': 'Test Reciter',
        'source_url': sourceUrl,
        'created_at': now,
        'updated_at': now,
      });
    }

    await expectLater(
      insertAudio(surah: 115),
      throwsA(isA<DatabaseException>()),
    );

    await expectLater(
      insertAudio(surah: 1, sourceUrl: 'http://example.invalid/audio.mp3'),
      throwsA(isA<DatabaseException>()),
    );

    await db.close();
  });
}
