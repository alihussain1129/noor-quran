import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/content/duas_pack_installer.dart';
import 'package:noor/core/content/quran_installer.dart' show LicenceNotCleared;
import 'package:noor/core/database/app_database.dart';
import 'package:noor/features/duas/data/duas_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// SYNTHETIC TEST DATA. None of this text is a real dua.
String _raw({
  String id = 'test_pack',
  String source = 'test_src',
  String a = 'TEST-A',
}) => jsonEncode({
  'format': 'noor-duas-pack',
  'v': 1,
  'id': id,
  'title': 'TEST PACK',
  'sourceId': source,
  'sourceName': 'Test source',
  'entries': [
    {
      'id': 'one',
      'category': 'TEST CAT A',
      'arabic': a,
      'translations': {'en': 'TEST EN', 'ur': 'TEST UR'},
      'reference': 'TEST REF',
    },
    {'id': 'two', 'category': 'TEST CAT A', 'arabic': 'TEST-B'},
    {'id': 'three', 'category': 'TEST CAT B', 'arabic': 'TEST-C'},
  ],
});

Future<void> _clear(Database db, String src, {String category = 'duas'}) async {
  await db.insert('content_source', {
    'id': src,
    'name': 'Test $src',
    'category': category,
  });
  await db.insert('content_licence', {
    'id': 'lic_$src',
    'source_id': src,
    'attribution': 'TEST ATTRIBUTION',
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
  late Directory tmp;
  setUp(() async {
    db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    tmp = Directory.systemTemp.createTempSync('duas_test');
  });
  tearDown(() async {
    await db.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  test('the migration creates the duas tables', () async {
    final r = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' "
      "AND name IN ('dua_pack', 'dua_entry')",
    );
    expect(r.map((m) => m['name']).toSet(), {'dua_pack', 'dua_entry'});
  });

  test('a verified pack installs and reads back exactly', () async {
    await _clear(db, 'test_src');
    final changed = await DuasPackInstaller.install(
      db,
      _raw(),
      allowUncleared: false,
    );
    expect(changed, isTrue);
    final repo = DuasRepository(db);

    final pack = (await repo.packs()).single;
    expect(pack.id, 'test_pack');
    expect(pack.sourceId, 'test_src');
    expect(pack.attribution, 'TEST ATTRIBUTION');

    final cats = await repo.categories();
    expect(cats.map((c) => c.name), ['TEST CAT A', 'TEST CAT B']);
    expect(cats.map((c) => c.count), [2, 1]);

    final list = await repo.entries('TEST CAT A');
    expect(list.map((e) => e.entryId), ['one', 'two']);

    final one = await repo.entry('test_pack', 'one');
    expect(one?.arabic, 'TEST-A');
    expect(one?.translations, {'en': 'TEST EN', 'ur': 'TEST UR'});
    expect(one?.reference, 'TEST REF');
    expect(await repo.entry('test_pack', 'missing'), isNull);
    expect(await repo.count(), 3);

    final lic = await db.query(
      'content_licence',
      where: "source_id = 'test_src'",
    );
    expect(lic.single['verification_status'], 'verified');
  });

  test('without a verified licence it refuses and writes nothing', () async {
    await expectLater(
      DuasPackInstaller.install(db, _raw(), allowUncleared: false),
      throwsA(isA<LicenceNotCleared>()),
    );
    expect(await _count(db, 'dua_pack'), 0);
    expect(await _count(db, 'dua_entry'), 0);
    expect(await _count(db, 'content_source'), 0);
  });

  test('allowUncleared installs but the licence stays pending', () async {
    final changed = await DuasPackInstaller.install(
      db,
      _raw(),
      allowUncleared: true,
    );
    expect(changed, isTrue);
    final lic = await db.query(
      'content_licence',
      where: "source_id = 'test_src'",
    );
    expect(lic.single['verification_status'], 'licence_pending');
    expect(lic.single['redistribution_allowed'], isNull);
    final src = await db.query('content_source', where: "id = 'test_src'");
    expect(src.single['category'], 'duas');
  });

  test('the same file twice changes nothing the second time', () async {
    await _clear(db, 'test_src');
    expect(
      await DuasPackInstaller.install(db, _raw(), allowUncleared: false),
      isTrue,
    );
    expect(
      await DuasPackInstaller.install(db, _raw(), allowUncleared: false),
      isFalse,
    );
    expect(await _count(db, 'dua_entry'), 3);
  });

  test('an updated file replaces only its own pack', () async {
    await _clear(db, 'test_src');
    await _clear(db, 'other_src');
    await DuasPackInstaller.install(db, _raw(), allowUncleared: false);
    await DuasPackInstaller.install(
      db,
      _raw(id: 'other_pack', source: 'other_src'),
      allowUncleared: false,
    );
    expect(await _count(db, 'dua_entry'), 6);

    final changed = await DuasPackInstaller.install(
      db,
      _raw(a: 'NEW'),
      allowUncleared: false,
    );
    expect(changed, isTrue);
    expect(await _count(db, 'dua_entry'), 6);
    final repo = DuasRepository(db);
    expect((await repo.entry('test_pack', 'one'))?.arabic, 'NEW');
    expect((await repo.entry('other_pack', 'one'))?.arabic, 'TEST-A');
  });

  test('a source that is not a duas source is refused', () async {
    await _clear(db, 'test_src', category: 'tafseer');
    await expectLater(
      DuasPackInstaller.install(db, _raw(), allowUncleared: true),
      throwsA(isA<DuasSourceMismatch>()),
    );
    expect(await _count(db, 'dua_pack'), 0);
    expect(await _count(db, 'dua_entry'), 0);
  });

  test('remove deletes the pack but keeps the registry rows', () async {
    await _clear(db, 'test_src');
    await DuasPackInstaller.install(db, _raw(), allowUncleared: false);
    await DuasPackInstaller.remove(db, 'test_pack');
    expect(await _count(db, 'dua_pack'), 0);
    expect(await _count(db, 'dua_entry'), 0);
    expect(await _count(db, 'content_source'), 1);
    expect(await _count(db, 'content_licence'), 1);
  });

  test('unreadable translations are dropped but the Arabic is kept', () async {
    await _clear(db, 'test_src');
    await DuasPackInstaller.install(db, _raw(), allowUncleared: false);
    await db.update('dua_entry', {
      'translations_json': '{nope',
    }, where: "entry_id = 'one'");
    final one = await DuasRepository(db).entry('test_pack', 'one');
    expect(one?.translations, isEmpty);
    expect(one?.arabic, 'TEST-A');
  });

  test('installFolder gives one result per file and one bad file never '
      'blocks the others', () async {
    await _clear(db, 'test_src');
    File('${tmp.path}/good.json').writeAsStringSync(_raw());
    File('${tmp.path}/bad.json').writeAsStringSync('{nope');
    File('${tmp.path}/refused.json')
        .writeAsStringSync(_raw(id: 'refused_pack', source: 'uncleared_src'));
    File('${tmp.path}/notes.txt').writeAsStringSync('ignored');

    final r = await DuasPackInstaller.installFolder(
      db,
      tmp,
      allowUncleared: false,
    );
    expect(r.map((x) => x.file), ['bad.json', 'good.json', 'refused.json']);
    expect(r.map((x) => x.ok), [false, true, false]);
    expect(r[0].message, contains('not valid JSON'));
    expect(r[2].message, contains('not verified'));
    expect(await _count(db, 'dua_pack'), 1);
  });

  test('installFolder on a missing folder returns nothing', () async {
    final r = await DuasPackInstaller.installFolder(
      db,
      Directory('${tmp.path}/nope'),
      allowUncleared: false,
    );
    expect(r, isEmpty);
  });
}
