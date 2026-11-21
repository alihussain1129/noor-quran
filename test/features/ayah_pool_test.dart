import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/quran/data/surah_meta_data.dart';
import 'package:noor/features/wallpaper_studio/data/ayah_pool.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_planner.dart';

void main() {
  test('the pool has every ayah of the Quran once, in order', () {
    final pool = allAyahRefs();
    expect(pool, hasLength(6236));
    expect(pool.map((c) => c.key).toSet(), hasLength(6236));
    expect(pool.first.id, '1:1');
    expect(pool.last.id, '114:6');
    expect(pool.every((c) => c.kind == ContentKind.ayah), isTrue);
  });

  test('the pool agrees with the surah data', () {
    final pool = allAyahRefs();
    var total = 0;
    for (final s in surahMetaData) {
      total += s.ayahs;
    }
    expect(pool, hasLength(total));
  });

  test('every reference in the pool parses back', () {
    for (final c in allAyahRefs()) {
      expect(parseAyahRef(c), isNotNull, reason: c.key);
    }
  });

  test('real references parse', () {
    final r = parseAyahRef(const ContentRef(ContentKind.ayah, '2:255'))!;
    expect(r.surah, 2);
    expect(r.ayah, 255);
  });

  test('wrong references give null', () {
    for (final id in ['2:287', '0:1', '115:1', '1:0', 'x', '1:2:3', '1:x']) {
      expect(
        parseAyahRef(ContentRef(ContentKind.ayah, id)),
        isNull,
        reason: id,
      );
    }
    expect(parseAyahRef(const ContentRef(ContentKind.hadith, '1:1')), isNull);
  });
}
