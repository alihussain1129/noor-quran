import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/hadith/data/hadeeth_store.dart';
import 'package:noor/features/hadith/presentation/hadeeth_reader_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Synthetic test strings only. These are not hadith.
const _arA = '\u0623\u064E\u0628\u064F\u0648 \u0625\u0650\u0644\u064E\u0649';
const _urA = '\u0627\u0631\u062F\u0648 \u0679\u06CC\u0633\u0679';
const _enA = 'English test text A';
const _urWrong = 'wrong urdu stand-in';
const _urNotice =
    'اس حدیث کے ساتھ ماخذ کے ڈیٹا میں کسی دوسری حدیث کا اردو متن لگا ہوا ہے، اس لیے اسے نہیں دکھایا گیا۔ انگریزی ترجمہ دیکھیں۔';
const _urMissing = 'اس حدیث کا اردو ترجمہ دستیاب نہیں۔';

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

Future<HadeethStore> _open(Directory dir) async {
  sqfliteFfiInit();
  final path = '${dir.path}/reader.db';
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
  for (var i = 1; i <= 2; i++) {
    await db.insert('hadith', {
      'id': '$i',
      'sort': i,
      'reference': 'test reference $i',
    });
  }
  Future<void> row(String id, String lang, String text, String grade) =>
      db.insert('hadith_text', {
        'hadith_id': id,
        'lang': lang,
        'hadeeth': text,
        'grade': grade,
        'attribution': 'test attribution',
      });
  await row('1', 'ar', _arA, 'test grade ar');
  await row('1', 'ur', _urA, 'test grade ur');
  await row('1', 'en', _enA, 'test grade en');
  await row('2', 'ar', _arA, 'test grade ar');
  await row('2', 'en', _enA, 'test grade en');
  await db.insert('hadith', {
    'id': '64696',
    'sort': 3,
    'reference': 'test reference',
  });
  await row('64696', 'ar', _arA, 'test grade ar');
  await row('64696', 'ur', _urWrong, 'test grade ur');
  await row('64696', 'en', _enA, 'test grade en');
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
  String lang,
) async {
  SharedPreferences.setMockInitialValues({hadeethLangPrefKey: lang});
  tester.view.physicalSize = const Size(800, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late HadeethStore store;
  await tester.runAsync(() async {
    store = await _open(dir);
  });
  await tester.pumpWidget(
    MaterialApp(
      home: HadeethReaderScreen(store: store, id: id, lang: lang),
    ),
  );
  await _settle(tester);
}

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('hadeeth_reader'));
  tearDown(() => dir.deleteSync(recursive: true));

  testWidgets('shows the Arabic exactly as stored, and its Urdu text', (
    tester,
  ) async {
    await _show(tester, dir, '1', 'ur');
    expect(find.text(_arA), findsOneWidget);
    expect(find.text(_urA), findsOneWidget);
    expect(find.text(_urMissing), findsNothing);
  });

  testWidgets('a missing Urdu text says so and is never filled in', (
    tester,
  ) async {
    await _show(tester, dir, '2', 'ur');
    expect(find.text(_arA), findsOneWidget);
    expect(find.text(_urMissing), findsOneWidget);
    expect(find.text(_urA), findsNothing);
  });

  testWidgets('English shows its text and the references section', (
    tester,
  ) async {
    await _show(tester, dir, '1', 'en');
    expect(find.text(_enA), findsOneWidget);
    expect(find.text('Hadith References (حوالہ جات)'), findsOneWidget);
    expect(find.text('Not available in verified data'), findsOneWidget);
    expect(
      find.text('HadeethEnc record ID (internal, not a collection number)'),
      findsOneWidget,
    );
  });

  testWidgets('Arabic mode shows no translation', (tester) async {
    await _show(tester, dir, '1', 'ar');
    expect(find.text(_arA), findsOneWidget);
    expect(find.text(_urA), findsNothing);
    expect(find.text(_enA), findsNothing);
  });

  testWidgets('a known mismatched Urdu text is not shown', (tester) async {
    await _show(tester, dir, '64696', 'ur');
    expect(find.text(_arA), findsOneWidget);
    expect(find.text(_urWrong), findsNothing);
    expect(find.text(_urNotice), findsOneWidget);
  });

  testWidgets('the same record still shows its English text', (tester) async {
    await _show(tester, dir, '64696', 'en');
    expect(find.text(_enA), findsOneWidget);
    expect(find.text(_urNotice), findsNothing);
  });
}
