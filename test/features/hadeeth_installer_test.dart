import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/content/quran_installer.dart' show LicenceNotCleared;
import 'package:noor/core/database/app_migrations.dart';
import 'package:noor/core/database/migration.dart';
import 'package:noor/features/hadith/data/hadeeth_installer.dart';
import 'package:noor/features/hadith/data/hadeeth_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<String> _fixture(Directory dir, String name, {String sha = 'a'}) async {
  final path = '${dir.path}/$name';
  final db = await databaseFactoryFfi.openDatabase(path);
  for (final s in const [
    'CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
    'CREATE TABLE category (id TEXT PRIMARY KEY, parent_id TEXT, sort INTEGER NOT NULL, hadeeths_count INTEGER, title_ur TEXT, title_ar TEXT, title_en TEXT)',
    'CREATE TABLE hadith (id TEXT PRIMARY KEY, sort INTEGER NOT NULL UNIQUE, reference TEXT, ar_search TEXT, ur_search TEXT)',
    'CREATE TABLE hadith_text (hadith_id TEXT NOT NULL, lang TEXT NOT NULL, title TEXT, hadeeth TEXT, intro TEXT, grade TEXT, attribution TEXT, explanation TEXT, hints_json TEXT, words_meanings_json TEXT, arabic_variant TEXT, PRIMARY KEY (hadith_id, lang))',
    'CREATE TABLE hadith_category (hadith_id TEXT NOT NULL, category_id TEXT NOT NULL, pos INTEGER NOT NULL, PRIMARY KEY (hadith_id, category_id))',
  ]) {
    await db.execute(s);
  }
  final meta = {
    'schema': hadeethSchemaName,
    'schemaVersion': hadeethSchemaVersion,
    'termsConfirmed': 'false',
    'source': 'Test source',
    'sourceUrl': 'https://example.test',
    'rawSha256': sha,
    'builtAtUtc': 'built-$sha',
    'collection': 'Test collection',
  };
  for (final e in meta.entries) {
    await db.insert('meta', {'key': e.key, 'value': e.value});
  }
  await db.insert('hadith', {
    'id': '1',
    'sort': 0,
    'reference': 'r',
    'ar_search': 'a',
    'ur_search': 'u',
  });
  await db.close();
  return path;
}

void main() {
  setUpAll(sqfliteFfiInit);

  late Database db;
  late Directory dir;
  late String dest;
  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await applyMigrations(db, appMigrations, from: 0, to: 8);
    dir = Directory.systemTemp.createTempSync('hadeeth_inst_');
    dest = '${dir.path}/out/hadeethenc.db';
  });
  tearDown(() async {
    await db.close();
    dir.deleteSync(recursive: true);
  });

  Future<int> count(String sql) async =>
      (await db.rawQuery(sql)).first.values.first! as int;

  test('uncleared: refused, nothing written, nothing copied', () async {
    final src = await _fixture(dir, 'in.db');
    await expectLater(
      HadeethInstaller.install(
        db,
        src,
        dest,
        allowUncleared: false,
        factory: databaseFactoryFfi,
      ),
      throwsA(isA<LicenceNotCleared>()),
    );
    expect(File(dest).existsSync(), isFalse);
    expect(
      await count(
        "SELECT COUNT(*) FROM content_source WHERE id = 'hadeethenc'",
      ),
      0,
    );
  });

  test(
    'personal install copies, stays pending, opens past the file flag',
    () async {
      final src = await _fixture(dir, 'in.db');
      Future<bool> run(String path) => HadeethInstaller.install(
        db,
        path,
        dest,
        allowUncleared: true,
        factory: databaseFactoryFfi,
      );
      expect(await run(src), isTrue);
      expect(
        (await db.query(
          'content_licence',
          where: "source_id = 'hadeethenc'",
        )).single['verification_status'],
        'licence_pending',
      );
      final plain = await HadeethStore.open(dest, factory: databaseFactoryFfi);
      expect(await plain!.count(), 0); // the file's own flag is still false
      await plain.close();
      final open = await HadeethStore.open(
        dest,
        factory: databaseFactoryFfi,
        cleared: true,
      );
      expect(await open!.count(), 1);
      await open.close();
      expect(await run(src), isFalse);
      expect(await run(await _fixture(dir, 'in2.db', sha: 'b')), isTrue);
    },
  );

  test('a bad file is rejected before the registry is touched', () async {
    final bad = '${dir.path}/bad.db';
    File(bad).writeAsStringSync('not a database');
    await expectLater(
      HadeethInstaller.install(
        db,
        bad,
        dest,
        allowUncleared: true,
        factory: databaseFactoryFfi,
      ),
      throwsA(isA<HadeethInvalidFile>()),
    );
    expect(await count('SELECT COUNT(*) FROM content_source'), 0);
  });

  test('a source id used by another category is refused', () async {
    await db.insert('content_source', {
      'id': 'hadeethenc',
      'name': 'x',
      'category': 'tafseer',
    });
    await expectLater(
      HadeethInstaller.install(
        db,
        await _fixture(dir, 'in.db'),
        dest,
        allowUncleared: true,
        factory: databaseFactoryFfi,
      ),
      throwsA(isA<HadeethSourceMismatch>()),
    );
  });

  test(
    'isCleared: never installed is false; pending depends on the flag',
    () async {
      expect(
        await HadeethInstaller.isCleared(db, allowUncleared: true),
        isFalse,
      );
      await HadeethInstaller.install(
        db,
        await _fixture(dir, 'in.db'),
        dest,
        allowUncleared: true,
        factory: databaseFactoryFfi,
      );
      expect(
        await HadeethInstaller.isCleared(db, allowUncleared: true),
        isTrue,
      );
      expect(
        await HadeethInstaller.isCleared(db, allowUncleared: false),
        isFalse,
      );
      await db.update('content_licence', {
        'verification_status': 'verified',
        'redistribution_allowed': 1,
        'offline_storage_allowed': 1,
      });
      expect(
        await HadeethInstaller.isCleared(db, allowUncleared: false),
        isTrue,
      );
    },
  );
}
