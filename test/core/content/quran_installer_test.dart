import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/content/quran_installer.dart';
import 'package:noor/core/content/registry_seed.dart';
import 'package:noor/core/content/tanzil_constants.dart';
import 'package:noor/core/database/app_database.dart';
import 'package:noor/features/quran/data/quran_repository.dart';
import 'package:noor/features/quran/data/surah_names.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  final text = File(tanzilAssetPath).readAsStringSync();

  Future<Database> open() =>
      AppDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);

  Future<int> ayahCount(Database db) async =>
      (await db.rawQuery('SELECT COUNT(*) AS c FROM quran_ayah')).first['c']!
          as int;

  Future<void> clearTanzil(Database db) => db.update(
    'content_licence',
    {
      'verification_status': 'verified',
      'redistribution_allowed': 1,
      'offline_storage_allowed': 1,
    },
    where: 'id = ?',
    whereArgs: ['lic_tanzil'],
  );

  test('bundled file parses to 6236 verses with the known shape', () {
    final rows = parseTanzilText(text);
    expect(rows.length, 6236);
    expect((rows.first.surah, rows.first.ayah), (1, 1));
    expect((rows.last.surah, rows.last.ayah), (114, 6));
    expect(rows.where((r) => r.surah == 1).length, 7);
    expect(rows.where((r) => r.surah == 2).length, 286);
  });

  test('there are 114 surah names', () {
    expect(surahNames.length, 114);
    expect(surahNames.first, 'Al-Fatihah');
    expect(surahNames.last, 'An-Nas');
  });

  test('installer refuses while the licence is pending', () async {
    final db = await open();
    await seedContentRegistry(db);
    await expectLater(
      QuranInstaller.install(db, text),
      throwsA(isA<LicenceNotCleared>()),
    );
    expect(await ayahCount(db), 0);
    await db.close();
  });

  test('installer refuses a file that was changed', () async {
    final db = await open();
    await seedContentRegistry(db);
    await clearTanzil(db);
    await expectLater(
      QuranInstaller.install(db, text.replaceFirst('1|1|', '1|1| ')),
      throwsA(isA<ChecksumMismatch>()),
    );
    expect(await ayahCount(db), 0);
    await db.close();
  });

  test('installs once the licence is verified, and is repeatable', () async {
    final db = await open();
    await seedContentRegistry(db);
    await clearTanzil(db);

    await QuranInstaller.install(db, text);
    await QuranInstaller.install(db, text);
    expect(await ayahCount(db), 6236);
    expect(await QuranInstaller.isInstalled(db), isTrue);

    final repo = QuranRepository(db);
    expect((await repo.surahs()).length, 114);
    expect((await repo.ayahs(1)).length, 7);
    expect(await repo.bismillah(), isNotNull);
    await db.close();
  });

  test(
    'preserves every source verse exactly through SQLite and repository',
    () async {
      final db = await open();
      await seedContentRegistry(db);
      await clearTanzil(db);
      await QuranInstaller.install(db, text);

      final expected = parseTanzilText(text);
      final stored = await db.query(
        'quran_ayah',
        columns: ['surah', 'ayah', 'text', 'source_id'],
        orderBy: 'surah, ayah',
      );
      expect(stored, hasLength(expected.length));
      for (var i = 0; i < expected.length; i++) {
        final source = expected[i];
        final row = stored[i];
        final reference = '${source.surah}:${source.ayah}';
        expect(row['surah'], source.surah, reason: 'surah $reference');
        expect(row['ayah'], source.ayah, reason: 'ayah $reference');
        expect(row['text'], source.text, reason: 'Arabic text $reference');
        expect(row['source_id'], tanzilSourceId, reason: 'source $reference');
      }

      final repository = QuranRepository(db);
      for (var surah = 1; surah <= 114; surah++) {
        final expectedTexts = expected
            .where((row) => row.surah == surah)
            .map((row) => row.text)
            .toList();
        final actualTexts = (await repository.ayahs(surah))
            .map((ayah) => ayah.text)
            .toList();
        expect(actualTexts, expectedTexts, reason: 'repository surah $surah');
      }
      await db.close();
    },
  );

  test('detects and repairs a changed Quran harakah in the database', () async {
    final db = await open();
    await seedContentRegistry(db);
    await clearTanzil(db);
    await QuranInstaller.install(db, text);

    // Change one kasrah to a fathah while keeping the verse count and
    // installed-version metadata untouched.
    final changed = await db.rawUpdate(
      "UPDATE quran_ayah SET text = REPLACE(text, 'ِ', 'َ') "
      'WHERE surah = 1 AND ayah = 2',
    );
    expect(changed, 1);
    expect(await ayahCount(db), 6236);
    expect(await QuranInstaller.isInstalled(db), isFalse);

    await QuranInstaller.ensureInstalled(db, () async => text);
    expect(await QuranInstaller.isInstalled(db), isTrue);
    final firstSurah = await QuranRepository(db).ayahs(1);
    expect(firstSurah[1].text, parseTanzilText(text)[1].text);
    await db.close();
  });
}
