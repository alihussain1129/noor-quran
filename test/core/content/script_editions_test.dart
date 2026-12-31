import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/content/registry_seed.dart';
import 'package:noor/core/content/script_editions.dart';
import 'package:noor/core/content/tanzil_constants.dart';
import 'package:noor/core/database/app_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  Future<Database> open() async {
    final db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    addTearDown(db.close);
    await seedContentRegistry(db);
    return db;
  }

  Future<Map<String, Object?>> edition(Database db) async => (await db.query(
    'script_edition',
    where: 'id = ?',
    whereArgs: [tanzilEditionId],
  )).single;

  test(
    'registers Tanzil as an Uthmani edition, not installed without text',
    () async {
      final db = await open();
      await seedScriptEditions(db);
      final e = await edition(db);
      expect(e['script'], 'uthmani');
      expect(e['source_id'], tanzilSourceId);
      expect(e['installed'], 0);
      expect(e['verification_status'], 'unverified');
    },
  );

  test('marked installed only when all ayat are present', () async {
    final db = await open();
    final batch = db.batch();
    for (var i = 0; i < tanzilExpectedVerses; i++) {
      batch.insert('quran_ayah', {
        'surah': 1 + i ~/ 1000,
        'ayah': 1 + i % 1000,
        'text': 'x',
        'source_id': tanzilSourceId,
      });
    }
    await batch.commit(noResult: true);
    await seedScriptEditions(db);
    expect((await edition(db))['installed'], 1);
  });

  test('re-running is safe and keeps a later verification status', () async {
    final db = await open();
    await seedScriptEditions(db);
    await db.update(
      'script_edition',
      {'verification_status': 'verified'},
      where: 'id = ?',
      whereArgs: [tanzilEditionId],
    );
    await seedScriptEditions(db);
    expect((await edition(db))['verification_status'], 'verified');
    expect(await db.query('script_edition'), hasLength(2));
    final indopak = await db.query(
      'script_edition',
      where: 'id = ?',
      whereArgs: [qfIndopakEditionId],
    );
    expect(indopak.single['script'], 'indopak_nastaleeq');
    expect(indopak.single['installed'], 0);
  });
}
