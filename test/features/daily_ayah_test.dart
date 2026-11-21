import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/home/data/daily_ayah.dart';
import 'package:noor/features/quran/data/surah_meta_data.dart';

void main() {
  test('every pick is a real ayah', () {
    for (var i = 0; i < 800; i++) {
      final r = dailyAyahFor(DateTime.utc(2026, 1, 1 + i));
      expect(r.surah, inInclusiveRange(1, 114));
      expect(r.ayah, inInclusiveRange(1, surahMetaData[r.surah - 1].ayahs));
    }
  });

  test('the same day always gives the same ayah, the next day another', () {
    final a = dailyAyahFor(DateTime(2026, 11, 21, 3));
    final b = dailyAyahFor(DateTime(2026, 11, 21, 23));
    final c = dailyAyahFor(DateTime(2026, 11, 22));
    expect(a, b);
    expect(a, isNot(c));
  });

  test('a full cycle of 6236 days covers every ayah exactly once', () {
    final seen = <String>{};
    for (var i = 0; i < 6236; i++) {
      final r = dailyAyahFor(DateTime.utc(2026, 1, 1 + i));
      seen.add('${r.surah}:${r.ayah}');
    }
    expect(seen.length, 6236);
  });
}
