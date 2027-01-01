import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/content/registry_seed.dart';
import 'package:noor/core/database/app_database.dart';
import 'package:noor/core/database/app_migrations.dart';
import 'package:noor/core/database/migration.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  final factory = databaseFactoryFfi;

  test('fresh database has all v1 tables', () async {
    final db = await AppDatabase.open(
      factory: factory,
      path: inMemoryDatabasePath,
    );
    final rows = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table'",
    );
    final names = rows.map((r) => r['name']).toSet();
    expect(
      names,
      containsAll([
        'content_source',
        'content_licence',
        'content_version',
        'quran_ayah',
        'quran_ayah_edition',
      ]),
    );
    expect(await db.getVersion(), latestVersion(appMigrations));
    await db.close();
  });

  test('upgrade applies new migration and keeps existing data', () async {
    final dir = Directory.systemTemp.createTempSync('noor_mig');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/test.db';

    var db = await AppDatabase.open(
      factory: factory,
      path: path,
      migrations: appMigrations,
    );
    await seedContentRegistry(db);
    final originalSourceCount = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM content_source',
    );
    await db.close();

    final next = latestVersion(appMigrations) + 1;
    final v2 = [
      ...appMigrations,
      Migration(next, (db) async {
        await db.execute('ALTER TABLE content_source ADD COLUMN extra TEXT');
      }),
    ];
    db = await AppDatabase.open(factory: factory, path: path, migrations: v2);

    expect(await db.getVersion(), next);
    final cols = await db.rawQuery('PRAGMA table_info(content_source)');
    expect(cols.map((c) => c['name']), contains('extra'));
    final count = await db.rawQuery('SELECT COUNT(*) AS c FROM content_source');
    expect(count.first['c'], originalSourceCount.first['c']);
    await db.close();
  });

  test('foreign keys are enforced', () async {
    final db = await AppDatabase.open(
      factory: factory,
      path: inMemoryDatabasePath,
    );
    expect(
      () => db.insert('content_licence', {
        'id': 'orphan',
        'source_id': 'does_not_exist',
      }),
      throwsA(isA<DatabaseException>()),
    );
    await db.close();
  });
}
