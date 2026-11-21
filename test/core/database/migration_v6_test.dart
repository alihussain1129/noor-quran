import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/database/app_database.dart';
import 'package:noor/core/database/app_migrations.dart';
import 'package:noor/core/database/migration.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _v6Tables = {
  'translation_pack',
  'translation_text',
  'tafseer_pack',
  'tafseer_entry',
};

Future<Set<String>> _tables(Database db) async =>
    (await db.rawQuery("SELECT name FROM sqlite_master WHERE type='table'"))
        .map((r) => r['name']! as String)
        .toSet();

Future<Database> _fresh() =>
    AppDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);

// All fixture text below is fake on purpose: tests never contain invented
// religious content.
Future<void> _source(Database db, String id) => db.insert('content_source', {
  'id': id,
  'name': 'Test source $id',
  'category': 'translation',
});

Future<void> _translationPack(Database db, String id, String source) =>
    db.insert('translation_pack', {
      'id': id,
      'content_source_id': source,
      'language': 'ur',
      'direction': 'rtl',
      'title': 'Test title',
      'translator': 'Test translator',
      'checksum_sha256': 'abc',
      'installed_on': '2026-11-21',
    });

void main() {
  sqfliteFfiInit();

  test(
    'v6 upgrade keeps Quran rows and bookmarks, adds only pack tables',
    () async {
      final dir = Directory.systemTemp.createTempSync('noor_v6_');
      final path = p.join(dir.path, 'noor.db');
      addTearDown(() => dir.deleteSync(recursive: true));

      final v5 = await databaseFactoryFfi.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 5,
          onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
          onCreate: (db, v) =>
              applyMigrations(db, appMigrations, from: 0, to: 5),
        ),
      );
      await v5.insert('content_source', {
        'id': 'tanzil',
        'name': 'Tanzil',
        'category': 'quran_text',
      });
      await v5.insert('quran_ayah', {
        'surah': 1,
        'ayah': 1,
        'text': 'x',
        'source_id': 'tanzil',
      });
      await v5.insert('bookmark', {'surah': 2, 'ayah': 255, 'created_at': 'x'});
      final before = await _tables(v5);
      await v5.close();

      final db = await AppDatabase.open(
        factory: databaseFactoryFfi,
        path: path,
        migrations: appMigrations.where((m) => m.version <= 6).toList(),
      );
      addTearDown(db.close);

      expect(await db.getVersion(), 6);
      expect((await db.query('quran_ayah')).single['text'], 'x');
      expect(await db.query('bookmark'), hasLength(1));
      final after = await _tables(db);
      expect(after.difference(before), _v6Tables);
      expect(before.difference(after), isEmpty);
    },
  );

  test('a pack must reference an existing registry source', () async {
    final db = await _fresh();
    addTearDown(db.close);
    expect(
      () => _translationPack(db, 'p1', 'missing_source'),
      throwsA(isA<DatabaseException>()),
    );
  });

  test('removing a pack deletes only its own texts, never the Quran', () async {
    final db = await _fresh();
    addTearDown(db.close);
    await _source(db, 'tanzil');
    await db.insert('quran_ayah', {
      'surah': 1,
      'ayah': 1,
      'text': 'x',
      'source_id': 'tanzil',
    });
    await _source(db, 's1');
    await _source(db, 's2');
    await _translationPack(db, 'p1', 's1');
    await _translationPack(db, 'p2', 's2');
    for (final pack in ['p1', 'p2']) {
      await db.insert('translation_text', {
        'pack_id': pack,
        'surah': 1,
        'ayah': 1,
        'text': 'TEST-$pack',
      });
    }

    await db.delete('translation_pack', where: 'id = ?', whereArgs: ['p1']);

    final left = await db.query('translation_text');
    expect(left.single['pack_id'], 'p2');
    expect(await db.query('quran_ayah'), hasLength(1));
  });

  test('constraints reject bad directions, surahs and ranges', () async {
    final db = await _fresh();
    addTearDown(db.close);
    await _source(db, 's1');
    await _translationPack(db, 'p1', 's1');

    expect(
      () => db.insert('translation_pack', {
        'id': 'bad',
        'content_source_id': 's1',
        'language': 'ur',
        'direction': 'up',
        'title': 't',
        'translator': 't',
        'checksum_sha256': 'x',
        'installed_on': 'x',
      }),
      throwsA(isA<DatabaseException>()),
    );
    expect(
      () => db.insert('translation_text', {
        'pack_id': 'p1',
        'surah': 0,
        'ayah': 1,
        'text': 'TEST',
      }),
      throwsA(isA<DatabaseException>()),
    );

    await db.insert('tafseer_pack', {
      'id': 't1',
      'content_source_id': 's1',
      'language': 'ur',
      'direction': 'rtl',
      'title': 'Test tafseer',
      'author': 'Test author',
      'text_format': 'plain',
      'checksum_sha256': 'x',
      'installed_on': 'x',
    });
    expect(
      () => db.insert('tafseer_entry', {
        'pack_id': 't1',
        'surah': 2,
        'ayah_start': 5,
        'ayah_end': 3,
        'body': 'TEST',
      }),
      throwsA(isA<DatabaseException>()),
    );
  });

  test(
    'a tafseer entry covering a range is found for each ayah in it',
    () async {
      final db = await _fresh();
      addTearDown(db.close);
      await _source(db, 's1');
      await db.insert('tafseer_pack', {
        'id': 't1',
        'content_source_id': 's1',
        'language': 'ur',
        'direction': 'rtl',
        'title': 'Test tafseer',
        'author': 'Test author',
        'text_format': 'plain',
        'checksum_sha256': 'x',
        'installed_on': 'x',
      });
      await db.insert('tafseer_entry', {
        'pack_id': 't1',
        'surah': 2,
        'ayah_start': 1,
        'ayah_end': 5,
        'body': 'TEST-RANGE',
      });

      Future<int> hits(int ayah) async => (await db.query(
        'tafseer_entry',
        where:
            'pack_id = ? AND surah = ? AND ayah_start <= ? AND ayah_end >= ?',
        whereArgs: ['t1', 2, ayah, ayah],
      )).length;

      expect(await hits(1), 1);
      expect(await hits(3), 1);
      expect(await hits(5), 1);
      expect(await hits(6), 0);
    },
  );
}
