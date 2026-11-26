import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/hadith/data/hadith_store.dart';
import 'package:noor/features/hadith/presentation/hadith_reader_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Synthetic strings only. These are not hadith.
Future<HadithStore> _open(Directory dir) async {
  sqfliteFfiInit();
  final path = '${dir.path}/layout.db';
  final db = await databaseFactoryFfi.openDatabase(path);
  await db.execute(
    'CREATE TABLE hadith(id TEXT PRIMARY KEY, sort REAL NOT NULL, book INTEGER, '
    'hno INTEGER, book_source TEXT, ar TEXT NOT NULL, ar_search TEXT NOT NULL)',
  );
  await db.execute(
    'CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT NOT NULL)',
  );
  for (var i = 1; i <= 3; i++) {
    await db.insert('hadith', {
      'id': '$i',
      'sort': i.toDouble(),
      'book': 1,
      'hno': i,
      'book_source': 'reference',
      'ar': 'arabic-test-$i',
      'ar_search': 'arabic-test-$i',
    });
  }
  final meta = {
    'collection': 'Sahih al-Bukhari',
    'imported': '3',
    'kind': 'candidate',
    'termsConfirmed': 'true',
    'books_json': '{"1":"Revelation","2":"Belief"}',
  };
  for (final e in meta.entries) {
    await db.insert('meta', {'key': e.key, 'value': e.value});
  }
  await db.close();
  return (await HadithStore.open(path, factory: databaseFactoryFfi))!;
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
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(800, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late HadithStore store;
  await tester.runAsync(() async {
    store = await _open(dir);
  });
  late HadithRow row;
  await tester.runAsync(() async {
    row = (await store.byId(id))!;
  });
  await tester.pumpWidget(
    MaterialApp(
      home: HadithReaderScreen(
        row: row,
        collection: 'Sahih al-Bukhari',
        store: store,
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

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('hadith_layout'));
  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  testWidgets('shows number pill, book name and references', (tester) async {
    await _show(tester, dir, '2');
    expect(find.text('Hadith No. 2'), findsOneWidget);
    expect(find.text('Book 1 · Revelation'), findsOneWidget);
    expect(find.text('Book: Revelation'), findsOneWidget);
    expect(find.text('Book No.: 1 | Number in book: 2'), findsOneWidget);
    expect(find.text('arabic-test-2', findRichText: true), findsOneWidget);
  });

  testWidgets('without a translation one calm note is shown', (tester) async {
    await _show(tester, dir, '1');
    expect(
      find.text(
        'Urdu and English translations are not installed yet. '
        'The Arabic text above is complete.',
      ),
      findsOneWidget,
    );
    expect(find.text('اردو ترجمہ'), findsNothing);
    expect(find.text('English translation'), findsNothing);
    expect(find.text('arabic-test-1', findRichText: true), findsOneWidget);
  });

  testWidgets('Previous and Next walk and disable at the ends', (tester) async {
    await _show(tester, dir, '1');
    expect(_enabled(tester, 'Previous'), isFalse);
    expect(_enabled(tester, 'Next'), isTrue);
    await tester.tap(find.text('Next'));
    await _settle(tester);
    expect(find.text('Hadith No. 2'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await _settle(tester);
    expect(find.text('Hadith No. 3'), findsOneWidget);
    expect(_enabled(tester, 'Next'), isFalse);
    expect(_enabled(tester, 'Previous'), isTrue);
  });
}
