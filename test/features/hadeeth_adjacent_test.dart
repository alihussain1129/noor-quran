import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/hadith/data/hadeeth_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Synthetic ids only. These are not hadith.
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

// Collection order: 1, 2, 3, 4.
// Section A: 1, 2, 3 (positions 1..3). Section B: 3, 4 (positions 1..2).
// Hadith 3 is in both sections.
Future<HadeethStore> _make(
  Directory dir,
  String name, {
  required String confirmed,
}) async {
  sqfliteFfiInit();
  final path = '${dir.path}/$name.db';
  final db = await databaseFactoryFfi.openDatabase(path);
  for (final s in _ddl) {
    await db.execute(s);
  }
  final meta = {
    'schema': hadeethSchemaName,
    'schemaVersion': hadeethSchemaVersion,
    'termsConfirmed': confirmed,
    'collection': 'Test collection',
    'source': 'Test source',
  };
  for (final e in meta.entries) {
    await db.insert('meta', {'key': e.key, 'value': e.value});
  }
  for (var i = 1; i <= 4; i++) {
    await db.insert('hadith', {'id': '$i', 'sort': i, 'reference': 'r$i'});
  }
  Future<void> link(String h, String c, int pos) => db.insert(
    'hadith_category',
    {'hadith_id': h, 'category_id': c, 'pos': pos},
  );
  await link('1', 'A', 1);
  await link('2', 'A', 2);
  await link('3', 'A', 3);
  await link('3', 'B', 1);
  await link('4', 'B', 2);
  await db.close();
  final store = await HadeethStore.open(path, factory: databaseFactoryFfi);
  return store!;
}

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('hadeeth_adj'));
  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('inside a section: first has no previous, last has no next', () async {
    final s = await _make(dir, 'a', confirmed: 'true');
    final first = await s.adjacent('1', categoryId: 'A');
    expect(first.prev, isNull);
    expect(first.next, '2');
    final mid = await s.adjacent('2', categoryId: 'A');
    expect(mid.prev, '1');
    expect(mid.next, '3');
    final last = await s.adjacent('3', categoryId: 'A');
    expect(last.prev, '2');
    expect(last.next, isNull);
  });

  test(
    'a hadith in two sections follows the section it was opened from',
    () async {
      final s = await _make(dir, 'b', confirmed: 'true');
      final inA = await s.adjacent('3', categoryId: 'A');
      expect(inA.prev, '2');
      expect(inA.next, isNull);
      final inB = await s.adjacent('3', categoryId: 'B');
      expect(inB.prev, isNull);
      expect(inB.next, '4');
    },
  );

  test('a hadith that is not in the section has no neighbours', () async {
    final s = await _make(dir, 'c', confirmed: 'true');
    final r = await s.adjacent('4', categoryId: 'A');
    expect(r.prev, isNull);
    expect(r.next, isNull);
  });

  test('without a section it follows the whole collection', () async {
    final s = await _make(dir, 'd', confirmed: 'true');
    final first = await s.adjacent('1');
    expect(first.prev, isNull);
    expect(first.next, '2');
    final mid = await s.adjacent('3');
    expect(mid.prev, '2');
    expect(mid.next, '4');
    final last = await s.adjacent('4');
    expect(last.prev, '3');
    expect(last.next, isNull);
  });

  test('an unconfirmed database gives no neighbours in a section', () async {
    final s = await _make(dir, 'e', confirmed: 'false');
    final r = await s.adjacent('2', categoryId: 'A');
    expect(r.prev, isNull);
    expect(r.next, isNull);
  });
}
