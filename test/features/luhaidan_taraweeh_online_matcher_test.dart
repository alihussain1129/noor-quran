import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/quran/audio/luhaidan_jamaat_repository.dart';
import 'package:noor/features/quran/audio/luhaidan_taraweeh_online_matcher.dart';
import 'package:noor/features/quran/audio/word_timeline.dart';

const _audioUrl = 'https://cdn.mp3quran.net/audio/muhammad-luhaidan/r1/001.mp3';
const _hash = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

final _episode = LuhaidanJamaatEpisode(
  id: 'episode-1',
  title: 'Al-Fatihah 1-2',
  audioUrl: Uri.parse('https://podcast.example.org/episode-1.mp3'),
  surahNumber: 1,
  startAyah: 1,
  endAyah: 2,
);

Map<String, Object?> _payload({bool includeSecondAyah = true}) => {
  'surah': 1,
  'audio': {
    'url': _audioUrl,
    'sha256': _hash,
    'duration': 10,
  },
  'words': [
    {'ayah': '1:1', 'position': 1, 'start': 1, 'end': 2},
    if (includeSecondAyah)
      {'ayah': '1:2', 'position': 1, 'start': 3, 'end': 4},
    {'ayah': '1:3', 'position': 1, 'start': 4.5, 'end': 5},
    {'ayah': '1:4', 'position': 1, 'start': 5.5, 'end': 6},
    {'ayah': '1:5', 'position': 1, 'start': 6.5, 'end': 7},
    {'ayah': '1:6', 'position': 1, 'start': 7.5, 'end': 8},
    {'ayah': '1:7', 'position': 1, 'start': 8.5, 'end': 9},
  ],
};

void main() {
  group('LuhaidanTaraweehOnlineMatcher.toAyahTimeline', () {
    test('rejects an invalid Surah reference without indexing metadata', () {
      final words = WordTimeline.tryParse(_payload(), expectedSurah: 1)!;
      final invalidEpisode = LuhaidanJamaatEpisode(
        id: 'invalid-surah',
        title: 'Invalid passage',
        audioUrl: Uri.parse('https://podcast.example.org/invalid.mp3'),
        surahNumber: 115,
        startAyah: 1,
        endAyah: 2,
      );
      expect(
        LuhaidanTaraweehOnlineMatcher.toAyahTimeline(
          wordTimeline: words,
          episode: invalidEpisode,
          actualDurationMs: 10000,
        ),
        isNull,
      );
    });

    test('converts exact word timing coverage into passage Ayah spans', () {
      final words = WordTimeline.tryParse(_payload(), expectedSurah: 1);
      expect(words, isNotNull);

      final timeline = LuhaidanTaraweehOnlineMatcher.toAyahTimeline(
        wordTimeline: words!,
        episode: _episode,
        actualDurationMs: 10000,
      );

      expect(timeline, isNotNull);
      expect(timeline!.spans, hasLength(2));
      expect(timeline.spans[0].ayah, 1);
      expect(timeline.spans[0].startMs, 1000);
      expect(timeline.spans[0].endMs, 2000);
      expect(timeline.spans[1].ayah, 2);
      expect(timeline.spans[1].startMs, 3000);
      expect(timeline.spans[1].endMs, 4000);
    });

    test('rejects timing data when decoded duration does not match', () {
      final words = WordTimeline.tryParse(_payload(), expectedSurah: 1)!;
      expect(
        LuhaidanTaraweehOnlineMatcher.toAyahTimeline(
          wordTimeline: words,
          episode: _episode,
          actualDurationMs: 14000,
        ),
        isNull,
      );
    });

    test('rejects incomplete Ayah coverage instead of inventing a span', () {
      final words = WordTimeline.tryParse(
        _payload(includeSecondAyah: false),
        expectedSurah: 1,
      )!;
      expect(
        LuhaidanTaraweehOnlineMatcher.toAyahTimeline(
          wordTimeline: words,
          episode: _episode,
          actualDurationMs: 10000,
        ),
        isNull,
      );
    });
  });
}
