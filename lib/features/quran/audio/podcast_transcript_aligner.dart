import 'package:noor/features/quran/audio/word_timeline.dart';

/// A timestamped text cue from a podcast WebVTT transcript.
class PodcastTranscriptCue {
  const PodcastTranscriptCue({
    required this.startMs,
    required this.endMs,
    required this.text,
  });

  final int startMs;
  final int endMs;
  final String text;
}

/// Parses word-granular podcast WebVTT transcripts and aligns them to the
/// known Quran word sequence. Multi-word cues are deliberately rejected:
/// distributing one sentence-level cue over several words would invent
/// timestamps and create misleading highlights.
class PodcastTranscriptAligner {
  const PodcastTranscriptAligner._();

  static List<PodcastTranscriptCue> parseWebVtt(String source) {
    final normalized = source
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n');
    final lines = normalized.split('\n');
    final cues = <PodcastTranscriptCue>[];
    var index = 0;

    while (index < lines.length) {
      final line = lines[index].trim();
      if (line.isEmpty ||
          line == 'WEBVTT' ||
          line.startsWith('NOTE') ||
          line.startsWith('STYLE') ||
          line.startsWith('REGION')) {
        index++;
        continue;
      }

      // A cue identifier may appear before its timestamp line.
      var timingLine = line;
      if (!line.contains('-->')) {
        if (index + 1 >= lines.length ||
            !lines[index + 1].contains('-->')) {
          index++;
          continue;
        }
        timingLine = lines[++index].trim();
      }

      final match = RegExp(
        r'^(\d{2,}:\d{2}:\d{2}[.,]\d{3}|\d{2}:\d{2}[.,]\d{3})\s+-->\s+'
        r'(\d{2,}:\d{2}:\d{2}[.,]\d{3}|\d{2}:\d{2}[.,]\d{3})',
      ).firstMatch(timingLine);
      if (match == null) {
        index++;
        continue;
      }

      final start = _parseTimestamp(match.group(1)!);
      final end = _parseTimestamp(match.group(2)!);
      index++;
      final textLines = <String>[];
      while (index < lines.length && lines[index].trim().isNotEmpty) {
        textLines.add(lines[index].trim());
        index++;
      }
      if (start == null || end == null || end <= start || textLines.isEmpty) {
        continue;
      }

      final cueText = _cleanCueText(textLines.join(' '));
      if (cueText.isNotEmpty) {
        cues.add(PodcastTranscriptCue(
          startMs: start,
          endMs: end,
          text: cueText,
        ));
      }
    }

    for (var i = 1; i < cues.length; i++) {
      if (cues[i].startMs < cues[i - 1].startMs ||
          cues[i].startMs < cues[i - 1].endMs) {
        return const [];
      }
    }
    return List.unmodifiable(cues);
  }

  /// Aligns one Arabic word per transcript cue to the expected Quran words.
  /// Returns null unless the complete passage matches in order.
  static List<WordSpan>? alignWordCues({
    required List<PodcastTranscriptCue> cues,
    required List<({int ayah, int position, String text})> expectedWords,
  }) {
    if (cues.isEmpty || expectedWords.isEmpty ||
        cues.length != expectedWords.length) {
      return null;
    }

    final words = <WordSpan>[];
    for (var i = 0; i < cues.length; i++) {
      final cue = cues[i];
      final expected = expectedWords[i];
      final cueTokens = _arabicTokens(cue.text);
      if (cueTokens.length != 1 ||
          expected.ayah < 1 ||
          expected.position < 1 ||
          _normalizeArabic(cueTokens.single) !=
              _normalizeArabic(expected.text)) {
        return null;
      }
      words.add(WordSpan(
        ayah: expected.ayah,
        position: expected.position,
        occurrence: 1,
        startMs: cue.startMs,
        endMs: cue.endMs,
      ));
    }
    return List.unmodifiable(words);
  }

  static int? _parseTimestamp(String value) {
    final normalized = value.replaceAll(',', '.');
    final parts = normalized.split(':');
    if (parts.length != 2 && parts.length != 3) return null;
    final secondsParts = parts.last.split('.');
    if (secondsParts.length != 2) return null;
    final hours = parts.length == 3 ? int.tryParse(parts[0]) : 0;
    final minutes = int.tryParse(parts[parts.length - 2]);
    final seconds = int.tryParse(secondsParts[0]);
    final millis = int.tryParse(secondsParts[1]);
    if (hours == null || minutes == null || seconds == null ||
        millis == null || minutes > 59 || seconds > 59 ||
        millis > 999) {
      return null;
    }
    return ((hours * 3600 + minutes * 60 + seconds) * 1000) + millis;
  }

  static String _cleanCueText(String value) => value
      .replaceAll(RegExp(r'<[^>]*>'), '')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&nbsp;', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static List<String> _arabicTokens(String value) {
    final cleaned = value.replaceAll(
      RegExp(r'[\u064B-\u065F\u0670\u0640]'),
      '',
    );
    return cleaned
        .split(RegExp(r'\s+'))
        .map((token) => token.replaceAll(
              RegExp(r'^[^\u0600-\u06FF]+|[^\u0600-\u06FF]+$'),
              '',
            ))
        .where((token) => token.isNotEmpty)
        .toList(growable: false);
  }

  static String _normalizeArabic(String value) => value
      .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), '')
      .replaceAll(RegExp(r'[أإآٱ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي')
      .replaceAll('ء', '');
}
