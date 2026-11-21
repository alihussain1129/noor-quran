import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/database/app_database.dart';
import 'package:noor/features/quran/data/tafseer_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// All fixture text is fake on purpose.
Future<void> _pack(Database db, String id, String source) async {
  await db.insert('content_source', {
    'id': source,
    'name': 'Test source $source',
    'category': 'tafseer',
  });
  await db.insert('tafseer_pack', {
    'id': id,
    'content_source_id': source,
    'language': 'ur',
    'direction': 'rtl',
    'title': 'Test tafseer $id',
    'author': 'Test author $id',
    'text_format': 'plain',
    'checksum_sha256': 'x',
    'installed_on': 'x',
  });
}

Future<void> _entry(Database db, String pack, int s, int a, int b, String t) =>
    db.insert('tafseer_entry', {
      'pack_id': pack,
      'surah': s,
      'ayah_start': a,
      'ayah_end': b,
      'body': t,
    });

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

  test('lists packs with author and direction', () async {
    await _pack(db, 't1', 's1');
    final p = (await TafseerRepository(db).packs()).single;
    expect(p.author, 'Test author t1');
    expect(p.isRtl, isTrue);
    expect(p.textFormat, 'plain');
  });

  test('a range entry is found for every ayah in it, not outside it', () async {
    await _pack(db, 't1', 's1');
    await _entry(db, 't1', 2, 1, 5, 'TEST-RANGE');
    await _entry(db, 't1', 2, 6, 6, 'TEST-SIX');
    final repo = TafseerRepository(db);
    for (final a in [1, 3, 5]) {
      expect((await repo.entry('t1', 2, a))?.body, 'TEST-RANGE');
    }
    final six = await repo.entry('t1', 2, 6);
    expect(six?.body, 'TEST-SIX');
    expect(six?.isRange, isFalse);
    expect((await repo.entry('t1', 2, 1))?.isRange, isTrue);
    expect(await repo.entry('t1', 2, 7), isNull);
    expect(await repo.entry('t1', 3, 1), isNull);
  });

  test('two packs stay separate', () async {
    await _pack(db, 't1', 's1');
    await _pack(db, 't2', 's2');
    await _entry(db, 't1', 1, 1, 1, 'TEST-ONE');
    await _entry(db, 't2', 1, 1, 1, 'TEST-TWO');
    final repo = TafseerRepository(db);
    expect((await repo.entry('t1', 1, 1))?.body, 'TEST-ONE');
    expect((await repo.entry('t2', 1, 1))?.body, 'TEST-TWO');
  });
}
