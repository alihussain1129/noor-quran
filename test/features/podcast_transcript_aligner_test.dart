import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/quran/audio/podcast_transcript_aligner.dart';

void main() {
  group('PodcastTranscriptAligner.parseWebVtt', () {
    test('parses timestamped word cues and cue identifiers', () {
      const source = '''
WEBVTT

word-1
00:00:01.000 --> 00:00:01.450
بِسْمِ

word-2
00:00:01.500 --> 00:00:02.000
اللَّهِ
''';

      final cues = PodcastTranscriptAligner.parseWebVtt(source);
      expect(cues, hasLength(2));
      expect(cues[0].startMs, 1000);
      expect(cues[0].endMs, 1450);
      expect(cues[1].text, 'اللَّهِ');
    });

    test('rejects overlapping or out-of-order cues', () {
      const source = '''
WEBVTT

00:00:02.000 --> 00:00:03.000
الرَّحْمَٰنِ

00:00:01.000 --> 00:00:02.500
الرَّحِيمِ
''';
      expect(PodcastTranscriptAligner.parseWebVtt(source), isEmpty);
    });
  });

  group('PodcastTranscriptAligner.alignWordCues', () {
    test('aligns exact one-word cues to Quran word positions', () {
      const cues = [
        PodcastTranscriptCue(startMs: 100, endMs: 400, text: 'بِسْمِ'),
        PodcastTranscriptCue(startMs: 450, endMs: 800, text: 'اللَّهِ'),
      ];
      final aligned = PodcastTranscriptAligner.alignWordCues(
        cues: cues,
        expectedWords: const [
          (ayah: 1, position: 1, text: 'بسم'),
          (ayah: 1, position: 2, text: 'الله'),
        ],
      );

      expect(aligned, hasLength(2));
      expect(aligned![0].ayah, 1);
      expect(aligned[0].position, 1);
      expect(aligned[1].position, 2);
    });

    test('rejects multi-word cues instead of inventing word timings', () {
      const cues = [
        PodcastTranscriptCue(
          startMs: 100,
          endMs: 800,
          text: 'بِسْمِ اللَّهِ',
        ),
      ];
      expect(
        PodcastTranscriptAligner.alignWordCues(
          cues: cues,
          expectedWords: const [
            (ayah: 1, position: 1, text: 'بسم'),
            (ayah: 1, position: 2, text: 'الله'),
          ],
        ),
        isNull,
      );
    });

    test('rejects transcript text that does not match the Quran sequence', () {
      const cues = [
        PodcastTranscriptCue(startMs: 100, endMs: 400, text: 'الْحَمْدُ'),
      ];
      expect(
        PodcastTranscriptAligner.alignWordCues(
          cues: cues,
          expectedWords: const [
            (ayah: 1, position: 1, text: 'بسم'),
          ],
        ),
        isNull,
      );
    });
  });
}
