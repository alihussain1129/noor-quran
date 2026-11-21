import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/database/app_database.dart';
import 'package:noor/core/sync/word_snapshot_applier.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

QuranWordRow w(int s, int a, int p, [String t = 'x']) =>
    QuranWordRow(surah: s, ayah: a, position: p, text: t, charType: 'word');

void main() {
  sqfliteFfiInit();

  Future<Database> open() async {
    final db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    addTearDown(db.close);
    await db.insert('content_source', {
      'id': 'qf',
      'name': 'Quran Foundation',
      'category': 'quran_text',
    });
    for (final id in ['qf_indopak', 'other']) {
      await db.insert('script_edition', {
        'id': id,
        'source_id': 'qf',
        'script': id,
        'display_name': id,
      });
    }
    await db.insert('quran_ayah', {
      'surah': 1,
      'ayah': 1,
      'text': 'tanzil text',
      'source_id': 'qf',
    });
    return db;
  }

  Future<int> count(Database db, String edition) async =>
      (await db.rawQuery(
            'SELECT COUNT(*) AS c FROM quran_word WHERE edition_id = ?',
            [edition],
          )).first['c']!
          as int;

  test(
    'a valid snapshot installs, marks installed, stays unverified',
    () async {
      final db = await open();
      await applyWordSnapshot(
        db,
        editionId: 'qf_indopak',
        rows: [w(1, 1, 1), w(1, 1, 2), w(1, 2, 1)],
        expectedCount: 3,
      );
      expect(await count(db, 'qf_indopak'), 3);
      final ed = (await db.query(
        'script_edition',
        where: 'id = ?',
        whereArgs: ['qf_indopak'],
      )).first;
      expect(ed['installed'], 1);
      expect(ed['verification_status'], 'unverified');
      await db.close();
    },
  );

  test('a rejected snapshot leaves the previous copy untouched', () async {
    final db = await open();
    await applyWordSnapshot(
      db,
      editionId: 'qf_indopak',
      rows: [w(1, 1, 1, 'old1'), w(1, 1, 2, 'old2')],
      expectedCount: 2,
    );

    await expectLater(
      applyWordSnapshot(
        db,
        editionId: 'qf_indopak',
        rows: [w(1, 1, 1, 'new'), w(1, 1, 1, 'dup')],
        expectedCount: 2,
      ),
      throwsA(isA<SnapshotRejected>()),
    );
    final rows = await db.query(
      'quran_word',
      where: 'edition_id = ?',
      whereArgs: ['qf_indopak'],
      orderBy: 'position',
    );
    expect(rows.map((r) => r['text']), ['old1', 'old2']);
    await db.close();
  });

  test('wrong count, empty text and bad numbers are all reported', () async {
    final db = await open();
    await expectLater(
      applyWordSnapshot(
        db,
        editionId: 'qf_indopak',
        rows: [w(1, 1, 1, ' '), w(0, 1, 2)],
        expectedCount: 3,
      ),
      throwsA(
        isA<SnapshotRejected>().having(
          (e) => e.reasons.length,
          'reasons',
          greaterThanOrEqualTo(3),
        ),
      ),
    );
    expect(await count(db, 'qf_indopak'), 0);
    await db.close();
  });

  test('an unregistered edition is rejected', () async {
    final db = await open();
    await expectLater(
      applyWordSnapshot(
        db,
        editionId: 'nope',
        rows: [w(1, 1, 1)],
        expectedCount: 1,
      ),
      throwsA(isA<SnapshotRejected>()),
    );
    await db.close();
  });

  test(
    'replacing one edition never touches another or the Tanzil text',
    () async {
      final db = await open();
      await applyWordSnapshot(
        db,
        editionId: 'other',
        rows: [w(1, 1, 1, 'keep')],
        expectedCount: 1,
      );
      await applyWordSnapshot(
        db,
        editionId: 'qf_indopak',
        rows: [w(1, 1, 1, 'a')],
        expectedCount: 1,
      );
      await applyWordSnapshot(
        db,
        editionId: 'qf_indopak',
        rows: [w(2, 1, 1, 'b')],
        expectedCount: 1,
      );

      expect(await count(db, 'other'), 1);
      final tanzil = await db.query('quran_ayah');
      expect(tanzil, hasLength(1));
      expect(tanzil.first['text'], 'tanzil text');
      final qf = await db.query(
        'quran_word',
        where: 'edition_id = ?',
        whereArgs: ['qf_indopak'],
      );
      expect(qf.single['text'], 'b');
      await db.close();
    },
  );

  test('the default expected count is the documented 83,665 words', () async {
    final db = await open();
    await expectLater(
      applyWordSnapshot(db, editionId: 'qf_indopak', rows: [w(1, 1, 1)]),
      throwsA(
        isA<SnapshotRejected>().having(
          (e) => e.reasons.first,
          'first reason',
          contains('expected 83665 words'),
        ),
      ),
    );
    await db.close();
  });
}
