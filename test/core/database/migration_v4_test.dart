import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/database/app_database.dart';
import 'package:noor/core/database/app_migrations.dart';
import 'package:noor/core/database/migration.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test(
    'v4 upgrade keeps Quran rows and adds only the bookmark table',
    () async {
      final dir = Directory.systemTemp.createTempSync('noor_v4_');
      final path = p.join(dir.path, 'noor.db');
      addTearDown(() => dir.deleteSync(recursive: true));

      // A database exactly as it was at v3.
      final v3 = await databaseFactoryFfi.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 3,
          onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
          onCreate: (db, v) =>
              applyMigrations(db, appMigrations, from: 0, to: 3),
        ),
      );
      await v3.insert('content_source', {
        'id': 'tanzil',
        'name': 'Tanzil',
        'category': 'quran_text',
      });
      await v3.insert('quran_ayah', {
        'surah': 1,
        'ayah': 1,
        'text': 'x',
        'source_id': 'tanzil',
      });
      final tablesBefore = (await v3.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table'",
      )).map((r) => r['name']! as String).toSet();
      await v3.close();

      final db = await AppDatabase.open(
        factory: databaseFactoryFfi,
        path: path,
        migrations: appMigrations.sublist(0, 4),
      );
      addTearDown(db.close);

      final ayah = await db.query('quran_ayah');
      expect(ayah, hasLength(1));
      expect(ayah.first['text'], 'x');

      final tablesAfter = (await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table'",
      )).map((r) => r['name']! as String).toSet();
      final added = tablesAfter.difference(tablesBefore)
        ..remove('sqlite_sequence');
      expect(added, {'bookmark'});
      expect(tablesBefore.difference(tablesAfter), isEmpty);
      expect(latestVersion(appMigrations), greaterThanOrEqualTo(4));
    },
  );

  test('replacing quran_ayah rows does not touch bookmarks', () async {
    final db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    addTearDown(db.close);
    await db.insert('bookmark', {'surah': 2, 'ayah': 255, 'created_at': 'x'});
    await db.delete('quran_ayah');
    expect(await db.query('bookmark'), hasLength(1));
  });
}
