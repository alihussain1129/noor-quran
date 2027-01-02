import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/quran/audio/word_timeline.dart';

final _hash = List.filled(64, 'a').join();
const _audioUrl = 'https://audio.example.org/surah-1.mp3';

Map<String, Object?> _payload() => {
  'surah': 1,
  'audio': {
    'url': _audioUrl,
    'sha256': _hash,
    'duration': 10,
  },
  'words': [
    {'ayah': '1:1', 'position': 1, 'start': 1, 'end': 2},
    {'ayah': '1:1', 'position': 2, 'start': 2, 'end': 3},
    {'ayah': '1:2', 'position': 1, 'start': 3, 'end': 4},
  ],
};

void main() {
  group('WordTimeline', () {
    test('accepts complete word sequences for the expected Surah', () {
      final timeline = WordTimeline.tryParse(_payload(), expectedSurah: 1);

      expect(timeline, isNotNull);
      expect(timeline!.matchesRecording(
        expectedAudioUrl: _audioUrl,
        expectedAudioSha256: _hash,
        expectedDurationMs: 10000,
        expectedAyahCount: 2,
      ), isTrue);
    });

    test('rejects a different recording URL, hash, or duration', () {
      final timeline = WordTimeline.tryParse(_payload(), expectedSurah: 1)!;

      expect(timeline.matchesRecording(
        expectedAudioUrl: 'https://audio.example.org/other.mp3',
        expectedAyahCount: 2,
      ), isFalse);
      expect(timeline.matchesRecording(
        expectedAudioSha256: List.filled(64, 'b').join(),
        expectedAyahCount: 2,
      ), isFalse);
      expect(timeline.matchesRecording(
        expectedDurationMs: 20000,
        expectedAyahCount: 2,
      ), isFalse);
    });

    test('reports only the word active within its exact time span', () {
      final timeline = WordTimeline.tryParse(_payload(), expectedSurah: 1)!;

      expect(timeline.wordAt(999), isNull);
      expect(timeline.wordAt(1000)?.key, '1:1');
      expect(timeline.wordAt(2000)?.key, '1:2');
      expect(timeline.wordAt(2500)?.key, '1:2');
      expect(timeline.wordAt(3000)?.key, '2:1');
      expect(timeline.wordAt(4000), isNull);
    });

    test('rejects incomplete word positions instead of inventing a highlight', () {
      final payload = _payload();
      payload['words'] = [
        {'ayah': '1:1', 'position': 1, 'start': 1, 'end': 2},
        {'ayah': '1:1', 'position': 3, 'start': 2, 'end': 3},
        {'ayah': '1:2', 'position': 1, 'start': 3, 'end': 4},
      ];

      final timeline = WordTimeline.tryParse(payload, expectedSurah: 1);

      // Parsing validates the payload shape; recording attachment is where
      // completeness across every Ayah is enforced.
      expect(timeline, isNotNull);
      expect(timeline!.matchesRecording(
        expectedAudioUrl: _audioUrl,
        expectedAudioSha256: _hash,
        expectedDurationMs: 10000,
        expectedAyahCount: 2,
      ), isFalse);
    });
  });
}
