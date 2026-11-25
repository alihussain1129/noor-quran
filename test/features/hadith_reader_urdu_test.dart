import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/hadith/data/hadith_store.dart';
import 'package:noor/features/hadith/presentation/hadith_reader_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Synthetic strings only. These are not hadith or translations.
Future<HadithStore> _open(Directory dir, {required bool urdu}) async {
  sqfliteFfiInit();
  final path = '${dir.path}/ur.db';
  final db = await databaseFactoryFfi.openDatabase(path);
  await db.execute(
    'CREATE TABLE hadith(id TEXT PRIMARY KEY, sort REAL NOT NULL, book INTEGER, '
    'hno INTEGER, book_source TEXT, ar TEXT NOT NULL, ar_search TEXT NOT NULL, ur TEXT)',
  );
  await db.execute(
    'CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT NOT NULL)',
  );
  for (var i = 1; i <= 2; i++) {
    await db.insert('hadith', {
      'id': '$i',
      'sort': i.toDouble(),
      'book': 1,
      'hno': i,
      'book_source': 'reference',
      'ar': 'arabic-test-$i',
      'ar_search': 'arabic-test-$i',
      'ur': 'urdu-test-$i',
    });
  }
  final meta = {
    'collection': 'Sahih al-Bukhari',
    'imported': '2',
    'kind': 'candidate',
    'termsConfirmed': 'true',
    if (urdu) 'ur_enabled': 'true',
    if (urdu) 'ur_note': 'test note: not cleared',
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

Future<void> _show(
  WidgetTester tester,
  Directory dir, {
  required bool urdu,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(800, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late HadithStore store;
  late HadithRow row;
  await tester.runAsync(() async {
    store = await _open(dir, urdu: urdu);
    row = (await store.byId('1'))!;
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

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('hadith_urdu'));
  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  testWidgets('Urdu tab shows the translation and its warning note', (
    tester,
  ) async {
    await _show(tester, dir, urdu: true);
    expect(find.text('urdu-test-1', findRichText: true), findsNothing);
    await tester.tap(find.text('اردو'));
    await _settle(tester);
    expect(find.text('urdu-test-1', findRichText: true), findsOneWidget);
    expect(find.text('test note: not cleared'), findsOneWidget);
    await tester.tap(find.text('Arabic'));
    await _settle(tester);
    expect(find.text('urdu-test-1', findRichText: true), findsNothing);
  });

  testWidgets('without the flag the Urdu tab does nothing', (tester) async {
    await _show(tester, dir, urdu: false);
    await tester.tap(find.text('اردو'));
    await _settle(tester);
    expect(find.text('urdu-test-1', findRichText: true), findsNothing);
  });
}
