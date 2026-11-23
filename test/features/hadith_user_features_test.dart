import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/hadith/data/hadith_store.dart';
import 'package:noor/features/hadith/data/hadith_user_state.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<HadithStore> _make(
  Directory dir,
  String name,
  Map<String, String> meta,
) async {
  final path = '${dir.path}/$name.db';
  final db = await databaseFactoryFfi.openDatabase(path);
  await db.execute(
    'CREATE TABLE hadith(id TEXT PRIMARY KEY, sort REAL NOT NULL, book INTEGER, '
    'hno INTEGER, book_source TEXT, ar TEXT NOT NULL, ar_search TEXT NOT NULL)',
  );
  await db.execute(
    'CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT NOT NULL)',
  );
  for (final id in ['1', '2', '3']) {
    await db.insert('hadith', {
      'id': id,
      'sort': double.parse(id),
      'book': 1,
      'hno': int.parse(id),
      'book_source': 'reference',
      'ar': 'h$id',
      'ar_search': 'h$id',
    });
  }
  for (final e in meta.entries) {
    await db.insert('meta', {'key': e.key, 'value': e.value});
  }
  await db.close();
  return (await HadithStore.open(path, factory: databaseFactoryFfi))!;
}

const _verified = {
  'collection': 'Sahih al-Bukhari',
  'kind': 'verified',
  'termsConfirmed': 'true',
};

void main() {
  sqfliteFfiInit();
  late Directory dir;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('noor_user_');
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('previous and next follow reading order and stop at the ends', () async {
    final s = await _make(dir, 'a', _verified);
    expect(await s.adjacentId('1', next: false), isNull);
    expect(await s.adjacentId('1', next: true), '2');
    expect(await s.adjacentId('2', next: false), '1');
    expect(await s.adjacentId('3', next: true), isNull);
    await s.close();
  });

  test('an unconfirmed database gives no neighbours', () async {
    final s = await _make(dir, 'b', {
      'collection': 'Sahih al-Bukhari',
      'kind': 'candidate',
      'termsConfirmed': 'false',
    });
    expect(await s.adjacentId('1', next: true), isNull);
    await s.close();
  });

  test('daily hadith is deterministic per date and cycles', () async {
    final s = await _make(dir, 'c', _verified);
    expect((await s.dailyHadith(DateTime(1970, 1, 1)))!.id, '1');
    expect((await s.dailyHadith(DateTime(1970, 1, 2)))!.id, '2');
    expect((await s.dailyHadith(DateTime(1970, 1, 3)))!.id, '3');
    expect((await s.dailyHadith(DateTime(1970, 1, 4)))!.id, '1');
    // Time of day does not change the choice.
    expect((await s.dailyHadith(DateTime(1970, 1, 2, 23, 59)))!.id, '2');
    await s.close();
  });

  test('daily hadith never comes from a fixture or candidate', () async {
    final f = await _make(dir, 'd', {
      'collection': 'TEST FIXTURE (not hadith)',
      'termsConfirmed': 'true',
    });
    expect(await f.dailyHadith(DateTime(2026, 11, 23)), isNull);
    final c = await _make(dir, 'e', {
      'collection': 'Sahih al-Bukhari',
      'kind': 'candidate',
      'termsConfirmed': 'false',
    });
    expect(await c.dailyHadith(DateTime(2026, 11, 23)), isNull);
    await f.close();
    await c.close();
  });

  test('bookmarks toggle, keep newest first and persist', () async {
    final u = await HadithUserState.open('Sahih al-Bukhari');
    expect(await u.toggleBookmark('5'), isTrue);
    expect(await u.toggleBookmark('9'), isTrue);
    expect(u.bookmarks, ['9', '5']);
    expect(await u.toggleBookmark('9'), isFalse);
    final again = await HadithUserState.open('Sahih al-Bukhari');
    expect(again.bookmarks, ['5']);
    expect(again.isBookmarked('5'), isTrue);
  });

  test('reading position persists and collections stay separate', () async {
    final a = await HadithUserState.open('Sahih al-Bukhari');
    final f = await HadithUserState.open('TEST FIXTURE (not hadith)');
    expect(a.lastRead, isNull);
    await a.setLastRead('402.2');
    await f.toggleBookmark('1');
    final reopened = await HadithUserState.open('Sahih al-Bukhari');
    expect(reopened.lastRead, '402.2');
    expect(reopened.bookmarks, isEmpty);
    expect(f.lastRead, isNull);
  });
}
