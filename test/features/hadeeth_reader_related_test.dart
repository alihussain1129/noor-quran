import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/hadith/data/hadeeth_store.dart';
import 'package:noor/features/hadith/presentation/hadeeth_reader_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Synthetic ids and strings only. These are not hadith.
const _sahih = '\u0635\u062D\u064A\u062D';
const _hasan = '\u062D\u0633\u0646';
const _title = 'Related Authentic Hadiths (متعلقہ صحیح احادیث)';
const _empty = 'No verified Sahih related Hadiths available.';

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

// Section A: 1 (Sahih), 2 (Sahih), 3 (Hasan). Section B: 4 alone (Sahih).
Future<HadeethStore> _open(Directory dir) async {
  sqfliteFfiInit();
  final path = '${dir.path}/rel.db';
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
  Future<void> h(int i, String grade, String cat) async {
    await db.insert('hadith', {'id': '$i', 'sort': i, 'reference': 'r$i'});
    await db.insert('hadith_text', {
      'hadith_id': '$i',
      'lang': 'ar',
      'hadeeth': 'arabic-test-$i',
      'grade': grade,
      'attribution': 'test attribution',
    });
    await db.insert('hadith_category', {
      'hadith_id': '$i',
      'category_id': cat,
      'pos': i,
    });
  }

  await h(1, _sahih, 'A');
  await h(2, _sahih, 'A');
  await h(3, _hasan, 'A');
  await h(4, _sahih, 'B');
  await db.close();
  return (await HadeethStore.open(path, factory: databaseFactoryFfi))!;
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await t.pump();
  }
}

Future<void> _show(WidgetTester tester, Directory dir, String id) async {
  SharedPreferences.setMockInitialValues({hadeethLangPrefKey: 'ar'});
  tester.view.physicalSize = const Size(800, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late HadeethStore store;
  await tester.runAsync(() async {
    store = await _open(dir);
  });
  await tester.pumpWidget(
    MaterialApp(
      home: HadeethReaderScreen(store: store, id: id, lang: 'ar'),
    ),
  );
  await _settle(tester);
}

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('hadeeth_relui'));
  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  testWidgets('shows only the verified Sahih relative, with grade and source', (
    tester,
  ) async {
    await _show(tester, dir, '1');
    expect(find.text(_title), findsOneWidget);
    expect(find.text('arabic-test-2'), findsOneWidget);
    expect(find.text('arabic-test-3'), findsNothing);
    expect(find.text('Grade as given by HadeethEnc: صحيح'), findsOneWidget);
    expect(find.text('Attribution: test attribution'), findsOneWidget);
    expect(find.text(_empty), findsNothing);
  });

  testWidgets('with no qualifying relatives it says so', (tester) async {
    await _show(tester, dir, '4');
    expect(find.text(_title), findsOneWidget);
    expect(find.text(_empty), findsOneWidget);
  });

  testWidgets('a Hasan hadith still gets only Sahih relatives', (tester) async {
    await _show(tester, dir, '3');
    expect(find.text('arabic-test-1'), findsOneWidget);
    expect(find.text('arabic-test-2'), findsOneWidget);
  });

  testWidgets('tapping a related hadith opens its own reader', (tester) async {
    await _show(tester, dir, '1');
    await tester.tap(find.text('arabic-test-2'));
    await _settle(tester);
    expect(
      find.byType(HadeethReaderScreen, skipOffstage: false),
      findsNWidgets(2),
    );
    // The new reader is for hadith 2 and shows it in its own Arabic card.
    // Hadith 1 may appear more than once (old reader underneath, and as a
    // relative of hadith 2), so only check the new reader's own card.
    final top = find.byType(HadeethReaderScreen).last;
    expect(
      find.descendant(of: top, matching: find.text('arabic-test-2')),
      findsOneWidget,
    );
  });
}
