import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/content/tafseer_blocks_installer.dart';
import 'package:noor/core/content/tafseer_blocks_pack_file.dart';
import 'package:noor/core/database/app_database.dart';
import 'package:noor/features/quran/data/tafseer_blocks_repository.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _asset = 'tools/content_sources/tafseer/quranenc_urdu_saadi.json';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  test('Urdu Saadi Tafseer is bundled as an offline source for all Surahs',
      () async {
    final raw = await rootBundle.loadString(_asset);
    final pack = parseTafseerBlocksPack(raw);

    expect(pack.id, 'quranenc_urdu_saadi_ur');
    expect(pack.sourceId, 'quranenc_urdu_saadi_ur');
    expect(pack.language, 'ur');
    expect(pack.blocks, hasLength(7150));
    expect(
      pack.blocks.map((block) => block.surah).toSet(),
      equals(Set<int>.from(List<int>.generate(114, (i) => i + 1))),
    );
  });

  test('bundled personal install is local and does not clear licence status',
      () async {
    final raw = await rootBundle.loadString(_asset);
    final db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    addTearDown(db.close);

    expect(
      await TafseerBlocksInstaller.install(db, raw, allowUncleared: true),
      isTrue,
    );

    final licences = await db.query(
      'content_licence',
      columns: [
        'verification_status',
        'redistribution_allowed',
        'offline_storage_allowed',
      ],
      where: 'source_id = ?',
      whereArgs: ['quranenc_urdu_saadi_ur'],
    );
    final licence = licences.single;
    expect(licence['verification_status'], 'licence_pending');
    expect(licence['redistribution_allowed'], isNot(1));
    expect(licence['offline_storage_allowed'], isNot(1));

    final repository = TafseerBlocksRepository(db);
    final packs = await repository.packs();
    expect(packs.single.id, 'quranenc_urdu_saadi_ur');
    expect(packs.single.blockCount, 7150);
    expect(
      await repository.forAyah('quranenc_urdu_saadi_ur', 1, 1),
      isNotEmpty,
    );
  });

  test('bundled Tafseer installation is idempotent', () async {
    final raw = await rootBundle.loadString(_asset);
    final db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    addTearDown(db.close);

    expect(
      await TafseerBlocksInstaller.install(db, raw, allowUncleared: true),
      isTrue,
    );
    expect(
      await TafseerBlocksInstaller.install(db, raw, allowUncleared: true),
      isFalse,
    );
    expect(
      Sqflite.firstIntValue(
        await db.rawQuery(
          "SELECT COUNT(*) FROM tafseer_block_pack "
          "WHERE id = 'quranenc_urdu_saadi_ur'",
        ),
      ),
      1,
    );
  });
}
