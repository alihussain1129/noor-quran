/// One recited ayah inside a surah recording, in milliseconds from the
/// start of the audio file.
class AyahSpan {
  const AyahSpan(this.ayah, this.startMs, this.endMs);

  final int ayah;
  final int startMs;
  final int endMs;
}

/// Validated ayah timing for one surah recording.
class AyahTimeline {
  AyahTimeline._(this.spans);

  final List<AyahSpan> spans;

  /// Timing may end slightly after the audio (trailing silence differences);
  /// anything beyond this means the timing belongs to a different recording.
  static const int durationToleranceMs = 3000;

  /// Parses the API list. Invalid items are skipped; the result is sorted by
  /// start time. Returns null when the payload is not a list.
  static List<AyahSpan>? parseSpans(Object? raw) {
    if (raw is! List) return null;
    final spans = <AyahSpan>[];
    for (final item in raw) {
      if (item is! Map) continue;
      final ayah = int.tryParse('${item['ayah']}');
      final start = int.tryParse('${item['start_time']}');
      final end = int.tryParse('${item['end_time']}');
      // MP3Quran timing feeds may include ayah 0 (basmala) and -1
      // (isti'adhah). The Surah reader highlights Quran ayahs 1..n only;
      // retaining either preface row makes the completeness check reject the
      // entire otherwise-valid timeline.
      if (ayah == null || ayah < 1 || start == null || end == null) continue;
      if (start < 0 || end <= start) continue;
      spans.add(AyahSpan(ayah, start, end));
    }
    spans.sort((a, b) => a.startMs.compareTo(b.startMs));
    return spans;
  }

  /// True only when the spans are complete (ayahs 1..n in order), ordered,
  /// non-overlapping, and do not run past the real audio length.
  static bool isReliable(
    List<AyahSpan> spans, {
    int? audioMs,
    int? expectedAyahCount,
  }) {
    if (spans.isEmpty) return false;
    if (expectedAyahCount != null && spans.length != expectedAyahCount) {
      return false;
    }
    var previousEnd = 0;
    for (var i = 0; i < spans.length; i++) {
      final span = spans[i];
      if (span.ayah != i + 1) return false;
      if (span.startMs < 0 || span.endMs <= span.startMs) return false;
      if (span.startMs < previousEnd) return false;
      previousEnd = span.endMs;
    }
    if (audioMs != null && previousEnd > audioMs + durationToleranceMs) {
      return false;
    }
    return true;
  }

  static AyahTimeline? tryCreate(
    List<AyahSpan> spans, {
    int? audioMs,
    int? expectedAyahCount,
  }) {
    if (!isReliable(
      spans,
      audioMs: audioMs,
      expectedAyahCount: expectedAyahCount,
    )) {
      return null;
    }
    return AyahTimeline._(List.unmodifiable(spans));
  }

  /// Validates an exact partial-Surah range for a single Taraweeh episode.
  static AyahTimeline? tryCreateRange(
    List<AyahSpan> spans, {
    required int firstAyah,
    required int lastAyah,
    int? audioMs,
  }) {
    if (firstAyah < 1 || lastAyah < firstAyah || spans.isEmpty) return null;
    if (spans.length != lastAyah - firstAyah + 1) return null;
    var previousEnd = -1;
    for (var i = 0; i < spans.length; i++) {
      final span = spans[i];
      if (span.ayah != firstAyah + i ||
          span.startMs < 0 ||
          span.endMs <= span.startMs ||
          (i > 0 && span.startMs < previousEnd)) {
        return null;
      }
      previousEnd = span.endMs;
    }
    if (audioMs != null &&
        previousEnd > audioMs + durationToleranceMs) {
      return null;
    }
    return AyahTimeline._(List.unmodifiable(spans));
  }

  /// Ayah being recited at [positionMs]. Start is inclusive, end is
  /// exclusive. Returns null before the first ayah (isti'adha/basmala intro),
  /// in any gap, and after the last ayah, so no false highlight is shown.
  int? ayahAt(int positionMs) {
    var low = 0;
    var high = spans.length - 1;
    var found = -1;
    while (low <= high) {
      final mid = (low + high) >> 1;
      if (spans[mid].startMs <= positionMs) {
        found = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    if (found < 0) return null;
    final span = spans[found];
    return positionMs < span.endMs ? span.ayah : null;
  }

  /// Ayah to show at [positionMs] given the ayah [current] being shown.
  /// Null before the first ayah starts (intro); inside a gap or after the
  /// last ayah the previous ayah is kept instead of flickering.
  int? followAt(int positionMs, int? current) {
    final ayah = ayahAt(positionMs);
    if (ayah != null) return ayah;
    if (positionMs < spans.first.startMs) return null;
    return current;
  }

  AyahSpan? spanFor(int ayah) {
    for (final span in spans) {
      if (span.ayah == ayah) return span;
    }
    return null;
  }
}
