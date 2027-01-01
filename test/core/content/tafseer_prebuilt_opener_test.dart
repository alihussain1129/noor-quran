import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/content/quran_installer.dart' show LicenceNotCleared;
import 'package:noor/core/content/tafseer_prebuilt_builder.dart';
import 'package:noor/core/content/tafseer_prebuilt_opener.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// All text is fake on purpose. None of it is tafseer.
Map<String, Object?> _pack({String sourceId = 's1'}) => {
  'format': 'noor-tafseer-blocks-pack',
  'v': 1,
  'id': 'p1',
  'sourceId': sourceId,
  'title': 'Test pack',
  'author': 'Test author',
  'language': 'ur',
  'attribution': 'Test attribution',
  'rawSha256': 'a' * 64,
  'blockCount': 4,
  'blocks': [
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
        'text': 'x$i',
      },
  ],
};

void main() {
  setUpAll(sqfliteFfiInit);

  late Directory dir;
  late Database appDb;
  late File src;
  late String dest;

  Future<void> buildSource({String sourceId = 's1'}) async {
    final json = File('${dir.path}/pack.json')
      ..writeAsStringSync(jsonEncode(_pack(sourceId: sourceId)));
    await buildPrebuiltTafseerDb(
      factory: databaseFactoryFfi,
      source: json,
      outPath: '${dir.path}/src/t.db',
      requireFullCoverage: false,
    );
    src = File('${dir.path}/src/t.db');
  }

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('opener_');
    dest = '${dir.path}/installed/t.db';
    await buildSource();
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

  Future<void> licence({
    String status = 'verified',
    int? redistribute = 1,
    int? offline = 1,
    String sourceId = 's1',
  }) => appDb.insert('content_licence', {
    'id': 'lic_$sourceId',
    'source_id': sourceId,
    'verification_status': status,
    'redistribution_allowed': redistribute,
    'offline_storage_allowed': offline,
  });

  Future<PrebuiltOpenResult> open({String expected = 's1'}) =>
      openLicensedPrebuiltTafseerDb(
        factory: databaseFactoryFfi,
        appDb: appDb,
        sourceDb: src,
        expectedSourceId: expected,
        destPath: dest,
      );

  Matcher integrity(String part) => throwsA(
    isA<PrebuiltIntegrityError>().having(
      (e) => e.message,
      'message',
      contains(part),
    ),
  );

  test('a cleared licence copies, verifies and opens read-only', () async {
    await licence();
    final r = await open();
    addTearDown(r.db.close);
    expect(r.copied, isTrue);
    expect(r.manifest.blockCount, 4);
    expect(File('$dest.tmp').existsSync(), isFalse);
    final rows = await r.db.query('tafseer_block', orderBy: 'pos');
    expect(rows.length, 4);
    expect(rows[1]['text'], 'x1');
  });

  test('legacy generic manifests remain readable without new coverage fields', () async {
    await licence();
    final manifest = File('${src.path}.manifest.json');
    final data = jsonDecode(manifest.readAsStringSync()) as Map<String, Object?>;
    data.remove('sourceFileSha256');
    data.remove('emptyTextBlocks');
    data.remove('uncoveredAyahCount');
    manifest.writeAsStringSync(jsonEncode(data));

    final result = await open();
    addTearDown(result.db.close);
    expect(result.manifest.blockCount, 4);
    expect(result.manifest.sourceFileSha256, isNull);
    expect(result.manifest.emptyTextBlocks, isNull);
    expect(result.manifest.uncoveredAyahCount, isNull);
  });

  test('a manifest with an invalid source digest is refused', () async {
    await licence();
    final manifest = File('${src.path}.manifest.json');
    final data = jsonDecode(manifest.readAsStringSync()) as Map<String, Object?>;
    data['sourceFileSha256'] = 'not-a-sha';
    manifest.writeAsStringSync(jsonEncode(data));
    await expectLater(open(), integrity('sourceFileSha256'));
    expect(File(dest).existsSync(), isFalse);
  });

  test('partial imported packs are allowed but the bundled Saadi pack must be complete', () async {
    await licence();
    final genericManifest = File('${src.path}.manifest.json');
    final genericData =
        jsonDecode(genericManifest.readAsStringSync()) as Map<String, Object?>;
    expect(genericData['uncoveredAyahCount'], greaterThan(0));
    final generic = await open();
    await generic.db.close();
    final oldDestination = File(dest);
    if (oldDestination.existsSync()) oldDestination.deleteSync();

    await buildSource(sourceId: 'quranenc_urdu_saadi_ur');
    await licence(sourceId: 'quranenc_urdu_saadi_ur');
    final saadiManifest = File('${src.path}.manifest.json');
    final saadiData =
        jsonDecode(saadiManifest.readAsStringSync()) as Map<String, Object?>;
    saadiData['uncoveredAyahCount'] = 1;
    saadiManifest.writeAsStringSync(jsonEncode(saadiData));
    await expectLater(
      open(expected: 'quranenc_urdu_saadi_ur'),
      integrity('uncovered Ayahs'),
    );
    expect(File(dest).existsSync(), isFalse);
  });

  test('the database empty-text count must match its manifest', () async {
    await licence();
    final manifest = File('${src.path}.manifest.json');
    final data = jsonDecode(manifest.readAsStringSync()) as Map<String, Object?>;
    data['emptyTextBlocks'] = 1;
    manifest.writeAsStringSync(jsonEncode(data));
    await expectLater(open(), integrity('empty text blocks'));
    expect(File(dest).existsSync(), isFalse);
  });

  test('a pending licence is refused and nothing is written', () async {
    await licence(status: 'licence_pending', redistribute: null, offline: null);
    await expectLater(open(), throwsA(isA<LicenceNotCleared>()));
    expect(File(dest).existsSync(), isFalse);
    expect(File('$dest.tmp').existsSync(), isFalse);
  });

  test('no licence record is refused', () async {
    await expectLater(open(), throwsA(isA<LicenceNotCleared>()));
    expect(File(dest).existsSync(), isFalse);
  });

  test('verified but redistribution not allowed is refused', () async {
    await licence(redistribute: 0);
    await expectLater(open(), throwsA(isA<LicenceNotCleared>()));
  });

  test('verified but offline storage not allowed is refused', () async {
    await licence(offline: 0);
    await expectLater(open(), throwsA(isA<LicenceNotCleared>()));
  });

  test('a cleared licence for another source does not help', () async {
    await licence(sourceId: 'other');
    await expectLater(open(), throwsA(isA<LicenceNotCleared>()));
  });

  test('a manifest for a different source is refused', () async {
    await licence(sourceId: 'other');
    await expectLater(open(expected: 'other'), integrity('sourceId'));
    expect(File(dest).existsSync(), isFalse);
  });

  test('a changed byte in the source is refused and nothing is left', () async {
    await licence();
    final b = src.readAsBytesSync();
    b[100] ^= 0xFF;
    src.writeAsBytesSync(b);
    await expectLater(open(), integrity('SHA-256'));
    expect(File(dest).existsSync(), isFalse);
    expect(File('$dest.tmp').existsSync(), isFalse);
  });

  test('a truncated source is refused', () async {
    await licence();
    final b = src.readAsBytesSync();
    src.writeAsBytesSync(b.sublist(0, b.length - 10));
    await expectLater(open(), integrity('bytes'));
    expect(File(dest).existsSync(), isFalse);
  });

  test('a missing manifest is refused', () async {
    await licence();
    File('${src.path}.manifest.json').deleteSync();
    await expectLater(open(), integrity('manifest'));
  });

  test('a manifest that is not JSON is refused', () async {
    await licence();
    File('${src.path}.manifest.json').writeAsStringSync('{nope');
    await expectLater(open(), integrity('not valid JSON'));
  });

  test('a stale half-copied tmp file is replaced', () async {
    await licence();
    File('$dest.tmp')
      ..createSync(recursive: true)
      ..writeAsStringSync('junk');
    final r = await open();
    addTearDown(r.db.close);
    expect(r.copied, isTrue);
    expect(File('$dest.tmp').existsSync(), isFalse);
  });

  test('a good file already in place is not copied again', () async {
    await licence();
    final a = await open();
    await a.db.close();
    final b = await open();
    addTearDown(b.db.close);
    expect(b.copied, isFalse);
  });

  test('a damaged file in place is replaced, not opened', () async {
    await licence();
    File(dest)
      ..createSync(recursive: true)
      ..writeAsStringSync('damaged');
    final r = await open();
    addTearDown(r.db.close);
    expect(r.copied, isTrue);
    expect(await r.db.query('tafseer_block'), hasLength(4));
  });
}
