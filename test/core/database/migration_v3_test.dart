import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/database/app_database.dart';
import 'package:noor/core/database/app_migrations.dart';
import 'package:noor/core/database/migration.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test('v3 upgrade keeps existing Quran rows and adds new tables', () async {
    final dir = Directory.systemTemp.createTempSync('noor_v3_');
    final path = p.join(dir.path, 'noor.db');
    addTearDown(() => dir.deleteSync(recursive: true));

    // Build a database exactly as it was at v2.
    final v2 = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 2,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, v) => applyMigrations(db, appMigrations, from: 0, to: 2),
      ),
    );
    await v2.insert('content_source', {
      'id': 'tanzil',
      'name': 'Tanzil',
      'category': 'quran_text',
    });
    await v2.insert('quran_ayah', {
      'surah': 1,
      'ayah': 1,
      'text': 'x',
      'source_id': 'tanzil',
    });
    await v2.close();

    // Reopen with the real migration list: upgrades 2 -> 3.
    final db = await AppDatabase.open(factory: databaseFactoryFfi, path: path);
    addTearDown(db.close);

    final ayah = await db.query('quran_ayah');
    expect(ayah, hasLength(1));
    expect(ayah.first['text'], 'x');

    final tables = (await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table'",
    )).map((r) => r['name']).toSet();
    expect(
      tables,
      containsAll([
        'script_edition',
        'quran_word',
        'sync_state',
        'sync_resource',
      ]),
    );
    expect(latestVersion(appMigrations), greaterThanOrEqualTo(3));
  });

  test(
    'quran_word rejects an unknown edition (foreign keys enforced)',
    () async {
      final db = await AppDatabase.open(
        factory: databaseFactoryFfi,
        path: inMemoryDatabasePath,
      );
      addTearDown(db.close);
      expect(
        () => db.insert('quran_word', {
          'edition_id': 'missing',
          'surah': 1,
          'ayah': 1,
          'position': 1,
          'text': 'x',
          'char_type': 'word',
        }),
        throwsA(isA<DatabaseException>()),
      );
    },
  );
}
