import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/quran/audio/quran_audio_timing_urls.dart';

void main() {
  group('quranWordTimingUrlFor', () {
    test('builds the canonical Mishary v4 endpoint without a doubled slash', () {
      final url = quranWordTimingUrlFor(1, luhaidan: false);
      expect(
        url,
        'https://api.mp3quran.net/v4/recitations/mishary-alafasy/r1/surahs/1/word-timings?all=true',
      );
      expect(url, isNot(contains('recitations//')));
    });

    test('builds the pinned Al-Luhaidan CC0 dataset endpoint', () {
      expect(
        quranWordTimingUrlFor(2, luhaidan: true),
        'https://cdn.jsdelivr.net/gh/its3li/quran-word-timings@v1.0.0/data/muhammad-al-luhaidan/timings/002.json',
      );
    });

    test('rejects invalid Surah numbers', () {
      expect(() => quranWordTimingUrlFor(0, luhaidan: false), throwsRangeError);
      expect(() => quranWordTimingUrlFor(115, luhaidan: true), throwsRangeError);
    });
  });
}
