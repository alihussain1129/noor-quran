import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/quran/data/quran_structure.dart';
import 'package:noor/features/quran/data/quran_structure_data.dart';
import 'package:noor/features/quran/data/surah_meta_data.dart';

void main() {
  test('30 juz and 604 pages with strictly increasing starts', () {
    expect(juzStartKeys.length, 30);
    expect(pageStartKeys.length, 604);
    for (final list in [juzStartKeys, pageStartKeys]) {
      for (var i = 1; i < list.length; i++) {
        expect(list[i] > list[i - 1], isTrue);
      }
    }
  });

  test('known boundaries from the Tanzil metadata', () {
    expect(juzOf(1, 1), 1);
    expect(juzOf(2, 141), 1);
    expect(juzOf(2, 142), 2);
    expect(pageOf(1, 1), 1);
    expect(pageOf(2, 1), 2);
    expect(juzOf(114, 6), 30);
    expect(pageOf(114, 6), 604);
  });

  test('walking all 6236 ayahs never skips or goes back', () {
    var prevJuz = 0;
    var prevPage = 0;
    var total = 0;
    var ok = true;
    final juzSeen = <int>{};
    final pagesSeen = <int>{};
    for (final s in surahMetaData) {
      for (var a = 1; a <= s.ayahs; a++) {
        final j = juzOf(s.number, a);
        final p = pageOf(s.number, a);
        if (j < prevJuz || j > prevJuz + 1) ok = false;
        if (p < prevPage || p > prevPage + 1) ok = false;
        prevJuz = j;
        prevPage = p;
        juzSeen.add(j);
        pagesSeen.add(p);
        total++;
      }
    }
    expect(ok, isTrue);
    expect(total, 6236);
    expect(juzSeen.length, 30);
    expect(pagesSeen.length, 604);
  });
}
