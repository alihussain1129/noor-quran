import 'package:sqflite/sqflite.dart';

import 'snapshot_validator.dart';

class QuranWordRow {
  const QuranWordRow({
    required this.surah,
    required this.ayah,
    required this.position,
    required this.text,
    required this.charType,
  });
  final int surah;
  final int ayah;
  final int position;
  final String text;
  final String charType;
}

class SnapshotRejected implements Exception {
  const SnapshotRejected(this.reasons);
  final List<String> reasons;
  @override
  String toString() => 'Snapshot rejected: ${reasons.join('; ')}';
}

/// Replaces one edition's words with [rows]. Everything is validated before
/// anything is deleted, and the replacement runs in a single transaction, so
/// a rejected or failed snapshot leaves the previous copy untouched. Other
/// editions and the Tanzil quran_ayah table are never modified. The edition
/// stays "unverified": only an independent text comparison may change that.
Future<void> applyWordSnapshot(
  Database db, {
  required String editionId,
  required List<QuranWordRow> rows,
  int? expectedCount,
}) async {
  final want = expectedCount ?? quranCoreExpectedCounts['word']!;
  final reasons = <String>[];

  final edition = await db.query(
    'script_edition',
    where: 'id = ?',
    whereArgs: [editionId],
  );
  if (edition.isEmpty) {
    reasons.add('edition "$editionId" is not registered');
  }
  if (rows.length != want) {
    reasons.add('expected $want words, found ${rows.length}');
  }

  final seen = <String>{};
  var duplicates = 0;
  var empty = 0;
  var badNumbers = 0;
  for (final r in rows) {
    if (!seen.add('${r.surah}:${r.ayah}:${r.position}')) {
      duplicates++;
    }
    if (r.text.trim().isEmpty) {
      empty++;
    }
    if (r.surah < 1 || r.ayah < 1 || r.position < 1) {
      badNumbers++;
    }
  }
  if (duplicates > 0) {
    reasons.add('$duplicates duplicate (surah, ayah, position) keys');
  }
  if (empty > 0) {
    reasons.add('$empty words with empty text');
  }
  if (badNumbers > 0) {
    reasons.add(
      '$badNumbers words with a non-positive surah, ayah or position',
    );
  }
  if (reasons.isNotEmpty) {
    throw SnapshotRejected(reasons);
  }

  await db.transaction((txn) async {
    await txn.delete(
      'quran_word',
      where: 'edition_id = ?',
      whereArgs: [editionId],
    );
    final batch = txn.batch();
    for (final r in rows) {
      batch.insert('quran_word', {
        'edition_id': editionId,
        'surah': r.surah,
        'ayah': r.ayah,
        'position': r.position,
        'text': r.text,
        'char_type': r.charType,
      });
    }
    await batch.commit(noResult: true);
    await txn.update(
      'script_edition',
      {'installed': 1},
      where: 'id = ?',
      whereArgs: [editionId],
    );
  });
}
