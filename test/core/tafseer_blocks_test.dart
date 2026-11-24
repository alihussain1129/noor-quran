import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/content/tafseer_blocks_pack_file.dart';
import 'package:noor/core/database/app_migrations.dart';
import 'package:noor/core/database/migration_v8.dart';
import 'package:noor/features/quran/data/tafseer_blocks_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Map<String, Object?> _block(
  int id,
  int s,
  int a,
  int b,
  String type,
  String text,
) => {
  'id': id,
  'surah': s,
  'ayahStart': a,
  'ayahEnd': b,
  'type': type,
  'text': text,
};

Map<String, Object?> _pack({List<Map<String, Object?>>? blocks, int? count}) {
  final bl =
      blocks ??
      [
        _block(1, 1, 1, 5, 'passage', 'passage 1-5'),
        _block(2, 1, 1, 1, 'ayah', 'ayah one'),
        _block(3, 1, 2, 2, 'ayah', 'ayah two'),
        _block(4, 1, 2, 2, 'continuation', 'ayah two more'),
        _block(5, 1, 3, 3, 'ayah', '   '),
        _block(6, 1, 0, 0, 'intro', 'sura intro'),
        _block(7, 2, 1, 1, 'ayah', 'other sura'),
      ];
  return {
    'format': tafseerBlocksFormat,
    'v': 1,
    'id': 'p1',
    'sourceId': 's1',
    'title': 'Test pack',
    'author': 'Test author',
    'translator': null,
    'language': 'ur',
    'version': '1.0.0',
    'sourceLastUpdate': 1785148809,
    'attribution': 'Test attribution',
    'blockCount': count ?? bl.length,
    'blocks': bl,
  };
}

String _json(Map<String, Object?> m) => jsonEncode(m);

void main() {
  setUpAll(sqfliteFfiInit);

  group('parser', () {
    test('accepts overlapping ranges and keeps text exactly', () {
      final p = parseTafseerBlocksPack(_json(_pack()));
      expect(p.blocks.length, 7);
      expect(p.blocks[4].text, '   ');
      expect(p.blocks[4].hasText, isFalse);
      expect(p.blocks[5].isSuraLevel, isTrue);
      expect(p.sourceLastUpdate, '1785148809');
      expect(p.translator, isNull);
    });

    test('rejects malformed packs whole', () {
      void bad(String s) =>
          expect(() => parseTafseerBlocksPack(s), throwsFormatException);
      bad('not json');
      bad('[]');
      bad(_json({..._pack(), 'format': 'other'}));
      bad(_json({..._pack(), 'v': 2}));
      bad(_json(_pack(count: 99)));
      bad(_json(_pack(blocks: [])));
      bad(_json(_pack(blocks: [_block(1, 1, 3, 2, 't', 'x')])));
      bad(_json(_pack(blocks: [_block(1, 115, 1, 1, 't', 'x')])));
      bad(
        _json(
          _pack(
            blocks: [
              _block(1, 1, 1, 1, 't', 'x'),
              _block(1, 1, 2, 2, 't', 'y'),
            ],
          ),
        ),
      );
      bad(_json({..._pack(), 'title': ''}));
    });
  });

  group('repository', () {
    late Database db;
    late TafseerBlocksRepository repo;

    setUp(() async {
      db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      await migrationV8(db);
      repo = TafseerBlocksRepository(db);
      await repo.install(parseTafseerBlocksPack(_json(_pack())));
    });
    tearDown(() => db.close());

    test(
      'an ayah gets the passage and its commentary, in source order',
      () async {
        final r = await repo.forAyah('p1', 1, 2);
        expect([for (final b in r) b.id], [1, 3, 4]);
        expect([for (final b in await repo.forAyah('p1', 1, 1)) b.id], [1, 2]);
        expect([for (final b in await repo.forAyah('p1', 1, 5)) b.id], [1]);
      },
    );

    test(
      'empty blocks are stored but not shown; sura-level stays apart',
      () async {
        expect(await repo.forAyah('p1', 1, 3).then((r) => r.map((b) => b.id)), [
          1,
        ]);
        final stored = await db.rawQuery(
          'SELECT COUNT(*) AS c FROM tafseer_block WHERE pack_id = ?',
          ['p1'],
        );
        expect(stored.first['c'], 7);
        expect([for (final b in await repo.forSurah('p1', 1)) b.id], [6]);
        expect(await repo.forSurah('p1', 2), isEmpty);
      },
    );

    test('other suras and unknown packs return nothing', () async {
      expect([for (final b in await repo.forAyah('p1', 2, 1)) b.id], [7]);
      expect(await repo.forAyah('nope', 1, 1), isEmpty);
    });

    test('reinstalling replaces, removing deletes', () async {
      await repo.install(
        parseTafseerBlocksPack(
          _json(_pack(blocks: [_block(9, 1, 1, 1, 'ayah', 'new')])),
        ),
      );
      expect([for (final b in await repo.forAyah('p1', 1, 1)) b.id], [9]);
      final info = (await repo.packs()).single;
      expect((info.id, info.blockCount, info.isRtl), ('p1', 1, true));
      await repo.remove('p1');
      expect(await repo.packs(), isEmpty);
      expect(await repo.forAyah('p1', 1, 1), isEmpty);
    });
  });

  test('migration v8 is registered', () {
    expect(appMigrations.any((m) => m.version == 8), isTrue);
  });
}
