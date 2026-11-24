import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/hadith/data/hadeeth_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Synthetic ids and strings only. These are not hadith.
const _sahih = '\u0635\u062D\u064A\u062D';
const _hasan = '\u062D\u0633\u0646';
const _sahihLi = '\u0635\u062D\u064A\u062D \u0644\u063A\u064A\u0631\u0647';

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

// Section A: 1,2,3,4,5,7. Section B: 1,7. Section C: 6 only.
// 1 current (Sahih). 2 Sahih+attribution. 3 Hasan. 4 qualified Sahih.
// 5 Sahih but no attribution. 6 Sahih, other section. 7 Sahih, shares A and B.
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
  Future<void> h(int i, String grade, String? attribution) async {
    await db.insert('hadith', {'id': '$i', 'sort': i, 'reference': 'r$i'});
    await db.insert('hadith_text', {
      'hadith_id': '$i',
      'lang': 'ar',
      'hadeeth': 'arabic-test-$i',
      'grade': grade,
      'attribution': attribution,
    });
  }

  await h(1, _sahih, 'test attribution');
  await h(2, _sahih, 'test attribution');
  await h(3, _hasan, 'test attribution');
  await h(4, _sahihLi, 'test attribution');
  await h(5, _sahih, null);
  await h(6, _sahih, 'test attribution');
  await h(7, _sahih, 'test attribution');
  Future<void> link(String hid, String c, int pos) => db.insert(
    'hadith_category',
    {'hadith_id': hid, 'category_id': c, 'pos': pos},
  );
  var pos = 1;
  for (final i in ['1', '2', '3', '4', '5', '7']) {
    await link(i, 'A', pos++);
  }
  await link('1', 'B', 1);
  await link('7', 'B', 2);
  await link('6', 'C', 1);
  await db.close();
  return (await HadeethStore.open(path, factory: databaseFactoryFfi))!;
}

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('hadeeth_rel'));
  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test(
    'only exact Sahih with attribution, same section, ranked by overlap',
    () async {
      final s = await _make(dir, 'a', confirmed: 'true');
      final r = await s.relatedSahih('1');
      expect([for (final x in r) x.id], ['7', '2']);
      expect(r.first.attribution, 'test attribution');
      expect(r.first.ar, 'arabic-test-7');
    },
  );

  test(
    'never includes the hadith itself, Hasan, qualified or no attribution',
    () async {
      final s = await _make(dir, 'b', confirmed: 'true');
      final ids = [for (final x in await s.relatedSahih('1')) x.id];
      for (final bad in ['1', '3', '4', '5', '6']) {
        expect(
          ids.contains(bad),
          isFalse,
          reason: 'hadith $bad must be excluded',
        );
      }
    },
  );

  test('a hadith with no qualifying relatives gives an empty list', () async {
    final s = await _make(dir, 'c', confirmed: 'true');
    expect(await s.relatedSahih('6'), isEmpty);
  });

  test('the limit is respected', () async {
    final s = await _make(dir, 'd', confirmed: 'true');
    expect((await s.relatedSahih('1', limit: 1)).length, 1);
  });

  test('an unconfirmed database gives nothing', () async {
    final s = await _make(dir, 'e', confirmed: 'false');
    expect(await s.relatedSahih('1'), isEmpty);
  });
}
