import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/content/quran_installer.dart' show LicenceNotCleared;
import 'package:noor/core/content/tafseer_blocks_installer.dart';
import 'package:noor/core/content/tafseer_pack_installer.dart'
    show TafseerSourceMismatch;
import 'package:noor/core/database/app_migrations.dart';
import 'package:noor/core/database/migration.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

String _pack({
  String id = 'p1',
  String source = 's1',
  String sha = 'sha-1',
  int n = 3,
}) => jsonEncode({
  'format': 'noor-tafseer-blocks-pack',
  'v': 1,
  'id': id,
  'sourceId': source,
  'publisher': 'Test publisher',
  'title': 'Test pack',
  'author': 'Test author',
  'language': 'ur',
  'attribution': 'Test attribution',
  'rawSha256': sha,
  'blockCount': n,
  'blocks': [
    for (var i = 1; i <= n; i++)
      {
        'id': i,
        'surah': 1,
        'ayahStart': i,
        'ayahEnd': i,
        'type': 'ayah',
        'text': 't$i',
      },
  ],
});

void main() {
  setUpAll(sqfliteFfiInit);

  late Database db;
  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await applyMigrations(db, appMigrations, from: 0, to: 8);
  });
  tearDown(() => db.close());

  Future<int> count(String sql, [List<Object?>? args]) async =>
      (await db.rawQuery(sql, args)).first.values.first! as int;

  test('an uncleared source is refused and nothing is written', () async {
    await expectLater(
      TafseerBlocksInstaller.install(db, _pack(), allowUncleared: false),
      throwsA(isA<LicenceNotCleared>()),
    );
    expect(await count('SELECT COUNT(*) FROM tafseer_block_pack'), 0);
    expect(await count('SELECT COUNT(*) FROM tafseer_block'), 0);
    expect(
      await count("SELECT COUNT(*) FROM content_source WHERE id = 's1'"),
      0,
    );
  });

  test(
    'personal install writes the pack, stays licence_pending, skips repeats',
    () async {
      expect(
        await TafseerBlocksInstaller.install(db, _pack(), allowUncleared: true),
        isTrue,
      );
      expect(await count('SELECT COUNT(*) FROM tafseer_block'), 3);
      final lic = await db.query('content_licence', where: "source_id = 's1'");
      expect(lic.single['verification_status'], 'licence_pending');
      expect(
        await db
            .query('content_source', where: "id = 's1'")
            .then((r) => r.single['category']),
        'tafseer',
      );
      expect(
        await TafseerBlocksInstaller.install(db, _pack(), allowUncleared: true),
        isFalse,
      );
      // A changed file replaces the pack.
      expect(
        await TafseerBlocksInstaller.install(
          db,
          _pack(sha: 'sha-2', n: 2),
          allowUncleared: true,
        ),
        isTrue,
      );
      expect(await count('SELECT COUNT(*) FROM tafseer_block'), 2);
    },
  );

  test('a source that exists with another category is refused', () async {
    await db.insert('content_source', {
      'id': 's1',
      'name': 'x',
      'category': 'hadith',
    });
    await expectLater(
      TafseerBlocksInstaller.install(db, _pack(), allowUncleared: true),
      throwsA(isA<TafseerSourceMismatch>()),
    );
    expect(await count('SELECT COUNT(*) FROM tafseer_block_pack'), 0);
  });

  test(
    'a verified, permitted source installs without allowUncleared',
    () async {
      await db.insert('content_source', {
        'id': 's1',
        'name': 'x',
        'category': 'tafseer',
      });
      await db.insert('content_licence', {
        'id': 'lic_s1',
        'source_id': 's1',
        'verification_status': 'verified',
        'redistribution_allowed': 1,
        'offline_storage_allowed': 1,
      });
      expect(
        await TafseerBlocksInstaller.install(
          db,
          _pack(),
          allowUncleared: false,
        ),
        isTrue,
      );
    },
  );

  test('a folder: one bad file does not block a good one', () async {
    final dir = Directory.systemTemp.createTempSync('blocks_');
    addTearDown(() => dir.deleteSync(recursive: true));
    File('${dir.path}/a_bad.json').writeAsStringSync('{"format":"nope"}');
    File('${dir.path}/b_good.json').writeAsStringSync(_pack());
    final r = await TafseerBlocksInstaller.installFolder(
      db,
      dir,
      allowUncleared: true,
    );
    expect([for (final x in r) x.ok], [false, true]);
    expect(await count('SELECT COUNT(*) FROM tafseer_block'), 3);
  });
}
