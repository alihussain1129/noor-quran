import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/hadith/data/hadith_store.dart';
import 'package:noor/features/hadith/presentation/hadith_search_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Synthetic words only. These are not hadith.
const _kitab = '\u0643\u0650\u062A\u064E\u0627\u0628'; // with marks
const _salat = '\u0635\u064E\u0644\u064E\u0627\u0629';

Future<HadithStore> _make(Directory dir, {required bool confirmed}) async {
  final path = '${dir.path}/s_${confirmed ? 'on' : 'off'}.db';
  final db = await databaseFactoryFfi.openDatabase(path);
  await db.execute(
    'CREATE TABLE hadith(id TEXT PRIMARY KEY, sort REAL NOT NULL, book INTEGER, '
    'hno INTEGER, book_source TEXT, ar TEXT NOT NULL, ar_search TEXT NOT NULL)',
  );
  await db.execute(
    'CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT NOT NULL)',
  );
  final rows = <List<Object?>>[
    ['1', 1.0, 1, 1, 'reference', '$_kitab $_salat'],
    ['2', 2.0, 1, 2, 'reference', _kitab],
    ['3', 3.0, 1, 3, 'reference', _salat],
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
    });
  }
  await db.insert('meta', {'key': 'collection', 'value': 'Test collection'});
  await db.insert('meta', {
    'key': 'termsConfirmed',
    'value': confirmed ? 'true' : 'false',
  });
  await db.close();
  return (await HadithStore.open(path, factory: databaseFactoryFfi))!;
}

Future<void> _settle(WidgetTester t) async {
  await t.pump(const Duration(milliseconds: 300));
  for (var i = 0; i < 6; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await t.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  sqfliteFfiInit();
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('noor_hsearch_'));
  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  Future<void> host(WidgetTester t, HadithStore s) =>
      t.pumpWidget(MaterialApp(home: HadithSearchScreen(store: s)));

  testWidgets('starts with a prompt and no results', (t) async {
    final s = (await t.runAsync(() => _make(dir, confirmed: true)))!;
    await host(t, s);
    expect(find.textContaining('Type Arabic words'), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);
    await t.runAsync(s.close);
  });

  testWidgets('one word finds every hadith that has it, marks ignored', (
    t,
  ) async {
    final s = (await t.runAsync(() => _make(dir, confirmed: true)))!;
    await host(t, s);
    await t.enterText(find.byType(TextField), '\u0643\u062A\u0627\u0628');
    await _settle(t);
    expect(find.byType(ListTile), findsNWidgets(2));
    expect(find.text('Hadith 1 · Book 1, no. 1'), findsOneWidget);
    expect(find.text('Hadith 2 · Book 1, no. 2'), findsOneWidget);
    await t.runAsync(s.close);
  });

  testWidgets('every word must appear', (t) async {
    final s = (await t.runAsync(() => _make(dir, confirmed: true)))!;
    await host(t, s);
    await t.enterText(
      find.byType(TextField),
      '\u0643\u062A\u0627\u0628 \u0635\u0644\u0627\u0629',
    );
    await _settle(t);
    expect(find.byType(ListTile), findsOneWidget);
    expect(find.text('Hadith 1 · Book 1, no. 1'), findsOneWidget);
    await t.runAsync(s.close);
  });

  testWidgets('no match says so plainly', (t) async {
    final s = (await t.runAsync(() => _make(dir, confirmed: true)))!;
    await host(t, s);
    await t.enterText(find.byType(TextField), '\u0633\u0633\u0633');
    await _settle(t);
    expect(find.text('No hadith match your search.'), findsOneWidget);
    await t.runAsync(s.close);
  });

  testWidgets('an unconfirmed database returns nothing', (t) async {
    final s = (await t.runAsync(() => _make(dir, confirmed: false)))!;
    await host(t, s);
    await t.enterText(find.byType(TextField), '\u0643\u062A\u0627\u0628');
    await _settle(t);
    expect(find.byType(ListTile), findsNothing);
    expect(find.text('No hadith match your search.'), findsOneWidget);
    await t.runAsync(s.close);
  });

  testWidgets('clearing the box returns to the prompt', (t) async {
    final s = (await t.runAsync(() => _make(dir, confirmed: true)))!;
    await host(t, s);
    await t.enterText(find.byType(TextField), '\u0643\u062A\u0627\u0628');
    await _settle(t);
    expect(find.byType(ListTile), findsNWidgets(2));
    await t.enterText(find.byType(TextField), '');
    await _settle(t);
    expect(find.byType(ListTile), findsNothing);
    expect(find.textContaining('Type Arabic words'), findsOneWidget);
    await t.runAsync(s.close);
  });
}
