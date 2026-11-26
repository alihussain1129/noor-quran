import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/content/tafseer_prebuilt_builder.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// All text is fake on purpose. None of it is tafseer.
Map<String, Object?> _pack({
  List<Map<String, Object?>>? blocks,
  Map<String, Object?> extra = const {},
  List<String> drop = const [],
}) {
  final b =
      blocks ??
      [
        {
          'id': 1,
          'surah': 1,
          'ayahStart': 0,
          'ayahEnd': 0,
          'type': 'intro',
          'text': 'intro',
        },
        for (var i = 1; i <= 3; i++)
          {
            'id': i + 1,
            'surah': 1,
            'ayahStart': i,
            'ayahEnd': i,
            'type': 'ayah',
            'text': 'متن $i',
          },
      ];
  final m = <String, Object?>{
    'format': 'noor-tafseer-blocks-pack',
    'v': 1,
    'id': 'p1',
    'sourceId': 's1',
    'title': 'Test pack',
    'author': 'Test author',
    'language': 'ur',
    'attribution': 'Test attribution',
    'rawSha256': 'a' * 64,
    'blockCount': b.length,
    'blocks': b,
    ...extra,
  };
  for (final k in drop) {
    m.remove(k);
  }
  return m;
}

void main() {
  setUpAll(sqfliteFfiInit);

  late Directory dir;
  late String out;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('prebuilt_');
    out = '${dir.path}/out/t.db';
  });
  tearDown(() => dir.deleteSync(recursive: true));

  File write(Object? json, {bool raw = false}) {
    final f = File('${dir.path}/src.json');
    f.writeAsStringSync(raw ? json! as String : jsonEncode(json));
    return f;
  }

  Future<PrebuiltBuildReport> build(
    File src, {
    int? count,
    String? sourceId,
    bool full = false,
  }) => buildPrebuiltTafseerDb(
    factory: databaseFactoryFfi,
    source: src,
    outPath: out,
    expectedBlockCount: count,
    expectedSourceId: sourceId,
    requireFullCoverage: full,
  );

  Matcher refused(String part) => throwsA(
    isA<PrebuiltBuildException>().having(
      (e) => e.problems.join('\n'),
      'problems',
      contains(part),
    ),
  );

  test('surah ayah table is the 114 surahs and 6,236 ayat', () {
    expect(surahAyahCounts.length, 114);
    expect(surahAyahCounts.reduce((a, b) => a + b), 6236);
  });

  test('a valid pack builds a verified database and manifest', () async {
    final r = await build(write(_pack()), count: 4, sourceId: 's1');
    expect(r.blockCount, 4);
    expect(r.schemaVersion, 1);
    expect(r.dbSha256, hasLength(64));
    expect(File(out).existsSync(), isTrue);
    expect(File('$out.tmp').existsSync(), isFalse);
    expect(File('$out.manifest.json').existsSync(), isTrue);

    final db = await databaseFactoryFfi.openDatabase(out);
    addTearDown(db.close);
    final rows = await db.query('tafseer_block', orderBy: 'pos');
    expect([for (final x in rows) x['block_id']], [1, 2, 3, 4]);
    expect(rows[1]['text'], 'متن 1');
    expect(rows[1]['pack_id'], 'p1');
    final pack = await db.query('tafseer_block_pack');
    expect(pack.single['raw_sha256'], 'a' * 64);
    expect(pack.single['attribution'], 'Test attribution');
  });

  test('building twice gives the same content and manifest', () async {
    final src = write(_pack());
    final a = await build(src);
    final manifestA = File('$out.manifest.json').readAsStringSync();
    final b = await build(src);
    expect(b.blockCount, a.blockCount);
    expect(b.sourceFileSha256, a.sourceFileSha256);
    expect(
      File('$out.manifest.json').readAsStringSync().contains('dbSha256'),
      isTrue,
    );
    expect(manifestA, isNotEmpty);
  });

  test('a relative output path is written where it says', () async {
    const rel = 'build/prebuilt_relative_path_test/t.db';
    addTearDown(() {
      final d = Directory('build/prebuilt_relative_path_test');
      if (d.existsSync()) d.deleteSync(recursive: true);
    });
    final r = await buildPrebuiltTafseerDb(
      factory: databaseFactoryFfi,
      source: write(_pack()),
      outPath: rel,
      requireFullCoverage: false,
    );
    expect(File(rel).existsSync(), isTrue);
    expect(File('$rel.tmp').existsSync(), isFalse);
    expect(File(r.dbPath).existsSync(), isTrue);
  });

  test('invalid JSON is refused and writes nothing', () async {
    await expectLater(
      build(write('{nope', raw: true)),
      refused('Not valid JSON'),
    );
    expect(File(out).existsSync(), isFalse);
  });

  test('missing required metadata is refused', () async {
    await expectLater(build(write(_pack(drop: ['title']))), refused('title'));
  });

  test('a wrong blockCount is refused', () async {
    await expectLater(
      build(write(_pack(extra: {'blockCount': 99}))),
      refused('blockCount'),
    );
  });

  test('a wrong expected block count is refused', () async {
    await expectLater(
      build(write(_pack()), count: 7150),
      refused('expected 7150'),
    );
  });

  test('a wrong source id is refused', () async {
    await expectLater(
      build(write(_pack()), sourceId: 'other'),
      refused('sourceId'),
    );
  });

  test('an invalid surah is refused', () async {
    final blocks = [
      {
        'id': 1,
        'surah': 115,
        'ayahStart': 1,
        'ayahEnd': 1,
        'type': 'a',
        'text': 'x',
      },
    ];
    await expectLater(
      build(write(_pack(blocks: blocks))),
      refused('surah 115'),
    );
  });

  test('an ayah beyond the surah length is refused', () async {
    final blocks = [
      {
        'id': 1,
        'surah': 1,
        'ayahStart': 1,
        'ayahEnd': 8,
        'type': 'a',
        'text': 'x',
      },
    ];
    await expectLater(
      build(write(_pack(blocks: blocks))),
      refused('exceeds surah 1'),
    );
  });

  test('every bad block is listed, not just the first', () async {
    final blocks = [
      {
        'id': 1,
        'surah': 1,
        'ayahStart': 1,
        'ayahEnd': 9,
        'type': 'a',
        'text': 'x',
      },
      {
        'id': 2,
        'surah': 112,
        'ayahStart': 1,
        'ayahEnd': 5,
        'type': 'a',
        'text': 'x',
      },
    ];
    await expectLater(
      build(write(_pack(blocks: blocks))),
      throwsA(
        isA<PrebuiltBuildException>().having(
          (e) => e.problems.length,
          'count',
          2,
        ),
      ),
    );
  });

  test('duplicate block ids are refused', () async {
    final blocks = [
      {
        'id': 1,
        'surah': 1,
        'ayahStart': 1,
        'ayahEnd': 1,
        'type': 'a',
        'text': 'x',
      },
      {
        'id': 1,
        'surah': 1,
        'ayahStart': 2,
        'ayahEnd': 2,
        'type': 'a',
        'text': 'y',
      },
    ];
    await expectLater(
      build(write(_pack(blocks: blocks))),
      refused('Duplicate block id'),
    );
  });

  test('a malformed rawSha256 is refused', () async {
    await expectLater(
      build(write(_pack(extra: {'rawSha256': 'xyz'}))),
      refused('rawSha256'),
    );
  });

  test('full coverage is enforced when requested', () async {
    await expectLater(
      build(write(_pack()), full: true),
      refused('have no tafseer text'),
    );
  });

  test('a refused build leaves an existing database untouched', () async {
    File(out)
      ..createSync(recursive: true)
      ..writeAsStringSync('existing');
    await expectLater(
      build(write('{nope', raw: true)),
      throwsA(isA<PrebuiltBuildException>()),
    );
    expect(File(out).readAsStringSync(), 'existing');
  });

  test('blocks with empty text are stored as given and counted', () async {
    final blocks = [
      {
        'id': 1,
        'surah': 1,
        'ayahStart': 1,
        'ayahEnd': 1,
        'type': 'a',
        'text': '',
      },
      {
        'id': 2,
        'surah': 1,
        'ayahStart': 2,
        'ayahEnd': 2,
        'type': 'a',
        'text': 'y',
      },
    ];
    final r = await build(write(_pack(blocks: blocks)));
    expect(r.emptyTextBlocks, 1);
    expect(r.blockCount, 2);
  });
}
