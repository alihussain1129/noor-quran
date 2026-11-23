import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/content/quran_installer.dart' show LicenceNotCleared;
import 'package:noor/core/content/tafseer_pack_file.dart';
import 'package:noor/core/content/tafseer_pack_installer.dart';
import 'package:noor/core/database/app_database.dart';
import 'package:noor/features/quran/data/tafseer_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// All text is fake on purpose. None of it is tafseer.
String _raw({
  String id = 'test_pack',
  String source = 'test_src',
  String a = 'TEST-A',
  Map<String, Object?> extra = const {},
}) => jsonEncode({
  'format': 'noor-tafseer-pack',
  'v': 1,
  'id': id,
  'title': 'TEST PACK',
  'author': 'Test Author',
  'language': 'en',
  'textFormat': 'plain',
  'sourceId': source,
  'sourceName': 'Test source',
  'entries': [
    {'surah': 1, 'ayahStart': 1, 'ayahEnd': 3, 'body': a},
    {'surah': 1, 'ayahStart': 4, 'ayahEnd': 7, 'body': 'TEST-B'},
  ],
  ...extra,
});

Future<void> _clear(
  Database db,
  String src, {
  String category = 'tafseer',
}) async {
  await db.insert('content_source', {
    'id': src,
    'name': 'Test $src',
    'category': category,
  });
  await db.insert('content_licence', {
    'id': 'lic_$src',
    'source_id': src,
    'verification_status': 'verified',
    'redistribution_allowed': 1,
    'offline_storage_allowed': 1,
    'verified_on': '2026-11-23',
    'notes': 'TEST',
  });
}

Future<int> _count(Database db, String table) async {
  final r = await db.rawQuery('SELECT COUNT(*) AS c FROM $table');
  return r.first['c']! as int;
}

void main() {
  sqfliteFfiInit();
  late Database db;
  setUp(() async {
    db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
  });
  tearDown(() => db.close());

  test(
    'a pack with a verified licence installs and reads back exactly',
    () async {
      await _clear(db, 'test_src');
      final changed = await TafseerPackInstaller.install(
        db,
        _raw(),
        allowUncleared: false,
      );
      expect(changed, isTrue);
      final repo = TafseerRepository(db);
      expect((await repo.packs()).single.id, 'test_pack');
      expect((await repo.entry('test_pack', 1, 2))?.body, 'TEST-A');
      expect((await repo.entry('test_pack', 1, 5))?.body, 'TEST-B');
      final lic = await db.query(
        'content_licence',
        where: "source_id = 'test_src'",
      );
      expect(lic.single['verification_status'], 'verified');
    },
  );

  test('an uncleared pack is refused when uncleared is not allowed, nothing '
      'is written', () async {
    await expectLater(
      TafseerPackInstaller.install(db, _raw(), allowUncleared: false),
      throwsA(isA<LicenceNotCleared>()),
    );
    expect(await _count(db, 'tafseer_pack'), 0);
    expect(await _count(db, 'tafseer_entry'), 0);
    expect(await db.query('content_source', where: "id = 'test_src'"), isEmpty);
  });

  test('allowing uncleared installs and records a pending licence, never '
      'verified', () async {
    await TafseerPackInstaller.install(db, _raw(), allowUncleared: true);
    expect(await _count(db, 'tafseer_pack'), 1);
    final lic = await db.query(
      'content_licence',
      where: "source_id = 'test_src'",
    );
    expect(lic.single['verification_status'], 'licence_pending');
    expect(lic.single['redistribution_allowed'], isNull);
    final src = await db.query('content_source', where: "id = 'test_src'");
    expect(src.single['category'], 'tafseer');
  });

  test(
    'the same file again changes nothing, a changed file replaces the pack',
    () async {
      expect(
        await TafseerPackInstaller.install(db, _raw(), allowUncleared: true),
        isTrue,
      );
      expect(
        await TafseerPackInstaller.install(db, _raw(), allowUncleared: true),
        isFalse,
      );
      expect(
        await TafseerPackInstaller.install(
          db,
          _raw(a: 'TEST-NEW'),
          allowUncleared: true,
        ),
        isTrue,
      );
      expect(await _count(db, 'tafseer_pack'), 1);
      expect(await _count(db, 'tafseer_entry'), 2);
      expect(
        (await TafseerRepository(db).entry('test_pack', 1, 1))?.body,
        'TEST-NEW',
      );
    },
  );

  test(
    'a pack cannot borrow the clearance of a source that is not tafseer',
    () async {
      await _clear(db, 'quran_src', category: 'quran_text');
      for (final allow in [false, true]) {
        await expectLater(
          TafseerPackInstaller.install(
            db,
            _raw(source: 'quran_src'),
            allowUncleared: allow,
          ),
          throwsA(isA<TafseerSourceMismatch>()),
        );
      }
      expect(await _count(db, 'tafseer_pack'), 0);
    },
  );

  test('a pack file that claims to be verified is still refused', () async {
    await expectLater(
      TafseerPackInstaller.install(
        db,
        _raw(
          extra: {
            'verification_status': 'verified',
            'redistribution_allowed': true,
            'offline_storage_allowed': true,
          },
        ),
        allowUncleared: false,
      ),
      throwsA(isA<LicenceNotCleared>()),
    );
    expect(await _count(db, 'tafseer_pack'), 0);
  });

  test('a broken pack writes nothing', () async {
    await expectLater(
      TafseerPackInstaller.install(
        db,
        '{"format":"noor-tafseer-pack","v":1}',
        allowUncleared: true,
      ),
      throwsA(isA<InvalidTafseerPack>()),
    );
    expect(await _count(db, 'tafseer_pack'), 0);
    expect(await _count(db, 'tafseer_entry'), 0);
  });

  test('removing a pack removes its entries and keeps the registry', () async {
    await TafseerPackInstaller.install(db, _raw(), allowUncleared: true);
    await TafseerPackInstaller.remove(db, 'test_pack');
    expect(await _count(db, 'tafseer_pack'), 0);
    expect(await _count(db, 'tafseer_entry'), 0);
    expect(
      await db.query('content_source', where: "id = 'test_src'"),
      isNotEmpty,
    );
  });

  test(
    'a folder install reports each file and one bad file blocks nothing',
    () async {
      final dir = Directory.systemTemp.createTempSync('noor_tpack_');
      addTearDown(() => dir.deleteSync(recursive: true));
      File('${dir.path}/a_good.json').writeAsStringSync(_raw());
      File('${dir.path}/b_bad.json')
          .writeAsStringSync('{"format":"noor-tafseer-pack","v":1}');
      File('${dir.path}/c_notes.txt').writeAsStringSync('ignored');
      final r = await TafseerPackInstaller.installFolder(
        db,
        dir,
        allowUncleared: true,
      );
      expect(r, hasLength(2));
      expect(r[0].file, 'a_good.json');
      expect(r[0].ok, isTrue);
      expect(r[1].file, 'b_bad.json');
      expect(r[1].ok, isFalse);
      expect(r[1].message, contains('"id"'));
      expect(await _count(db, 'tafseer_pack'), 1);
    },
  );

  test('a missing folder gives no results', () async {
    final r = await TafseerPackInstaller.installFolder(
      db,
      Directory('/tmp/noor_no_such_folder_xyz'),
      allowUncleared: true,
    );
    expect(r, isEmpty);
  });
}
