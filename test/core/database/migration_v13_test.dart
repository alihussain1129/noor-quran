import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/database/app_database.dart';
import 'package:noor/core/database/app_migrations.dart';
import 'package:noor/core/database/migration.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test('v13 caches timing independently from audio download records', () async {
    final db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );

    expect(await db.getVersion(), latestVersion(appMigrations));
    await db.insert('quran_audio_timing_cache', {
      'reciter_id': 'mp3quran:123',
      'surah': 1,
      'kind': 'ayah',
      'source_key': '',
      'payload_json': '[{"ayah":1,"start_time":0,"end_time":5000}]',
      'updated_at': DateTime.utc(2026, 12, 31).toIso8601String(),
    });

    final rows = await db.query(
      'quran_audio_timing_cache',
      where: 'reciter_id = ? AND surah = ? AND kind = ?',
      whereArgs: ['mp3quran:123', 1, 'ayah'],
    );
    expect(rows, hasLength(1));
    expect(rows.single['payload_json'], contains('"end_time":5000'));

    await db.close();
  });
}
