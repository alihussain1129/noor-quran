import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/hadith/data/hadith_store.dart';
import 'package:noor/features/hadith/presentation/hadith_search_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Synthetic word only. Not hadith.
const _kitab = '\u0643\u0650\u062A\u064E\u0627\u0628';

Future<HadithStore> _make(Directory dir, int n) async {
  final path = '${dir.path}/p.db';
  final db = await databaseFactoryFfi.openDatabase(path);
  await db.execute(
    'CREATE TABLE hadith(id TEXT PRIMARY KEY, sort REAL NOT NULL, book INTEGER, '
    'hno INTEGER, book_source TEXT, ar TEXT NOT NULL, ar_search TEXT NOT NULL)',
  );
  await db.execute(
    'CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT NOT NULL)',
  );
  final b = db.batch();
  for (var i = 1; i <= n; i++) {
    b.insert('hadith', {
      'id': '$i',
      'sort': i.toDouble(),
      'book': 1,
      'hno': i,
      'book_source': 'reference',
      'ar': _kitab,
      'ar_search': normalizeArabicForSearch(_kitab),
    });
  }
  b.insert('meta', {'key': 'collection', 'value': 'Test collection'});
  b.insert('meta', {'key': 'termsConfirmed', 'value': 'true'});
  await b.commit(noResult: true);
  await db.close();
  return (await HadithStore.open(path, factory: databaseFactoryFfi))!;
}

void main() {
  sqfliteFfiInit();
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('noor_hpage_'));
  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('store paging gives every row once, in order', () async {
    final s = await _make(dir, 100);
    final seen = <String>[];
    var offset = 0;
    while (true) {
      final page = await s.search(
        '\u0643\u062A\u0627\u0628',
        limit: 40,
        offset: offset,
      );
      seen.addAll(page.map((r) => r.id));
      if (page.length < 40) break;
      offset += 40;
    }
    expect(seen.length, 100);
    expect(seen.toSet().length, 100);
    expect(seen.first, '1');
    expect(seen.last, '100');
    await s.close();
  });

  testWidgets('scrolling loads the next page', (t) async {
    final s = (await t.runAsync(() => _make(dir, 100)))!;
    await t.pumpWidget(MaterialApp(home: HadithSearchScreen(store: s)));
    await t.enterText(find.byType(TextField), '\u0643\u062A\u0627\u0628');
    await t.pump(const Duration(milliseconds: 300));
    for (var i = 0; i < 5; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('Hadith 1 · Book 1, no. 1'), findsOneWidget);
    expect(find.text('Hadith 90 · Book 1, no. 90'), findsNothing);
    for (var k = 0; k < 6; k++) {
      await t.drag(find.byType(ListView), const Offset(0, -3000));
      for (var i = 0; i < 4; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await t.pump(const Duration(milliseconds: 50));
      }
    }
    expect(find.text('Hadith 100 · Book 1, no. 100'), findsOneWidget);
    await t.runAsync(s.close);
  });

  test('real database search speed', () async {
    final path = Platform.environment['HADITH_DB'];
    if (path == null) return;
    final s = (await HadithStore.open(path, factory: databaseFactoryFfi))!;
    final sw = Stopwatch()..start();
    for (final q in [
      '\u0627\u0644\u0644\u0647',
      '\u0627\u0644\u0635\u0644\u0627\u0629',
    ]) {
      await s.search(q, limit: 40);
    }
    sw.stop();
    // ignore: avoid_print
    print('2 real searches took ${sw.elapsedMilliseconds} ms');
    expect(sw.elapsedMilliseconds, lessThan(2000));
    await s.close();
  }, skip: Platform.environment['HADITH_DB'] == null ? 'set HADITH_DB' : false);
}
