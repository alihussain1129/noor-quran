import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/sync/snapshot_validator.dart';

List<Map<String, Object?>> goodSnapshot() {
  final out = <Map<String, Object?>>[];
  quranCoreExpectedCounts.forEach((type, n) {
    for (var i = 1; i <= n; i++) {
      out.add({
        'record_type': type,
        'id': i,
        if (type == 'word') 'text_indopak_nastaleeq': 'x',
      });
    }
  });
  return out;
}

void main() {
  test('a snapshot with the documented counts passes', () {
    expect(validateQuranCoreRecords(goodSnapshot()).ok, isTrue);
  });

  test('a prelive-style snapshot (two surahs) is rejected', () {
    final partial = goodSnapshot()
        .where((r) => r['record_type'] != 'chapter' || (r['id']! as int) <= 2)
        .toList();
    final v = validateQuranCoreRecords(partial);
    expect(v.ok, isFalse);
    expect(v.errors, contains('chapter: expected 114, found 2'));
  });

  test('a missing verse is reported', () {
    final s = goodSnapshot();
    s.removeWhere((r) => r['record_type'] == 'verse' && r['id'] == 100);
    final v = validateQuranCoreRecords(s);
    expect(v.errors, contains('verse: expected 6236, found 6235'));
  });

  test('duplicates and empty IndoPak text are reported', () {
    final s = goodSnapshot();
    final firstWord = s.firstWhere((r) => r['record_type'] == 'word');
    firstWord['text_indopak_nastaleeq'] = '  ';
    s.add({'record_type': 'juz', 'id': 1});
    final v = validateQuranCoreRecords(s);
    expect(v.errors.any((e) => e.contains('duplicate')), isTrue);
    expect(
      v.errors.any((e) => e.contains('without text_indopak_nastaleeq')),
      isTrue,
    );
    expect(v.errors.any((e) => e.startsWith('juz:')), isTrue);
  });

  test('records without a type are reported', () {
    final s = goodSnapshot()..add({'id': 1});
    expect(
      validateQuranCoreRecords(s).errors,
      contains('record without a record_type'),
    );
  });
}
