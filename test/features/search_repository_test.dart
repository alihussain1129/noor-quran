import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/content/quran_installer.dart';
import 'package:noor/core/database/app_database.dart';
import 'package:noor/features/quran/data/search_repository.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَـٰلَمِينَ
const _fatiha2 =
    '\u0671\u0644\u0652\u062D\u064E\u0645\u0652\u062F\u064F \u0644\u0650\u0644\u0651\u064E\u0647\u0650 '
    '\u0631\u064E\u0628\u0651\u0650 \u0671\u0644\u0652\u0639\u064E\u0640\u0670\u0644\u064E\u0645\u0650\u064A\u0646\u064E';
// قُلْ هُوَ ٱللَّهُ أَحَدٌ
const _ikhlas1 =
    '\u0642\u064F\u0644\u0652 \u0647\u064F\u0648\u064E \u0671\u0644\u0644\u0651\u064E\u0647\u064F '
    '\u0623\u064E\u062D\u064E\u062F\u064C';

Future<Database> _db() async {
  sqfliteFfiInit();
  final db = await AppDatabase.open(
    factory: databaseFactoryFfi,
    path: inMemoryDatabasePath,
  );
  addTearDown(db.close);
  await db.insert('content_source', {
    'id': 'tanzil',
    'name': 'Tanzil',
    'category': 'quran_text',
  });
  return db;
}

Future<void> _ayah(Database db, int s, int a, String t) async {
  await db.insert('quran_ayah', {
    'surah': s,
    'ayah': a,
    'text': t,
    'source_id': 'tanzil',
  });
}

Future<List<String>> _find(SearchRepository r, String q) async =>
    (await r.search(q)).hits.map((h) => '${h.surah}:${h.ayah}').toList();

void main() {
  group('search repository (small fixture)', () {
    late Database db;
    late SearchRepository repo;

    setUp(() async {
      db = await _db();
      await _ayah(db, 1, 2, _fatiha2);
      await _ayah(db, 112, 1, _ikhlas1);
      repo = SearchRepository(db);
      await repo.ensureIndex();
    });

    test(
      'matches without diacritics and with either spelling of العالمين',
      () async {
        expect(
          await _find(
            repo,
            '\u0627\u0644\u062D\u0645\u062F \u0644\u0644\u0647',
          ),
          ['1:2'],
        );
        expect(
          await _find(repo, '\u0627\u0644\u0639\u0627\u0644\u0645\u064A\u0646'),
          ['1:2'],
        );
        expect(
          await _find(repo, '\u0627\u0644\u0639\u0644\u0645\u064A\u0646'),
          ['1:2'],
        );
      },
    );

    test('folds alef forms and requires every word', () async {
      expect(
        await _find(
          repo,
          '\u0642\u0644 \u0647\u0648 \u0627\u0644\u0644\u0647 \u0627\u062D\u062F',
        ),
        ['112:1'],
      );
      expect(await _find(repo, '\u0627\u0644\u0644\u0647'), ['112:1']);
      expect(
        await _find(repo, '\u0627\u0644\u062D\u0645\u062F \u0642\u0644'),
        isEmpty,
      );
    });

    test('returns the original text, and never modifies it', () async {
      final before = await db.query('quran_ayah', orderBy: 'surah, ayah');
      final hit = (await repo.search('\u0627\u0644\u062D\u0645\u062F'))
          .hits
          .single;
      expect(hit.text, _fatiha2);
      await repo.rebuild();
      expect(await db.query('quran_ayah', orderBy: 'surah, ayah'), before);
    });

    test('reference search', () async {
      expect(await _find(repo, '1:2'), ['1:2']);
      expect(await _find(repo, '1:99'), isEmpty);
      expect(await _find(repo, '115:1'), isEmpty);
    });

    test('wildcard characters are literal', () async {
      expect(await _find(repo, '%'), isEmpty);
      expect(await _find(repo, '_'), isEmpty);
    });

    test('a damaged index is rebuilt', () async {
      await db.delete('quran_search', where: 'surah = 1');
      expect(await _find(repo, '\u0627\u0644\u062D\u0645\u062F'), isEmpty);
      await repo.ensureIndex();
      expect(await _find(repo, '\u0627\u0644\u062D\u0645\u062F'), ['1:2']);
    });

    test('a stale normalization version is rebuilt', () async {
      await db.update('search_meta', {'value': '0'});
      await db.update('quran_search', {'norm_plain': 'x', 'norm_alef': 'x'});
      await repo.ensureIndex();
      expect(await _find(repo, '\u0627\u0644\u062D\u0645\u062F'), ['1:2']);
    });
  });

  test('no index is built while the Quran is not installed', () async {
    final db = await _db();
    final repo = SearchRepository(db);
    await repo.ensureIndex();
    expect(await db.query('quran_search'), isEmpty);
    expect((await repo.search('\u0627\u0644\u0644\u0647')).hits, isEmpty);
  });

  test('real Tanzil text: every ayah is indexed and findable', () async {
    final rows = parseTanzilText(
      File('assets/quran/quran-uthmani.txt').readAsStringSync(),
    );
    final db = await _db();
    final batch = db.batch();
    for (final r in rows) {
      batch.insert('quran_ayah', {
        'surah': r.surah,
        'ayah': r.ayah,
        'text': r.text,
        'source_id': 'tanzil',
      });
    }
    await batch.commit(noResult: true);

    final repo = SearchRepository(db);
    await repo.ensureIndex();

    expect(
      Sqflite.firstIntValue(
        await db.rawQuery('SELECT COUNT(*) FROM quran_search'),
      ),
      6236,
    );
    expect(
      Sqflite.firstIntValue(
        await db.rawQuery(
          "SELECT COUNT(*) FROM quran_search WHERE norm_plain = ''",
        ),
      ),
      0,
    );

    expect(
      await _find(
        repo,
        '\u0627\u0644\u062D\u0645\u062F \u0644\u0644\u0647 \u0631\u0628 \u0627\u0644\u0639\u0627\u0644\u0645\u064A\u0646',
      ),
      contains('1:2'),
    );
    expect(
      await _find(repo, '\u0627\u064A\u0627\u0643 \u0646\u0639\u0628\u062F'),
      contains('1:5'),
    );
    expect(
      await _find(
        repo,
        '\u0642\u0644 \u0647\u0648 \u0627\u0644\u0644\u0647 \u0627\u062D\u062F',
      ),
      contains('112:1'),
    );

    final madda = await repo.search(
      '\u0622\u0645\u0646\u0648\u0627',
      limit: 1000,
    );
    final spelled = await repo.search(
      '\u0621\u0627\u0645\u0646\u0648\u0627',
      limit: 1000,
    );
    expect(madda.hits.length, greaterThan(50));
    expect(madda.hits.length, spelled.hits.length);

    final stored = await db.query(
      'quran_ayah',
      columns: ['text'],
      where: 'surah = 1 AND ayah = 2',
    );
    expect(
      stored.single['text'],
      rows.firstWhere((r) => r.surah == 1 && r.ayah == 2).text,
    );
  });
}
