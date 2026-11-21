import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/quran/data/surah_meta_data.dart';
import 'package:noor/features/quran/data/surah_search.dart';

void main() {
  group('surah metadata', () {
    test('has exactly 114 surahs numbered 1..114 in order', () {
      expect(surahMetaData.length, 114);
      for (var i = 0; i < 114; i++) {
        expect(surahMetaData[i].number, i + 1);
      }
    });

    test('ayah counts add up to 6236', () {
      final total = surahMetaData.fold<int>(0, (a, s) => a + s.ayahs);
      expect(total, 6236);
    });

    test('classification counts match the generated source', () {
      expect(surahMetaData.where((s) => !s.medinan).length, 86);
      expect(surahMetaData.where((s) => s.medinan).length, 28);
    });

    test('revelation order is a permutation of 1..114', () {
      final orders = surahMetaData.map((s) => s.revelationOrder).toList()
        ..sort();
      expect(orders, List<int>.generate(114, (i) => i + 1));
    });

    test('known anchor surahs have the right ayah counts', () {
      expect(surahMetaData[0].ayahs, 7); // Al-Fatihah
      expect(surahMetaData[1].ayahs, 286); // Al-Baqarah
      expect(surahMetaData[8].ayahs, 129); // At-Tawbah
      expect(surahMetaData[107].ayahs, 3); // Al-Kawthar
      expect(surahMetaData[113].ayahs, 6); // An-Nas
    });
  });

  group('surah search', () {
    final fatiha = surahMetaData[0];
    final baqara = surahMetaData[1];

    test('matches by transliteration, tolerant of spelling', () {
      expect(surahMatches(fatiha, 'fatiha'), isTrue);
      expect(surahMatches(fatiha, 'Al-Fatihah'), isTrue);
      expect(surahMatches(baqara, 'baqarah'), isTrue);
      expect(surahMatches(baqara, 'fatiha'), isFalse);
    });

    test('matches by English meaning', () {
      expect(surahMatches(baqara, 'cow'), isTrue);
      expect(surahMatches(fatiha, 'opening'), isTrue);
      expect(surahMatches(fatiha, 'cow'), isFalse);
    });

    test('matches Arabic with or without diacritics', () {
      expect(
        surahMatches(fatiha, '\u0627\u0644\u0641\u0627\u062A\u062D\u0629'),
        isTrue,
      );
      expect(
        surahMatches(
          fatiha,
          '\u0627\u0644\u0652\u0641\u064E\u0627\u062A\u0650\u062D\u064E\u0629',
        ),
        isTrue,
      );
      expect(
        surahMatches(baqara, '\u0627\u0644\u0641\u0627\u062A\u062D\u0629'),
        isFalse,
      );
    });

    test('a number matches only that surah', () {
      expect(surahMatches(baqara, '2'), isTrue);
      expect(surahMatches(fatiha, '2'), isFalse);
    });

    test('empty query matches everything', () {
      expect(surahMatches(fatiha, '   '), isTrue);
    });
  });
}
