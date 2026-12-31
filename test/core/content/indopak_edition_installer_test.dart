import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/content/indopak_edition_installer.dart';
import 'package:noor/core/content/registry_seed.dart';
import 'package:noor/core/content/script_editions.dart';
import 'package:noor/core/content/tanzil_constants.dart';
import 'package:noor/core/database/app_database.dart';
import 'package:noor/features/quran/data/surah_meta_data.dart';
import 'package:noor/features/quran/data/quran_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  Future<Database> open() async {
    final db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    addTearDown(db.close);
    await seedContentRegistry(db);
    await seedScriptEditions(db);
    return db;
  }

  List<IndopakAyahRecord> completeEdition() => [
    for (var surah = 1; surah <= surahMetaData.length; surah++)
      for (var ayah = 1; ayah <= surahMetaData[surah - 1].ayahs; ayah++)
        IndopakAyahRecord(
          surah: surah,
          ayah: ayah,
          text: 'IndoPak $surah:$ayah',
        ),
  ];

  test('installs complete IndoPak text separately and preserves Uthmani', () async {
    final db = await open();
    final records = completeEdition();
    await IndopakEditionInstaller(db).install(
      records: records,
      expectedSha256: IndopakEditionInstaller.checksumFor(records),
      compatibleFontInstalled: false,
    );

    final installed = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM quran_ayah_edition WHERE edition_id = ?',
      [qfIndopakEditionId],
    );
    expect(installed.single['c'], tanzilExpectedVerses);

    final defaultRows = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM quran_ayah',
    );
    expect(defaultRows.single['c'], 0);

    final edition = await db.query(
      'script_edition',
      where: 'id = ?',
      whereArgs: [qfIndopakEditionId],
    );
    expect(edition.single['installed'], 0);

    final version = await db.query(
      'content_version',
      where: 'id = ?',
      whereArgs: [qfIndopakTextVersionId],
    );
    expect(version.single['installed'], 1);
    expect(version.single['checksum_sha256'], IndopakEditionInstaller.checksumFor(records));

    final readerRows = await QuranRepository(db).ayahsForEdition(
      1,
      qfIndopakEditionId,
    );
    expect(readerRows, hasLength(surahMetaData.first.ayahs));
    expect(readerRows.first.text, 'IndoPak 1:1');
  });

  test('rejects incomplete text before touching existing rows', () async {
    final db = await open();
    final records = completeEdition();
    await IndopakEditionInstaller(db).install(
      records: records,
      expectedSha256: IndopakEditionInstaller.checksumFor(records),
      compatibleFontInstalled: false,
    );

    await expectLater(
      IndopakEditionInstaller(db).install(
        records: records.take(records.length - 1).toList(),
        expectedSha256: List.filled(64, '0').join(),
        compatibleFontInstalled: true,
      ),
      throwsA(isA<FormatException>()),
    );

    final count = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM quran_ayah_edition WHERE edition_id = ?',
      [qfIndopakEditionId],
    );
    expect(count.single['c'], tanzilExpectedVerses);
  });
}
