import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/hadith/data/hadith_store.dart';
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
  await db.insert('hadith', {
    'id': '1',
    'sort': 1.0,
    'book': 1,
    'hno': 1,
    'book_source': 'reference',
    'ar': 'x',
    'ar_search': 'x',
  });
  for (final e in meta.entries) {
    await db.insert('meta', {'key': e.key, 'value': e.value});
  }
  await db.close();
  return (await HadithStore.open(path, factory: databaseFactoryFfi))!;
}

void main() {
  sqfliteFfiInit();
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('noor_guard_'));
  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('the existing fixture (confirmed, no kind) is not eligible', () async {
    final s = await _make(dir, 'a', {
      'collection': 'TEST FIXTURE (not hadith)',
      'termsConfirmed': 'true',
    });
    expect(s.isFixture, isTrue);
    expect(s.isProductionEligible, isFalse);
    expect(await s.eligibleIds(), isEmpty);
    expect(await s.page(), hasLength(1)); // the tab can still show it
    await s.close();
  });

  test(
    'a fixture kind is rejected even when verified wording is used',
    () async {
      final s = await _make(dir, 'b', {
        'collection': 'Anything',
        'kind': 'fixture',
        'termsConfirmed': 'true',
      });
      expect(s.isProductionEligible, isFalse);
      expect(await s.eligibleIds(), isEmpty);
      await s.close();
    },
  );

  test('"verified" with a fixture name is still rejected', () async {
    final s = await _make(dir, 'c', {
      'collection': 'TEST FIXTURE (not hadith)',
      'kind': 'verified',
      'termsConfirmed': 'true',
    });
    expect(s.isProductionEligible, isFalse);
    await s.close();
  });

  test('an unverified candidate is not eligible', () async {
    final s = await _make(dir, 'd', {
      'collection': 'Sahih al-Bukhari',
      'kind': 'candidate',
      'termsConfirmed': 'false',
    });
    expect(s.isProductionEligible, isFalse);
    expect(await s.eligibleIds(), isEmpty);
    await s.close();
  });

  test('confirmed terms alone are not enough without kind verified', () async {
    final s = await _make(dir, 'e', {
      'collection': 'Sahih al-Bukhari',
      'termsConfirmed': 'true',
    });
    expect(s.isProductionEligible, isFalse);
    await s.close();
  });

  test('verified, confirmed, non-fixture is eligible', () async {
    final s = await _make(dir, 'f', {
      'collection': 'Sahih al-Bukhari',
      'kind': 'verified',
      'termsConfirmed': 'true',
    });
    expect(s.isProductionEligible, isTrue);
    expect(await s.eligibleIds(), ['1']);
    await s.close();
  });

  test('nothing in assets/hadith looks like fixture content', () {
    final assets = Directory('assets/hadith');
    if (!assets.existsSync()) return;
    for (final f in assets.listSync(recursive: true).whereType<File>()) {
      final bytes = f.readAsBytesSync();
      final text = String.fromCharCodes(bytes.where((b) => b < 128));
      expect(
        text.toUpperCase().contains('TEST FIXTURE'),
        isFalse,
        reason: 'fixture content found in ${f.path}',
      );
    }
  });
}
