import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/quran/audio/quran_audio_controller.dart';
import 'package:noor/features/quran/audio/ayah_timeline.dart';

List<Map<String, Object?>> _raw() => [
  {'ayah': 1, 'start_time': 6000, 'end_time': 10000},
  {'ayah': 2, 'start_time': 10000, 'end_time': 15000},
  {'ayah': 3, 'start_time': 15000, 'end_time': 21000},
];

AyahTimeline _timeline() =>
    AyahTimeline.tryCreate(AyahTimeline.parseSpans(_raw())!)!;

void main() {
  group('parseSpans', () {
    test('parses numbers and numeric strings', () {
      final spans = AyahTimeline.parseSpans([
        {'ayah': '1', 'start_time': '6000', 'end_time': 10000},
      ])!;
      expect(spans.single.startMs, 6000);
      expect(spans.single.endMs, 10000);
    });

    test('ignores basmala and istiadhah rows so cached offline Surah timings stay valid', () {
      final spans = AyahTimeline.parseSpans([
        {'ayah': -1, 'start_time': 0, 'end_time': 1800},
        {'ayah': 0, 'start_time': 1800, 'end_time': 5000},
        {'ayah': 1, 'start_time': 5000, 'end_time': 9000},
        {'ayah': 2, 'start_time': 9000, 'end_time': 13000},
      ])!;
      expect(spans.map((span) => span.ayah), [1, 2]);
      expect(AyahTimeline.tryCreate(spans), isNotNull);
    });

    test('rejects non-list payloads', () {
      expect(AyahTimeline.parseSpans({'a': 1}), isNull);
      expect(AyahTimeline.parseSpans(null), isNull);
    });

    test('skips bad items and sorts by start', () {
      final spans = AyahTimeline.parseSpans([
        {'ayah': 2, 'start_time': 10000, 'end_time': 15000},
        {'ayah': 1, 'start_time': 6000, 'end_time': 10000},
        {'ayah': 3, 'start_time': 20000, 'end_time': 20000},
        'junk',
      ])!;
      expect(spans.map((s) => s.ayah), [1, 2]);
    });
  });

  group('reliability', () {
    test('accepts complete contiguous timing', () {
      expect(
        AyahTimeline.tryCreate(AyahTimeline.parseSpans(_raw())!),
        isNotNull,
      );
    });

    test('rejects missing ayah', () {
      final spans = AyahTimeline.parseSpans(_raw())!..removeAt(1);
      expect(AyahTimeline.isReliable(spans), isFalse);
    });

    test('rejects wrong expected ayah count', () {
      final spans = AyahTimeline.parseSpans(_raw())!;
      expect(AyahTimeline.isReliable(spans, expectedAyahCount: 7), isFalse);
      expect(AyahTimeline.isReliable(spans, expectedAyahCount: 3), isTrue);
    });

    test('rejects overlap', () {
      final spans = [const AyahSpan(1, 0, 5000), const AyahSpan(2, 4000, 9000)];
      expect(AyahTimeline.isReliable(spans), isFalse);
    });

    test('rejects timing that runs far past the audio length', () {
      final spans = AyahTimeline.parseSpans(_raw())!;
      expect(AyahTimeline.isReliable(spans, audioMs: 21000), isTrue);
      expect(AyahTimeline.isReliable(spans, audioMs: 23500), isTrue);
      expect(AyahTimeline.isReliable(spans, audioMs: 10000), isFalse);
    });

    test('rejects empty list', () {
      expect(AyahTimeline.isReliable(const []), isFalse);
    });
  });

  group('partial range timing', () {
    test('accepts a complete contiguous partial-Surah range', () {
      final timeline = AyahTimeline.tryCreateRange(
        const [
          AyahSpan(12, 1000, 2400),
          AyahSpan(13, 2400, 3900),
          AyahSpan(14, 3900, 5200),
        ],
        firstAyah: 12,
        lastAyah: 14,
        audioMs: 5200,
      );
      expect(timeline, isNotNull);
      expect(timeline!.ayahAt(2500), 13);
    });

    test('rejects missing or out-of-order verses', () {
      expect(
        AyahTimeline.tryCreateRange(
          const [AyahSpan(12, 1000, 2000), AyahSpan(14, 2000, 3000)],
          firstAyah: 12,
          lastAyah: 13,
        ),
        isNull,
      );
    });

    test('rejects timings that exceed the recording duration', () {
      expect(
        AyahTimeline.tryCreateRange(
          const [AyahSpan(12, 1000, 8000)],
          firstAyah: 12,
          lastAyah: 12,
          audioMs: 3000,
        ),
        isNull,
      );
    });
  });

  group('synchronized active ayah', () {
    test('active verified word takes precedence over a timing gap', () {
      expect(
        QuranAudioController.resolveSynchronizedAyah(
          activeWordAyah: 7,
          timelineAyah: null,
        ),
        7,
      );
    });

    test('Ayah timeline remains the fallback when no word is active', () {
      expect(
        QuranAudioController.resolveSynchronizedAyah(
          activeWordAyah: null,
          timelineAyah: 8,
        ),
        8,
      );
    });

    test('word timing wins if sources disagree at a boundary', () {
      expect(
        QuranAudioController.resolveSynchronizedAyah(
          activeWordAyah: 9,
          timelineAyah: 8,
        ),
        9,
      );
    });
  });

  group('ayahAt', () {
    test('no ayah during the intro', () {
      expect(_timeline().ayahAt(0), isNull);
      expect(_timeline().ayahAt(5999), isNull);
    });

    test('start inclusive, end exclusive', () {
      final t = _timeline();
      expect(t.ayahAt(6000), 1);
      expect(t.ayahAt(9999), 1);
      expect(t.ayahAt(10000), 2);
      expect(t.ayahAt(20999), 3);
      expect(t.ayahAt(21000), isNull);
    });

    test('gap returns null instead of a false ayah', () {
      final t = AyahTimeline.tryCreate(const [
        AyahSpan(1, 1000, 2000),
        AyahSpan(2, 3000, 4000),
      ])!;
      expect(t.ayahAt(2500), isNull);
      expect(t.ayahAt(3000), 2);
    });

    test('works for a long surah', () {
      final spans = [
        for (var i = 0; i < 286; i++)
          AyahSpan(i + 1, 6000 + i * 25000, 6000 + (i + 1) * 25000),
      ];
      final t = AyahTimeline.tryCreate(spans)!;
      expect(t.ayahAt(6000 + 285 * 25000 + 1), 286);
      expect(t.ayahAt(6000 + 100 * 25000), 101);
    });
  });

  group('seek helper', () {
    test('spanFor gives the start used for seeking', () {
      final t = _timeline();
      expect(t.spanFor(2)!.startMs, 10000);
      expect(t.spanFor(9), isNull);
      expect(t.ayahAt(t.spanFor(3)!.startMs), 3);
    });
  });
}
