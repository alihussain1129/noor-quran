import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/content/tafseer_prebuilt_builder.dart';
import 'package:noor/core/content/tafseer_prebuilt_loader.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// All text is fake on purpose. None of it is tafseer.
Map<String, Object?> _pack() => {
  'format': 'noor-tafseer-blocks-pack',
  'v': 1,
  'id': 'p1',
  'sourceId': 's1',
  'title': 'Test pack',
  'author': 'Test author',
  'language': 'ur',
  'attribution': 'Test attribution',
  'rawSha256': 'a' * 64,
  'blockCount': 2,
  'blocks': [
    {
      'id': 1,
      'surah': 1,
      'ayahStart': 1,
      'ayahEnd': 1,
      'type': 'ayah',
      'text': 'x1',
    },
    {
      'id': 2,
      'surah': 1,
      'ayahStart': 2,
      'ayahEnd': 2,
      'type': 'ayah',
      'text': 'x2',
    },
  ],
};

void main() {
  setUpAll(sqfliteFfiInit);

  late Directory dir;
  late Directory importDir;
  late String dbs;
  late Database appDb;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('loader_');
    importDir = Directory('${dir.path}/import')..createSync();
    dbs = '${dir.path}/databases';
    Directory(dbs).createSync();
    final json = File('${dir.path}/pack.json')
      ..writeAsStringSync(jsonEncode(_pack()));
    await buildPrebuiltTafseerDb(
      factory: databaseFactoryFfi,
      source: json,
      outPath: '${importDir.path}/t.db',
      requireFullCoverage: false,
    );
    appDb = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await appDb.execute('''
      CREATE TABLE content_licence (
        id TEXT PRIMARY KEY,
        source_id TEXT NOT NULL,
        verification_status TEXT NOT NULL,
        redistribution_allowed INTEGER,
        offline_storage_allowed INTEGER
      )
    ''');
  });

  tearDown(() async {
    await appDb.close();
    dir.deleteSync(recursive: true);
  });

  Future<void> licence({bool cleared = true}) =>
      appDb.insert('content_licence', {
        'id': 'lic_s1',
        'source_id': 's1',
        'verification_status': cleared ? 'verified' : 'licence_pending',
        'redistribution_allowed': cleared ? 1 : null,
        'offline_storage_allowed': cleared ? 1 : null,
      });

  Future<dynamic> load() => loadPrebuiltTafseer(
    factory: databaseFactoryFfi,
    appDb: appDb,
    importDir: importDir,
    databasesPath: dbs,
    sourceId: 's1',
    fileName: 't.db',
  );

  test('no file in the import folder gives null', () async {
    File('${importDir.path}/t.db').deleteSync();
    await licence();
    expect(await load(), isNull);
  });

  test('a pending licence gives null and writes nothing', () async {
    await licence(cleared: false);
    expect(await load(), isNull);
    expect(File('$dbs/prebuilt_t.db').existsSync(), isFalse);
  });

  test('a cleared licence opens the database', () async {
    await licence();
    final r = await load();
    expect(r, isNotNull);
    addTearDown(() => r.db.close());
    expect(r.manifest.packId, 'p1');
    expect(File('$dbs/prebuilt_t.db').existsSync(), isTrue);
  });

  test('a revoked licence deletes the old copy', () async {
    await licence();
    final r = await load();
    await r.db.close();
    await appDb.update('content_licence', {
      'verification_status': 'licence_pending',
      'redistribution_allowed': null,
      'offline_storage_allowed': null,
    });
    expect(await load(), isNull);
    expect(File('$dbs/prebuilt_t.db').existsSync(), isFalse);
  });

  test('a damaged source gives null', () async {
    await licence();
    final f = File('${importDir.path}/t.db');
    final b = f.readAsBytesSync();
    b[100] ^= 0xFF;
    f.writeAsBytesSync(b);
    expect(await load(), isNull);
    expect(File('$dbs/prebuilt_t.db').existsSync(), isFalse);
  });
}
