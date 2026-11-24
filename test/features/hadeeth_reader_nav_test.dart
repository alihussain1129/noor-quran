import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/hadith/data/hadeeth_store.dart';
import 'package:noor/features/hadith/presentation/hadeeth_reader_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Synthetic test strings only. These are not hadith.
String _ar(int i) => 'arabic-test-$i';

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

// Section A: 1, 2, 3. Section B: 3, 4. Hadith 3 is in both.
Future<HadeethStore> _open(Directory dir) async {
  sqfliteFfiInit();
  final path = '${dir.path}/nav.db';
  final db = await databaseFactoryFfi.openDatabase(path);
  for (final s in _ddl) {
    await db.execute(s);
  }
  final meta = {
    'schema': hadeethSchemaName,
    'schemaVersion': hadeethSchemaVersion,
    'termsConfirmed': 'true',
    'collection': 'Test collection',
    'source': 'Test source',
  };
  for (final e in meta.entries) {
    await db.insert('meta', {'key': e.key, 'value': e.value});
  }
  for (var i = 1; i <= 4; i++) {
    await db.insert('hadith', {'id': '$i', 'sort': i, 'reference': 'r$i'});
    await db.insert('hadith_text', {
      'hadith_id': '$i',
      'lang': 'ar',
      'hadeeth': _ar(i),
      'grade': 'test grade',
      'attribution': 'test attribution',
    });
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

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await t.pump();
  }
}

Future<void> _show(
  WidgetTester tester,
  Directory dir,
  String id,
  String category,
) async {
  SharedPreferences.setMockInitialValues({hadeethLangPrefKey: 'ar'});
  tester.view.physicalSize = const Size(800, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late HadeethStore store;
  await tester.runAsync(() async {
    store = await _open(dir);
  });
  await tester.pumpWidget(
    MaterialApp(
      home: HadeethReaderScreen(
        store: store,
        id: id,
        lang: 'ar',
        categoryId: category,
      ),
    ),
  );
  await _settle(tester);
}

bool _enabled(WidgetTester tester, String label) {
  final button = find.ancestor(
    of: find.text(label),
    matching: find.byWidgetPredicate((w) => w is FilledButton),
  );
  expect(button, findsOneWidget);
  return tester.widget<FilledButton>(button).onPressed != null;
}

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await _settle(tester);
}

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('hadeeth_nav'));
  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  testWidgets('section A: Next walks to the last hadith and then disables', (
    tester,
  ) async {
    await _show(tester, dir, '1', 'A');
    expect(find.text(_ar(1)), findsOneWidget);
    expect(_enabled(tester, 'Previous'), isFalse);
    expect(_enabled(tester, 'Next'), isTrue);

    await _tap(tester, 'Next');
    expect(find.text(_ar(2)), findsOneWidget);
    expect(_enabled(tester, 'Previous'), isTrue);
    expect(_enabled(tester, 'Next'), isTrue);

    await _tap(tester, 'Next');
    expect(find.text(_ar(3)), findsOneWidget);
    expect(_enabled(tester, 'Previous'), isTrue);
    expect(_enabled(tester, 'Next'), isFalse);
  });

  testWidgets('section A: Previous walks back and disables at the first', (
    tester,
  ) async {
    await _show(tester, dir, '3', 'A');
    expect(find.text(_ar(3)), findsOneWidget);
    await _tap(tester, 'Previous');
    expect(find.text(_ar(2)), findsOneWidget);
    await _tap(tester, 'Previous');
    expect(find.text(_ar(1)), findsOneWidget);
    expect(_enabled(tester, 'Previous'), isFalse);
    expect(_enabled(tester, 'Next'), isTrue);
  });

  testWidgets(
    'a hadith in two sections follows the section it was opened from',
    (tester) async {
      await _show(tester, dir, '3', 'B');
      expect(find.text(_ar(3)), findsOneWidget);
      expect(_enabled(tester, 'Previous'), isFalse);
      expect(_enabled(tester, 'Next'), isTrue);

      await _tap(tester, 'Next');
      expect(find.text(_ar(4)), findsOneWidget);
      expect(_enabled(tester, 'Previous'), isTrue);
      expect(_enabled(tester, 'Next'), isFalse);
    },
  );
}
