import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/quran/audio/quran_audio_controller.dart';
import 'package:noor/features/quran/audio/word_timeline.dart';

const _hash = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _payload = {
  'surah': 112,
  'audio': {
    'url': 'https://audio.example.org/112.mp3',
    'sha256': _hash,
    'duration': 10,
  },
  'words': [
    {'ayah': '112:1', 'position': 1, 'start': 1, 'end': 2},
    {'ayah': '112:2', 'position': 1, 'start': 2, 'end': 3},
    {'ayah': '112:3', 'position': 1, 'start': 3, 'end': 4},
    {'ayah': '112:4', 'position': 1, 'start': 4, 'end': 5},
  ],
};

void main() {
  final timeline = WordTimeline.tryParse(_payload, expectedSurah: 112)!;

  group('Taraweeh external word-timeline attachment guard', () {
    bool canAttach({
      bool external = true,
      String? episodeId = 'episode-112',
      int? surah = 112,
      int? durationMs = 10000,
      WordTimeline? candidate,
    }) =>
        QuranAudioController.canAttachExternalWordTimeline(
          isExternalPlayback: external,
          playingExternalId: episodeId,
          playingSurah: surah,
          durationMs: durationMs,
          requestedId: 'episode-112',
          wordTimeline: candidate ?? timeline,
        );

    test('accepts the matching episode, Surah and decoded duration', () {
      expect(canAttach(), isTrue);
    });

    test('rejects a stale or different episode identity', () {
      expect(canAttach(episodeId: 'another-episode'), isFalse);
    });

    test('rejects non-external playback and a different Surah', () {
      expect(canAttach(external: false), isFalse);
      expect(canAttach(surah: 113), isFalse);
    });

    test('rejects missing or materially different decoded duration', () {
      expect(canAttach(durationMs: null), isFalse);
      expect(canAttach(durationMs: 20000), isFalse);
    });

    test('rejects a timing map for another Surah', () {
      final wrongSurah = WordTimeline.tryParse(
        {
          ..._payload,
          'surah': 113,
          'words': [
            {'ayah': '113:1', 'position': 1, 'start': 1, 'end': 2},
            {'ayah': '113:2', 'position': 1, 'start': 2, 'end': 3},
            {'ayah': '113:3', 'position': 1, 'start': 3, 'end': 4},
            {'ayah': '113:4', 'position': 1, 'start': 4, 'end': 5},
            {'ayah': '113:5', 'position': 1, 'start': 5, 'end': 6},
          ],
        },
        expectedSurah: 113,
      )!;

      expect(canAttach(candidate: wrongSurah), isFalse);
    });
  });
}
