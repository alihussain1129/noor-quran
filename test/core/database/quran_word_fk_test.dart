import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/database/app_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test('quran_word accepts a registered edition and rejects an unknown one',
      () async {
    final db = await AppDatabase.open(
        factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    addTearDown(db.close);

    await db.insert('content_source',
        {'id': 'qf', 'name': 'Quran Foundation', 'category': 'quran_text'});
    await db.insert('script_edition', {
      'id': 'qf_indopak',
      'source_id': 'qf',
      'script': 'indopak_nastaleeq',
      'display_name': 'IndoPak Nastaleeq',
    });

    Map<String, Object?> row(String edition) => {
          'edition_id': edition,
          'surah': 1,
          'ayah': 1,
          'position': 1,
          'text': 'x',
          'char_type': 'word',
        };

    // Valid edition: must succeed, so the failure below is the FK, not a typo.
    await db.insert('quran_word', row('qf_indopak'));
    expect(await db.query('quran_word'), hasLength(1));

    await expectLater(
      db.insert('quran_word', row('missing')),
      throwsA(isA<DatabaseException>()),
    );
  });
}
