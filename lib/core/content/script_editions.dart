import 'package:sqflite/sqflite.dart';

import 'tanzil_constants.dart';

const tanzilEditionId = 'tanzil_uthmani_1_1';

/// Registers the Tanzil text as a script edition. It is Uthmani (Medina
/// Mushaf style), not Indo-Pak. INSERT OR IGNORE keeps re-runs harmless, and
/// the edition is marked installed only if all expected ayat are present.
/// Verification stays "unverified" until an independent text comparison.
Future<void> seedScriptEditions(Database db) async {
  await db.insert('script_edition', {
    'id': tanzilEditionId,
    'source_id': tanzilSourceId,
    'script': 'uthmani',
    'display_name': 'Tanzil Uthmani (Medina Mushaf style)',
    'numbering': 'hafs_6236',
  }, conflictAlgorithm: ConflictAlgorithm.ignore);

  final n =
      (await db.rawQuery(
            'SELECT COUNT(*) AS c FROM quran_ayah WHERE source_id = ?',
            [tanzilSourceId],
          )).first['c']!
          as int;
  await db.update(
    'script_edition',
    {'installed': n == tanzilExpectedVerses ? 1 : 0},
    where: 'id = ?',
    whereArgs: [tanzilEditionId],
  );
}
