import 'package:sqflite/sqflite.dart';

import 'tanzil_constants.dart';

const tanzilEditionId = 'tanzil_uthmani_1_1';
const qfIndopakEditionId = 'qf_indopak_nastaleeq_1';
const qfIndopakTextVersionId = 'qf_indopak_text_quran_core_1';

/// Registers the installed Tanzil Uthmani edition and the optional Quran
/// Foundation IndoPak edition. The latter remains unavailable until its
/// complete text and exact companion font have both been installed.
Future<void> seedScriptEditions(Database db) async {
  await db.insert('script_edition', {
    'id': tanzilEditionId,
    'source_id': tanzilSourceId,
    'script': 'uthmani',
    'display_name': 'Tanzil Uthmani (Medina Mushaf style)',
    'numbering': 'hafs_6236',
  }, conflictAlgorithm: ConflictAlgorithm.ignore);

  await db.insert('script_edition', {
    'id': qfIndopakEditionId,
    'source_id': 'quran_foundation',
    'script': 'indopak_nastaleeq',
    'display_name': 'IndoPak Nastaleeq',
    'font_family': 'IndoPakNastaleeq',
    'numbering': 'hafs_6236',
  }, conflictAlgorithm: ConflictAlgorithm.ignore);

  final uthmaniCount =
      (await db.rawQuery(
            'SELECT COUNT(*) AS c FROM quran_ayah WHERE source_id = ?',
            [tanzilSourceId],
          )).first['c']! as int;
  await db.update(
    'script_edition',
    {'installed': uthmaniCount == tanzilExpectedVerses ? 1 : 0},
    where: 'id = ?',
    whereArgs: [tanzilEditionId],
  );

  final indopakCount =
      (await db.rawQuery(
            'SELECT COUNT(*) AS c FROM quran_ayah_edition WHERE edition_id = ?',
            [qfIndopakEditionId],
          )).first['c']! as int;
  final fontRows = await db.query(
    'content_version',
    columns: ['installed'],
    where: 'id = ?',
    whereArgs: ['qf_indopak_nastaleeq_waqf_lazim_v4_2_1'],
    limit: 1,
  );
  final fontInstalled =
      fontRows.isNotEmpty && fontRows.first['installed'] == 1;
  await db.update(
    'script_edition',
    {'installed': indopakCount == tanzilExpectedVerses && fontInstalled ? 1 : 0},
    where: 'id = ?',
    whereArgs: [qfIndopakEditionId],
  );
}
