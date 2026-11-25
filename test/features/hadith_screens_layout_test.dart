import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/hadith/data/hadith_store.dart';
import 'package:noor/features/hadith/presentation/hadith_home_screen.dart';
import 'package:noor/features/hadith/presentation/hadith_list_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Synthetic strings only. These are not hadith.
Future<HadithStore> _open(Directory dir) async {
  sqfliteFfiInit();
  final path = '${dir.path}/screens.db';
  final db = await databaseFactoryFfi.openDatabase(path);
  await db.execute(
    'CREATE TABLE hadith(id TEXT PRIMARY KEY, sort REAL NOT NULL, book INTEGER, '
    'hno INTEGER, book_source TEXT, ar TEXT NOT NULL, ar_search TEXT NOT NULL)',
  );
  await db.execute(
    'CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT NOT NULL)',
  );
  final rows = [
    ['1', 1, 1],
    ['2', 1, 2],
    ['3', 2, 1],
  ];
  for (final r in rows) {
    await db.insert('hadith', {
      'id': r[0],
      'sort': double.parse('${r[0]}'),
      'book': r[1],
      'hno': r[2],
      'book_source': 'reference',
      'ar': 'arabic-test-${r[0]}',
      'ar_search': 'arabic-test-${r[0]}',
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

Future<void> _pump(
  WidgetTester tester,
  Directory dir,
  Widget Function(HadithStore) home,
) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(800, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late HadithStore store;
  await tester.runAsync(() async {
    store = await _open(dir);
  });
  await tester.pumpWidget(MaterialApp(home: home(store)));
  await _settle(tester);
}

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('hadith_screens'));
  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  testWidgets('home shows counts, book names and opens a book', (tester) async {
    await _pump(tester, dir, (s) => HadithHomeScreen(store: s));
    expect(find.text('3 hadith · 2 books'), findsOneWidget);
    expect(find.text('Book 1'), findsOneWidget);
    expect(find.text('Revelation'), findsOneWidget);
    expect(find.text('Belief'), findsOneWidget);
    await tester.tap(find.text('Book 1'));
    await _settle(tester);
    expect(find.text('Hadith 1 · Book 1, no. 1'), findsOneWidget);
    expect(find.text('#1'), findsOneWidget);
    expect(find.text('Hadith 3 · Book 2, no. 1'), findsNothing);
  });

  testWidgets('list shows the book name header and each hadith card', (
    tester,
  ) async {
    await _pump(
      tester,
      dir,
      (s) => HadithListScreen(store: s, title: 'Book 2', book: 2),
    );
    expect(find.text('Belief'), findsOneWidget);
    expect(find.text('Hadith 3 · Book 2, no. 1'), findsOneWidget);
    expect(find.text('arabic-test-3'), findsOneWidget);
  });
}
