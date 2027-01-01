import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/quran/audio/word_timeline.dart';

Map<String, Object?> _payload({
  List<Map<String, Object?>>? words,
}) => {
  'surah': 1,
  'audio': {
    'url': 'https://cdn.mp3quran.net/audio/muhammad-luhaidan/r1/001.mp3',
    'sha256': '8ee25de09c572e0d90b05090253f4b5a4b33ce52390cc8e0ba30f144c9c55450',
    'duration': 43.8,
  },
  'words': words ??
      [
        {'ayah': '1:1', 'position': 1, 'start': 5.4, 'end': 5.76},
        {'ayah': '1:1', 'position': 2, 'start': 5.8, 'end': 6.5},
        {'ayah': '1:2', 'position': 1, 'start': 9.04, 'end': 9.54},
      ],
};

List<Map<String, Object?>> _completeFatihaWords() {
  final words = <Map<String, Object?>>[];
  var startMs = 1000;
  for (var ayah = 1; ayah <= 7; ayah++) {
    for (var position = 1; position <= 3; position++) {
      words.add({
        'ayah': '1:$ayah',
        'position': position,
        'start': startMs / 1000,
        'end': (startMs + 180) / 1000,
      });
      startMs += 200;
    }
  }
  return words;
}

Map<String, Object?> _completeFatihaPayload({
  List<Map<String, Object?>>? words,
}) => {
  'surah': 1,
  'audio': {
    'url': 'https://cdn.mp3quran.net/audio/muhammad-luhaidan/r1/001.mp3',
    'sha256': '8ee25de09c572e0d90b05090253f4b5a4b33ce52390cc8e0ba30f144c9c55450',
    'duration': 20,
  },
  'words': words ?? _completeFatihaWords(),
};

void main() {
  group('WordTimeline.tryParse', () {
    test('parses detailed timing and binds it to the expected surah', () {
      final timeline = WordTimeline.tryParse(_payload(), expectedSurah: 1)!;
      expect(timeline.surah, 1);
      expect(timeline.audioUrl,
          'https://cdn.mp3quran.net/audio/muhammad-luhaidan/r1/001.mp3');
      expect(timeline.audioSha256,
          '8ee25de09c572e0d90b05090253f4b5a4b33ce52390cc8e0ba30f144c9c55450');
      expect(timeline.durationMs, 43800);
      expect(timeline.words.length, 3);
      expect(timeline.words.first.startMs, 5400);
    });

    test('rejects a different surah or malformed recording identity', () {
      expect(WordTimeline.tryParse(_payload(), expectedSurah: 2), isNull);
      final bad = _payload();
      (bad['audio'] as Map)['sha256'] = 'not-a-hash';
      expect(WordTimeline.tryParse(bad), isNull);
    });

    test('accepts basmala timings before the first numbered ayah', () {
      final timeline = WordTimeline.tryParse(_payload(words: [
        {'ayah': 'basmala', 'position': 1, 'start': 0.24, 'end': 0.58},
        {'ayah': 'basmala', 'position': 2, 'start': 0.64, 'end': 1.32},
        {'ayah': '1:1', 'position': 1, 'start': 5.4, 'end': 5.76},
      ]))!;
      expect(timeline.words.first.key, 'basmala:1');
      expect(timeline.words.first.ayah, 0);
      expect(timeline.wordAt(300)?.ayah, 0);
      expect(timeline.wordAt(5500)?.ayah, 1);
    });

    test('rejects malformed and overlapping word spans', () {
      expect(
        WordTimeline.tryParse(_payload(words: [
          {'ayah': '1:1', 'position': 1, 'start': 6.0, 'end': 7.0},
          {'ayah': '1:1', 'position': 2, 'start': 6.5, 'end': 7.5},
        ])),
        isNull,
      );
      expect(
        WordTimeline.tryParse(_payload(words: [
          {'ayah': '2:1', 'position': 1, 'start': 6.0, 'end': 7.0},
        ])),
        isNull,
      );
    });

    test('counts distinct word positions without counting recitation repeats', () {
      final timeline = WordTimeline.tryParse(_payload(words: [
        {'ayah': 'basmala', 'position': 1, 'start': 0.2, 'end': 0.4},
        {'ayah': 'basmala', 'position': 2, 'start': 0.5, 'end': 0.7},
        {'ayah': '1:7', 'position': 1, 'start': 30.0, 'end': 30.2},
        {'ayah': '1:7', 'position': 2, 'start': 30.3, 'end': 30.5},
        {'ayah': '1:7', 'position': 2, 'start': 30.6, 'end': 30.8, 'repeat': true},
      ]))!;
      expect(timeline.wordCountForAyah(7), 2);
      expect(timeline.wordCountForAyah(0), 2);
      expect(timeline.wordCountForAyah(3), isNull);
    });

    test('does not expose a count when word positions have gaps', () {
      final timeline = WordTimeline.tryParse(_payload(words: [
        {'ayah': '1:7', 'position': 1, 'start': 30.0, 'end': 30.2},
        {'ayah': '1:7', 'position': 3, 'start': 30.3, 'end': 30.5},
      ]))!;
      expect(timeline.wordCountForAyah(7), isNull);
    });

    test('exposes source flags as uncertain timing metadata', () {
      final certain = WordTimeline.tryParse(_payload())!;
      expect(certain.words.first.isTimingUncertain, isFalse);

      final flagged = WordTimeline.tryParse(_payload(words: [
        {
          'ayah': '1:1',
          'position': 1,
          'start': 5.4,
          'end': 5.76,
          'flags': ['aligner unsure'],
        },
      ]))!;
      expect(flagged.words.first.isTimingUncertain, isTrue);
      expect(flagged.words.first.flags, ['aligner unsure']);
    });

    test('keeps repeated words as separate ordered occurrences', () {
      final timeline = WordTimeline.tryParse(_payload(words: [
        {'ayah': '1:7', 'position': 9, 'start': 33.3, 'end': 34.0},
        {
          'ayah': '1:7',
          'position': 9,
          'start': 35.0,
          'end': 35.8,
          'repeat': true,
        },
      ]))!;
      expect(timeline.words.map((word) => word.occurrence), [1, 2]);
      expect(timeline.words.map((word) => word.key), ['7:9', '7:9']);
    });
  });

  group('MP3Quran v4 word timings', () {
    const url =
        'https://cdn.mp3quran.net/audio/mishary-alafasy/r1/001.mp3';

    test('parses ordered millisecond tuples and preserves repeated words', () {
      final timeline = WordTimeline.tryParseMp3QuranV4(
        {
          'data': {
            'surah': 1,
            'words': [
              [1, 1, 120, 450, 1],
              [1, 2, 460, 820, 1],
              [1, 2, 1200, 1500, 2],
            ],
          },
        },
        expectedSurah: 1,
        audioUrl: url,
        durationMs: 45000,
          expectedAyahCount: 1,
        audioSha256:
            '8ee25de09c572e0d90b05090253f4b5a4b33ce52390cc8e0ba30f144c9c55450',
      )!;

      expect(timeline.words.map((word) => word.position), [1, 2, 2]);
      expect(timeline.words.map((word) => word.occurrence), [1, 1, 2]);
      expect(timeline.wordAt(130)?.position, 1);
      expect(timeline.wordAt(1300)?.occurrence, 2);
      expect(timeline.audioUrl, url);
      expect(timeline.audioSha256, isNotEmpty);
    });

    test('rejects missing or out-of-range Ayah coverage', () {
      final missing = {
        'data': {
          'surah': 1,
          'words': [
            [1, 1, 100, 500, 1],
          ],
        },
      };
      expect(
        WordTimeline.tryParseMp3QuranV4(
          missing,
          expectedSurah: 1,
          audioUrl: url,
          durationMs: 45000,
          expectedAyahCount: 2,
        ),
        isNull,
      );
      final outOfRange = {
        'data': {
          'surah': 1,
          'words': [
            [1, 1, 100, 500, 1],
            [2, 1, 600, 900, 1],
          ],
        },
      };
      expect(
        WordTimeline.tryParseMp3QuranV4(
          outOfRange,
          expectedSurah: 1,
          audioUrl: url,
          durationMs: 45000,
          expectedAyahCount: 1,
        ),
        isNull,
      );
    });

    test('rejects wrong surah, invalid hashes, and overlapping timings', () {
      final payload = {
        'data': {
          'surah': 1,
          'words': [
            [1, 1, 100, 500, 1],
            [1, 2, 450, 700, 1],
          ],
        },
      };
      expect(
        WordTimeline.tryParseMp3QuranV4(
          payload,
          expectedSurah: 2,
          audioUrl: url,
          durationMs: 45000,
          expectedAyahCount: 1,
        ),
        isNull,
      );
      expect(
        WordTimeline.tryParseMp3QuranV4(
          payload,
          expectedSurah: 1,
          audioUrl: url,
          durationMs: 45000,
          expectedAyahCount: 1,
          audioSha256: 'bad',
        ),
        isNull,
      );
      expect(
        WordTimeline.tryParseMp3QuranV4(
          payload,
          expectedSurah: 1,
          audioUrl: url,
          durationMs: 45000,
          expectedAyahCount: 1,
        ),
        isNull,
      );
    });
  });

  group('matchesRecording', () {
    final audioUrl =
        'https://cdn.mp3quran.net/audio/muhammad-luhaidan/r1/001.mp3';
    const digest =
        '8ee25de09c572e0d90b05090253f4b5a4b33ce52390cc8e0ba30f144c9c55450';

    test('accepts complete timing bound to the exact downloaded recording', () {
      final timeline = WordTimeline.tryParse(
        _completeFatihaPayload(),
        expectedSurah: 1,
      )!;
      expect(
        timeline.matchesRecording(
          expectedAudioUrl: audioUrl,
          expectedAudioSha256: digest,
          expectedDurationMs: 20000,
          expectedAyahCount: 7,
        ),
        isTrue,
      );
    });

    test('rejects a different URL, file hash, or recording duration', () {
      final timeline = WordTimeline.tryParse(
        _completeFatihaPayload(),
        expectedSurah: 1,
      )!;
      expect(
        timeline.matchesRecording(
          expectedAudioUrl: 'https://example.com/other.mp3',
          expectedDurationMs: 20000,
          expectedAyahCount: 7,
        ),
        isFalse,
      );
      expect(
        timeline.matchesRecording(
          expectedAudioSha256: '0' * 64,
          expectedAyahCount: 7,
        ),
        isFalse,
      );
      expect(
        timeline.matchesRecording(
          expectedDurationMs: 24000,
          expectedAyahCount: 7,
        ),
        isFalse,
      );
    });

    test('rejects incomplete and out-of-range Ayah coverage', () {
      final incomplete = _completeFatihaWords()
          .where((word) => word['ayah'] != '1:4')
          .toList(growable: false);
      final incompleteTimeline = WordTimeline.tryParse(
        _completeFatihaPayload(words: incomplete),
        expectedSurah: 1,
      )!;
      expect(
        incompleteTimeline.matchesRecording(expectedAyahCount: 7),
        isFalse,
      );

      final outOfRange = [
        ..._completeFatihaWords(),
        {
          'ayah': '1:8',
          'position': 1,
          'start': 5.3,
          'end': 5.5,
        },
      ];
      final outOfRangeTimeline = WordTimeline.tryParse(
        _completeFatihaPayload(words: outOfRange),
        expectedSurah: 1,
      )!;
      expect(
        outOfRangeTimeline.matchesRecording(expectedAyahCount: 7),
        isFalse,
      );
    });
  });

  group('wordAt', () {
    final timeline = WordTimeline.tryParse(_payload())!;

    test('uses inclusive starts and exclusive ends', () {
      expect(timeline.wordAt(5399), isNull);
      expect(timeline.wordAt(5400)?.position, 1);
      expect(timeline.wordAt(5759)?.position, 1);
      expect(timeline.wordAt(5760), isNull);
      expect(timeline.wordAt(5800)?.position, 2);
    });

    test('returns null in pauses and after the final word', () {
      expect(timeline.wordAt(5800 + 700), isNull);
      expect(timeline.wordAt(10000), isNull);
    });

    test('selects the later repeated occurrence by audio position', () {
      final repeated = WordTimeline.tryParse(_payload(words: [
        {'ayah': '1:7', 'position': 9, 'start': 33.3, 'end': 34.0},
        {'ayah': '1:7', 'position': 9, 'start': 35.0, 'end': 35.8},
      ]))!;
      expect(repeated.wordAt(33400)?.occurrence, 1);
      expect(repeated.wordAt(35000)?.occurrence, 2);
    });
  });
}
