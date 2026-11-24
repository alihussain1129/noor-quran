import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/hadith/data/hadeeth_store.dart';
import 'package:noor/features/hadith/data/hadith_store.dart'
    show normalizeArabicForSearch;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Synthetic test words only. These are not hadith.
const _abu = '\u0623\u064E\u0628\u064F\u0648'; // hamza and marks
const _ila = '\u0625\u0650\u0644\u064E\u0649';
const _kitabAr = '\u0643\u062A\u0627\u0628'; // Arabic kaf
const _kitabUr = '\u06A9\u062A\u0627\u0628'; // Urdu keheh

const _ddl = <String>[
  'CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
  'CREATE TABLE category (id TEXT PRIMARY KEY, parent_id TEXT, sort INTEGER NOT NULL, '
      'hadeeths_count INTEGER, title_ur TEXT, title_ar TEXT, title_en TEXT)',
  'CREATE TABLE hadith (id TEXT PRIMARY KEY, sort INTEGER NOT NULL UNIQUE, '
      'reference TEXT, ar_search TEXT, ur_search TEXT)',
  'CREATE TABLE hadith_text (hadith_id TEXT NOT NULL, lang TEXT NOT NULL, '
      'title TEXT, hadeeth TEXT, intro TEXT, grade TEXT, attribution TEXT, '
      'explanation TEXT, hints_json TEXT, words_meanings_json TEXT, '
      'arabic_variant TEXT, PRIMARY KEY (hadith_id, lang))',
  'CREATE TABLE hadith_category (hadith_id TEXT NOT NULL, '
      'category_id TEXT NOT NULL, pos INTEGER NOT NULL, '
      'PRIMARY KEY (hadith_id, category_id))',
];

Future<String> _build(
  Directory dir,
  String tag, {
  bool confirmed = true,
  String schema = hadeethSchemaName,
}) async {
  final path = '${dir.path}/$tag.db';
  final db = await databaseFactoryFfi.openDatabase(path);
  for (final s in _ddl) {
    await db.execute(s);
  }
  final meta = {
    'schema': schema,
    'schemaVersion': hadeethSchemaVersion,
    'termsConfirmed': '$confirmed',
    'collection': 'Test collection',
    'source': 'Test source',
  };
  for (final e in meta.entries) {
    await db.insert('meta', {'key': e.key, 'value': e.value});
  }
  Future<void> cat(String id, String? parent, int sort, String ur) =>
      db.insert('category', {
        'id': id,
        'parent_id': parent,
        'sort': sort,
        'hadeeths_count': 0,
        'title_ur': ur,
      });
  await cat('1', null, 0, 'root one');
  await cat('2', '1', 1, 'child of one');
  await cat('9', null, 2, 'empty root');

  for (var i = 0; i < 5; i++) {
    final id = '${10 + i}';
    final arText = i == 0 ? '$_abu $_ila' : '$_ila $i';
    await db.insert('hadith', {
      'id': id,
      'sort': i,
      'reference': i == 0 ? 'ref one\nref two' : 'ref $id',
      'ar_search': normalizeArabicForSearch(arText),
      'ur_search': normalizeUrduForSearch(
        i == 0 ? 'title $_kitabUr body' : 'title $id body',
      ),
    });
    await db.insert('hadith_text', {
      'hadith_id': id,
      'lang': 'ar',
      'title': 'ar title $id',
      'hadeeth': arText,
      'intro': i == 0 ? _abu : null,
      'grade': 'ar grade',
      'attribution': 'ar attr',
    });
    await db.insert('hadith_text', {
      'hadith_id': id,
      'lang': 'ur',
      'title': i == 0 ? 'title $_kitabUr' : 'title $id',
      'hadeeth': 'body $id',
      'grade': i == 1 ? null : 'ur grade',
      'attribution': 'ur attr',
      'hints_json': i == 0 ? jsonEncode(['hint one\r', 'hint two']) : null,
      'words_meanings_json': i == 0
          ? jsonEncode([
              {'word': 'w', 'meaning': 'm'},
            ])
          : null,
      'arabic_variant': i == 0 ? 'variant text' : null,
    });
    if (i != 1) {
      await db.insert('hadith_text', {
        'hadith_id': id,
        'lang': 'en',
        'title': 'en title $id',
        'hadeeth': 'en body $id',
        'grade': 'Authentic',
        'attribution': 'en attr',
      });
    }
  }
  for (var i = 0; i < 5; i++) {
    await db.insert('hadith_category', {
      'hadith_id': '${10 + i}',
      'category_id': '1',
      'pos': i + 1,
    });
    if (i < 4) {
      await db.insert('hadith_category', {
        'hadith_id': '${10 + i}',
        'category_id': '2',
        'pos': i + 1,
      });
    }
  }
  await db.close();
  return path;
}

void main() {
  late Directory dir;
  late String okPath;

  setUpAll(() async {
    sqfliteFfiInit();
    dir = Directory.systemTemp.createTempSync('hadeeth_');
    okPath = await _build(dir, 'ok');
  });
  tearDownAll(() => dir.deleteSync(recursive: true));

  Future<HadeethStore> open(String path) async {
    final s = await HadeethStore.open(path, factory: databaseFactoryFfi);
    expect(s, isNotNull);
    addTearDown(s!.close);
    return s;
  }

  test('a missing file or a wrong schema opens as null', () async {
    expect(
      await HadeethStore.open(
        '${dir.path}/none.db',
        factory: databaseFactoryFfi,
      ),
      isNull,
    );
    final bad = await _build(dir, 'bad', schema: 'something-else');
    expect(await HadeethStore.open(bad, factory: databaseFactoryFfi), isNull);
  });

  test('without confirmed terms nothing is returned', () async {
    final s = await open(await _build(dir, 'off', confirmed: false));
    expect(s.termsConfirmed, isFalse);
    expect(await s.count(), 0);
    expect(await s.categories(), isEmpty);
    expect(await s.page('1'), isEmpty);
    expect(await s.byId('10'), isNull);
    expect(await s.search('title'), isEmpty);
    expect(await s.dailyId(DateTime.utc(2026, 11, 24)), isNull);
  });

  test('texts come back exactly as stored, marks and lines included', () async {
    final s = await open(okPath);
    final r = (await s.byId('10'))!;
    expect(r.ar!.hadeeth, '$_abu $_ila');
    expect(r.ar!.hadeeth!.runes, contains(0x064E));
    expect(r.ar!.intro, _abu);
    expect(r.reference, 'ref one\nref two');
    expect(r.ur!.hints, ['hint one\r', 'hint two']);
    expect(r.ur!.wordMeanings!.single.word, 'w');
    expect(r.en!.grade, 'Authentic');
  });

  test('a missing translation or grade stays missing', () async {
    final s = await open(okPath);
    final r = (await s.byId('11'))!;
    expect(r.en, isNull);
    expect(r.ur!.grade, isNull);
    expect(r.ar!.grade, 'ar grade');
    expect(await s.byId('nope'), isNull);
  });

  test(
    'the Arabic wording behind a translation is kept when it differs',
    () async {
      final s = await open(okPath);
      final r = (await s.byId('10'))!;
      expect(r.ur!.arabicVariant, 'variant text');
      expect(r.ar!.arabicVariant, isNull);
      expect((await s.byId('12'))!.ur!.arabicVariant, isNull);
    },
  );

  test('categories and paging', () async {
    final s = await open(okPath);
    expect([for (final c in await s.categories()) c.id], ['1', '9']);
    expect([for (final c in await s.categories(parentId: '1')) c.id], ['2']);
    expect((await s.category('2'))!.parentId, '1');
    expect(await s.countIn('2'), 4);
    expect(await s.countIn('9'), 0);
    final second = await s.page('2', limit: 2, offset: 2);
    expect([for (final i in second) i.id], ['12', '13']);
    expect((await s.page('2')).first.title, 'title $_kitabUr');
    expect((await s.page('2', lang: 'en')).first.title, 'en title 10');
  });

  test('previous and next, in a category and overall', () async {
    final s = await open(okPath);
    var a = await s.adjacent('10', categoryId: '2');
    expect((a.prev, a.next), (null, '11'));
    a = await s.adjacent('13', categoryId: '2');
    expect((a.prev, a.next), ('12', null));
    a = await s.adjacent('13');
    expect((a.prev, a.next), ('12', '14'));
    a = await s.adjacent('14');
    expect((a.prev, a.next), ('13', null));
    a = await s.adjacent('14', categoryId: '2');
    expect((a.prev, a.next), (null, null));
  });

  test('search ignores vowel marks and Urdu letter variants only', () async {
    final s = await open(okPath);
    expect(
      [for (final i in await s.search('\u0627\u0628\u0648')) i.id],
      ['10'],
    );
    expect([for (final i in await s.search(_abu)) i.id], ['10']);
    expect([for (final i in await s.search(_kitabUr)) i.id], ['10']);
    expect([for (final i in await s.search(_kitabAr)) i.id], ['10']);
    expect([for (final i in await s.search('title body')) i.id].length, 5);
    expect(await s.search('title nomatch'), isEmpty);
    expect(await s.search('%'), isEmpty);
    expect(await s.search('   '), isEmpty);
    expect((await s.search('title', limit: 2, offset: 4)).length, 1);
  });

  test('the daily hadith is stable for a day and cycles', () async {
    final s = await open(okPath);
    final d = DateTime.utc(2026, 11, 24);
    final a = await s.dailyId(d);
    expect(a, isNotNull);
    expect(await s.dailyId(d), a);
    expect(await s.dailyId(DateTime.utc(2026, 11, 29)), a);
    expect(await s.dailyId(DateTime.utc(2026, 11, 25)), isNot(a));
  });

  test('Urdu search folding rules', () {
    expect(normalizeUrduForSearch('\u0643\u064A'), '\u06A9\u06CC');
    expect(normalizeUrduForSearch('\u0649\u0647'), '\u06CC\u06C1');
    expect(normalizeUrduForSearch('a\u064E  b'), 'a b');
  });

  test('count and source details', () async {
    final s = await open(okPath);
    expect(await s.count(), 5);
    expect(s.collection, 'Test collection');
    expect(s.source, 'Test source');
  });
}
