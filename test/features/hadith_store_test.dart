import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/hadith/data/hadith_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Synthetic test words only. These are not hadith.
const _abu = '\u0623\u064E\u0628\u064F\u0648'; // with hamza and marks
const _ila = '\u0625\u0650\u0644\u064E\u0649';
const _hamd = '\u0671\u0644\u0652\u062D\u064E\u0645\u0652\u062F\u064F';

Future<String> _build(
  Directory dir, {
  required bool confirmed,
  bool englishEnabled = false,
}) async {
  final path =
      '${dir.path}/h_${confirmed ? 'on' : 'off'}_${englishEnabled ? 'en' : 'noen'}.db';
  final db = await databaseFactoryFfi.openDatabase(path);
  await db.execute(
    'CREATE TABLE hadith(id TEXT PRIMARY KEY, sort REAL NOT NULL, book INTEGER, '
    'hno INTEGER, book_source TEXT, ar TEXT NOT NULL, ar_search TEXT NOT NULL, ur TEXT, en TEXT, '
    'chapter_title TEXT, narrator TEXT, grade TEXT, grade_source TEXT, canonical_url TEXT)',
  );
  await db.execute(
    'CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT NOT NULL)',
  );
  final rows = <List<Object?>>[
    ['1', 1.0, 1, 1, 'reference', _abu],
    ['2', 2.0, 1, 2, 'reference', _ila],
    ['3', 3.0, 2, 1, 'reference', _hamd],
    ['299', 299.0, 6, null, 'range', _abu],
    ['402.2', 402.2, 8, 54, 'reference', _hamd],
    ['521', 521.0, null, null, null, _ila],
    ['1000', 1000.0, 9, 3, 'reference', _hamd],
  ];
  for (final r in rows) {
    await db.insert('hadith', {
      'id': r[0],
      'sort': r[1],
      'book': r[2],
      'hno': r[3],
      'book_source': r[4],
      'ar': r[5],
      'ar_search': normalizeArabicForSearch(r[5] as String),
      'en': 'english-test-${r[0]}',
    });
  }
  await db.execute(
    'UPDATE hadith SET chapter_title=?, narrator=?, grade=?, grade_source=?, canonical_url=? WHERE id=?',
    [
      'Synthetic chapter',
      'Synthetic narrator',
      'Sahih',
      'Synthetic source',
      'https://example.invalid/hadith/1',
      '1',
    ],
  );
  await db.insert('meta', {'key': 'collection', 'value': 'Test collection'});
  await db.insert('meta', {'key': 'imported', 'value': '${rows.length}'});
  await db.insert('meta', {
    'key': 'termsConfirmed',
    'value': confirmed ? 'true' : 'false',
  });
  if (englishEnabled) {
    await db.insert('meta', {'key': 'en_enabled', 'value': 'true'});
  }
  await db.close();
  return path;
}

void main() {
  sqfliteFfiInit();
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('noor_hs_'));
  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  group('search normalization', () {
    test('removes marks and folds hamza forms', () {
      expect(normalizeArabicForSearch(_abu), '\u0627\u0628\u0648');
      expect(normalizeArabicForSearch(_ila), '\u0627\u0644\u064A');
      expect(normalizeArabicForSearch(_hamd), '\u0627\u0644\u062D\u0645\u062F');
    });

    test('removes tatweel and direction marks, collapses spaces', () {
      expect(
        normalizeArabicForSearch('\u0643\u0640\u062A\u200F\u0627\u0628'),
        '\u0643\u062A\u0627\u0628',
      );
      expect(
        normalizeArabicForSearch('\u0627   \u200F \u0628'),
        '\u0627 \u0628',
      );
    });

    test('empty input stays empty', () {
      expect(normalizeArabicForSearch(''), '');
      expect(normalizeArabicForSearch('\u064E\u064F'), '');
    });
  });

  group('opening', () {
    test('a missing file gives null', () async {
      expect(
        await HadithStore.open(
          '${dir.path}/none.db',
          factory: databaseFactoryFfi,
        ),
        isNull,
      );
    });

    test('a database without the hadith tables gives null', () async {
      final path = '${dir.path}/other.db';
      final db = await databaseFactoryFfi.openDatabase(path);
      await db.execute('CREATE TABLE x(a INTEGER)');
      await db.close();
      expect(await HadithStore.open(path, factory: databaseFactoryFfi), isNull);
    });
  });

  group('terms not confirmed', () {
    test('every query returns nothing', () async {
      final s = (await HadithStore.open(
        await _build(dir, confirmed: false),
        factory: databaseFactoryFfi,
      ))!;
      expect(s.termsConfirmed, isFalse);
      expect(s.collection, 'Test collection');
      expect(await s.count(), 0);
      expect(await s.books(), isEmpty);
      expect(await s.unplacedCount(), 0);
      expect(await s.page(), isEmpty);
      expect(await s.search(_abu), isEmpty);
      expect(await s.byId('1'), isNull);
      await s.close();
    });
  });

  group('terms confirmed', () {
    late HadithStore s;
    setUp(() async {
      s = (await HadithStore.open(
        await _build(dir, confirmed: true),
        factory: databaseFactoryFfi,
      ))!;
    });
    tearDown(() => s.close());

    test(
      'English is returned only when the source manifest enables it',
      () async {
        expect(s.hasEnglish, isFalse);
        expect(await s.englishFor('1'), isNull);
        final enabled = (await HadithStore.open(
          await _build(dir, confirmed: true, englishEnabled: true),
          factory: databaseFactoryFfi,
        ))!;
        expect(enabled.hasEnglish, isTrue);
        expect(await enabled.englishFor('1'), 'english-test-1');
        expect((await enabled.search('english-test-1')).map((r) => r.id), [
          '1',
        ]);
        await enabled.close();
        final missingColumnPath = '${dir.path}/missing-en-column.db';
        final missingDb = await databaseFactoryFfi.openDatabase(
          missingColumnPath,
        );
        await missingDb.execute(
          'CREATE TABLE hadith(id TEXT PRIMARY KEY, sort REAL NOT NULL, book INTEGER, '
          'hno INTEGER, book_source TEXT, ar TEXT NOT NULL, ar_search TEXT NOT NULL)',
        );
        await missingDb.execute(
          'CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT NOT NULL)',
        );
        await missingDb.insert('meta', {
          'key': 'termsConfirmed',
          'value': 'true',
        });
        await missingDb.insert('meta', {'key': 'en_enabled', 'value': 'true'});
        await missingDb.close();
        final missingColumn = (await HadithStore.open(
          missingColumnPath,
          factory: databaseFactoryFfi,
        ))!;
        expect(missingColumn.hasEnglish, isFalse);
        expect(await missingColumn.englishFor('1'), isNull);
        await missingColumn.close();
      },
    );

    test('counts and books', () async {
      expect(s.termsConfirmed, isTrue);
      expect(s.importedCount, 7);
      expect(await s.count(), 7);
      expect(await s.unplacedCount(), 1);
      final b = await s.books();
      expect(b.map((e) => e.book), [1, 2, 6, 8, 9]);
      expect(b.map((e) => e.count), [2, 1, 1, 1, 1]);
    });

    test('order follows the source number, not the text of the id', () async {
      final all = await s.page(limit: 100);
      expect(all.map((r) => r.id), [
        '1',
        '2',
        '3',
        '299',
        '402.2',
        '521',
        '1000',
      ]);
    });

    test('paging, book filter and unplaced', () async {
      expect((await s.page(limit: 3, offset: 2)).map((r) => r.id), [
        '3',
        '299',
        '402.2',
      ]);
      expect((await s.page(book: 1)).map((r) => r.id), ['1', '2']);
      expect((await s.page(unplaced: true)).map((r) => r.id), ['521']);
    });

    test('derived and missing placement are visible', () async {
      final r299 = (await s.byId('299'))!;
      expect(r299.book, 6);
      expect(r299.hno, isNull);
      expect(r299.bookSource, 'range');
      final r521 = (await s.byId('521'))!;
      expect(r521.book, isNull);
      expect(r521.bookSource, isNull);
      expect((await s.byId('402.2'))!.hno, 54);
    });

    test(
      'source-supplied chapter, narrator, grade and link are retained',
      () async {
        final row = (await s.byId('1'))!;
        expect(row.chapterTitle, 'Synthetic chapter');
        expect(row.narrator, 'Synthetic narrator');
        expect(row.grade, 'Sahih');
        expect(row.gradeSource, 'Synthetic source');
        expect(row.canonicalUrl, 'https://example.invalid/hadith/1');
      },
    );

    test('the stored Arabic is returned exactly as stored', () async {
      expect((await s.byId('1'))!.ar, _abu);
      expect((await s.byId('3'))!.ar, _hamd);
      expect(await s.byId('nope'), isNull);
    });

    test('search ignores marks and hamza forms', () async {
      expect((await s.search('\u0627\u0628\u0648')).map((r) => r.id), [
        '1',
        '299',
      ]);
      expect((await s.search(_abu)).map((r) => r.id), ['1', '299']);
      expect(
        (await s.search('\u0627\u0644\u062D\u0645\u062F')).map((r) => r.id),
        ['3', '402.2', '1000'],
      );
    });

    test('empty and wildcard queries match nothing', () async {
      expect(await s.search(''), isEmpty);
      expect(await s.search('   '), isEmpty);
      expect(await s.search('%'), isEmpty);
      expect(await s.search('_'), isEmpty);
    });
  });

  // Developer check against the real generated database. Skipped unless
  // HADITH_DB points at it. Confirms the Dart rules equal the importer's.
  final real = Platform.environment['HADITH_DB'];
  test('Dart normalization equals the importer for every real row', () async {
    final db = await databaseFactoryFfi.openDatabase(
      real!,
      options: OpenDatabaseOptions(readOnly: true),
    );
    final rows = await db.rawQuery('SELECT id, ar, ar_search FROM hadith');
    final bad = <String>[];
    for (final r in rows) {
      if (normalizeArabicForSearch(r['ar'] as String) != r['ar_search']) {
        bad.add(r['id'] as String);
      }
    }
    await db.close();
    expect(rows, isNotEmpty);
    expect(bad, isEmpty, reason: 'first differing ids: ${bad.take(10)}');
  }, skip: real == null ? 'set HADITH_DB to run' : false);
}
