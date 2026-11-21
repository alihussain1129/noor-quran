/// Counts documented for the canonical quran_core:1 production snapshot.
/// Source: Quran Foundation Content Sync documentation. Not yet checked
/// against a live snapshot.
const quranCoreExpectedCounts = <String, int>{
  'chapter': 114,
  'verse': 6236,
  'word': 83665,
  'juz': 30,
  'hizb': 60,
  'rub_el_hizb': 240,
};

class SnapshotValidation {
  const SnapshotValidation(this.errors);
  final List<String> errors;
  bool get ok => errors.isEmpty;
}

/// Structural checks only: counts, duplicate records, empty IndoPak words.
/// This does NOT prove the Quran text is correct; Phase 10 still needs an
/// independent text comparison.
SnapshotValidation validateQuranCoreRecords(
  List<Map<String, Object?>> records,
) {
  final errors = <String>[];
  final counts = <String, int>{};
  final seen = <String>{};
  var duplicates = 0;
  var emptyIndopakWords = 0;

  for (final r in records) {
    final type = r['record_type'];
    if (type is! String) {
      errors.add('record without a record_type');
      continue;
    }
    counts[type] = (counts[type] ?? 0) + 1;
    if (!seen.add('$type:${r['id']}')) {
      duplicates++;
    }
    if (type == 'word') {
      final text = r['text_indopak_nastaleeq'];
      if (text is! String || text.trim().isEmpty) {
        emptyIndopakWords++;
      }
    }
  }

  quranCoreExpectedCounts.forEach((type, expected) {
    final actual = counts[type] ?? 0;
    if (actual != expected) {
      errors.add('$type: expected $expected, found $actual');
    }
  });
  if (duplicates > 0) {
    errors.add('$duplicates duplicate (record_type, id) pairs');
  }
  if (emptyIndopakWords > 0) {
    errors.add('$emptyIndopakWords words without text_indopak_nastaleeq');
  }
  return SnapshotValidation(errors);
}
