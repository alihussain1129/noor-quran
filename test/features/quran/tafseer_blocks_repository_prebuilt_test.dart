import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/content/tafseer_blocks_pack_file.dart';
import 'package:noor/core/database/migration_v8.dart';
import 'package:noor/features/quran/data/tafseer_blocks_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// All text is fake on purpose. None of it is tafseer.
TafseerBlocksPack _pack(
  String id,
  String title,
  String text, {
  String? sourceId,
}) => parseTafseerBlocksPack(
      jsonEncode({
        'format': 'noor-tafseer-blocks-pack',
        'v': 1,
        'id': id,
        'sourceId': sourceId ?? 'src_$id',
        'title': title,
        'author': 'Test author',
        'language': 'ur',
        'attribution': 'Test attribution',
        'blockCount': 1,
        'blocks': [
          {
            'id': 1,
            'surah': 1,
            'ayahStart': 1,
            'ayahEnd': 1,
            'type': 'ayah',
            'text': text,
          },
        ],
      }),
    );

Future<Database> _open() => databaseFactoryFfi.openDatabase(
  inMemoryDatabasePath,
  options: OpenDatabaseOptions(
    singleInstance: false,
    version: 1,
    onCreate: (d, v) => migrationV8(d),
  ),
);

void main() {
  setUpAll(sqfliteFfiInit);

  late Database main;
  late Database pre;
  setUp(() async {
    main = await _open();
    pre = await _open();
  });
  tearDown(() async {
    await main.close();
    await pre.close();
  });

  test('the reviewed Urdu Saadi edition has a clear display title', () async {
    await TafseerBlocksRepository(pre).install(
      _pack(
        'quranenc_urdu_saadi_ur',
        'أردو',
        'test',
        sourceId: 'quranenc_urdu_saadi_ur',
      ),
    );
    final packs = await TafseerBlocksRepository(
      main,
      prebuilt: pre,
      prebuiltPackIds: {'quranenc_urdu_saadi_ur'},
    ).packs();
    expect(packs.single.title, "Tafsir al-Sa'di (Urdu)");
  });

  test('without a prebuilt database nothing changes', () async {
    final repo = TafseerBlocksRepository(main);
    await repo.install(_pack('m1', 'B main', 'main1'));
    expect((await repo.packs()).map((p) => p.id), ['m1']);
    expect((await repo.forAyah('m1', 1, 1)).single.text, 'main1');
  });

  test(
    'prebuilt packs are listed with the main ones, sorted by title',
    () async {
      await TafseerBlocksRepository(main)
          .install(_pack('m1', 'B main', 'main1'));
      await TafseerBlocksRepository(pre).install(_pack('pb', 'A pre', 'pre1'));
      final repo = TafseerBlocksRepository(
        main,
        prebuilt: pre,
        prebuiltPackIds: {'pb'},
      );
      expect((await repo.packs()).map((p) => p.id), ['pb', 'm1']);
    },
  );

  test('each pack is read from its own database', () async {
    await TafseerBlocksRepository(main).install(_pack('m1', 'B main', 'main1'));
    await TafseerBlocksRepository(pre).install(_pack('pb', 'A pre', 'pre1'));
    final repo = TafseerBlocksRepository(
      main,
      prebuilt: pre,
      prebuiltPackIds: {'pb'},
    );
    expect((await repo.forAyah('pb', 1, 1)).single.text, 'pre1');
    expect((await repo.forAyah('m1', 1, 1)).single.text, 'main1');
    expect((await repo.byAyahStart('pb', 1))[1]!.single.text, 'pre1');
  });

  test('a same-id pack in main is hidden by the prebuilt one', () async {
    await TafseerBlocksRepository(main).install(_pack('pb', 'Old', 'main-old'));
    await TafseerBlocksRepository(pre).install(_pack('pb', 'New', 'pre1'));
    final repo = TafseerBlocksRepository(
      main,
      prebuilt: pre,
      prebuiltPackIds: {'pb'},
    );
    final packs = await repo.packs();
    expect(packs.length, 1);
    expect(packs.single.title, 'New');
    expect((await repo.forAyah('pb', 1, 1)).single.text, 'pre1');
  });

  test('a prebuilt pack not in the allowed ids is not listed', () async {
    await TafseerBlocksRepository(pre).install(_pack('pb', 'A pre', 'pre1'));
    final repo = TafseerBlocksRepository(main, prebuilt: pre);
    expect(await repo.packs(), isEmpty);
  });
}
