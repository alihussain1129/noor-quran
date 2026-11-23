import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/hadith/data/hadith_store.dart';
import 'package:noor/features/wallpaper_studio/data/hadith_db_source.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_settings.dart';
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
  final rows = [
    ['1', 1.0, 1, 1, 'reference', ' a '],
    ['299', 299.0, 6, null, 'range', 'b'],
    ['521', 521.0, null, null, null, 'c'],
  ];
  for (final r in rows) {
    await db.insert('hadith', {
      'id': r[0],
      'sort': r[1],
      'book': r[2],
      'hno': r[3],
      'book_source': r[4],
      'ar': r[5],
      'ar_search': r[5],
    });
  }
  for (final e in meta.entries) {
    await db.insert('meta', {'key': e.key, 'value': e.value});
  }
  await db.close();
  return (await HadithStore.open(path, factory: databaseFactoryFfi))!;
}

void main() {
  sqfliteFfiInit();
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('noor_hds_'));
  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  test('a fixture gives no library', () async {
    final s = await _make(dir, 'a', {
      'collection': 'TEST FIXTURE (not hadith)',
      'kind': 'fixture',
      'termsConfirmed': 'true',
    });
    expect(await loadProductionHadithFromDb(store: s), isNull);
  });

  test('a candidate and an unmarked database give no library', () async {
    final c = await _make(dir, 'b', {
      'collection': 'Sahih al-Bukhari',
      'kind': 'candidate',
      'termsConfirmed': 'false',
    });
    expect(await loadProductionHadithFromDb(store: c), isNull);
    final u = await _make(dir, 'c', {
      'collection': 'Sahih al-Bukhari',
      'termsConfirmed': 'true',
    });
    expect(await loadProductionHadithFromDb(store: u), isNull);
  });

  test(
    'a verified database gives an Arabic-only, terms-checked library',
    () async {
      final s = await _make(dir, 'd', {
        'collection': 'Sahih al-Bukhari',
        'kind': 'verified',
        'termsConfirmed': 'true',
      });
      final lib = (await loadProductionHadithFromDb(store: s))!;
      expect(lib.items, hasLength(3));
      expect(lib.termsChecked, isTrue);
      expect(lib.byId('1')!.ar!.text, ' a '); // exactly as stored
      expect(lib.byId('1')!.ar!.grade, '');
      expect(lib.byId('1')!.ur, isNull);
      expect(lib.arabicPool().map((c) => c.id), ['1', '299', '521']);
      expect(lib.pool(TranslationLang.urdu), isEmpty);
      expect(lib.pool(TranslationLang.english), isEmpty);
    },
  );

  test('references use only what the source gave', () async {
    final s = await _make(dir, 'e', {
      'collection': 'Sahih al-Bukhari',
      'kind': 'verified',
      'termsConfirmed': 'true',
    });
    final lib = (await loadProductionHadithFromDb(store: s))!;
    expect(lib.byId('1')!.reference, 'Sahih al-Bukhari 1 (Book 1, no. 1)');
    expect(
      lib.byId('299')!.reference,
      'Sahih al-Bukhari 299',
    ); // book derived: not shown
    expect(lib.byId('521')!.reference, 'Sahih al-Bukhari 521');
  });
}
