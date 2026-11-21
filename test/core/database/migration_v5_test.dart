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
    'v5 upgrade keeps Quran rows and bookmarks and adds only search tables',
    () async {
      final dir = Directory.systemTemp.createTempSync('noor_v5_');
      final path = p.join(dir.path, 'noor.db');
      addTearDown(() => dir.deleteSync(recursive: true));

      final v4 = await databaseFactoryFfi.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 4,
          onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
          onCreate: (db, v) =>
              applyMigrations(db, appMigrations, from: 0, to: 4),
        ),
      );
      await v4.insert('content_source', {
        'id': 'tanzil',
        'name': 'Tanzil',
        'category': 'quran_text',
      });
      await v4.insert('quran_ayah', {
        'surah': 1,
        'ayah': 1,
        'text': 'x',
        'source_id': 'tanzil',
      });
      await v4.insert('bookmark', {'surah': 2, 'ayah': 255, 'created_at': 'x'});
      final before = (await v4.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table'",
      )).map((r) => r['name']! as String).toSet();
      await v4.close();

      final db = await AppDatabase.open(
        factory: databaseFactoryFfi,
        path: path,
        migrations: appMigrations.where((m) => m.version <= 5).toList(),
      );
      addTearDown(db.close);

      expect((await db.query('quran_ayah')).single['text'], 'x');
      expect(await db.query('bookmark'), hasLength(1));

      final after = (await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table'",
      )).map((r) => r['name']! as String).toSet();
      expect(after.difference(before), {'quran_search', 'search_meta'});
      expect(before.difference(after), isEmpty);
      expect(latestVersion(appMigrations), greaterThanOrEqualTo(5));
    },
  );
}
