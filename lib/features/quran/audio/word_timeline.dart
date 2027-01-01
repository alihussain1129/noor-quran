/// One occurrence of a Quran word in a specific recording.
///
/// [position] follows Quran.com/QUL word numbering. [occurrence] distinguishes
/// repeated recitations of the same written word; repeated words are kept in
/// audio order rather than collapsed by their key. Ayah zero represents the
/// separately displayed opening basmala.
class WordSpan {
  const WordSpan({
    required this.ayah,
    required this.position,
    required this.occurrence,
    required this.startMs,
    required this.endMs,
    this.flags = const <String>[],
  });

  final int ayah;
  final int position;
  final int occurrence;
  final int startMs;
  final int endMs;
  final List<String> flags;

  String get key => ayah == 0 ? 'basmala:$position' : '$ayah:$position';

  /// The source marks these alignments for manual listening review.
  bool get isTimingUncertain => flags.isNotEmpty;
}

/// Word-level timing bound to one exact audio recording.
const int AyahTimingDurationToleranceMs = 3000;

class WordTimeline {
  WordTimeline._({
    required this.surah,
    required this.audioUrl,
    required this.audioSha256,
    required this.durationMs,
    required this.words,
  });

  final int surah;
  final String audioUrl;
  final String audioSha256;
  final int durationMs;
  final List<WordSpan> words;

  static WordTimeline? tryParse(Object? raw, {int? expectedSurah}) {
    if (raw is! Map) return null;
    final surah = _asInt(raw['surah']);
    final audio = raw['audio'];
    final wordsRaw = raw['words'];
    if (surah == null ||
        surah < 1 ||
        surah > 114 ||
        (expectedSurah != null && surah != expectedSurah) ||
        audio is! Map ||
        wordsRaw is! List) {
      return null;
    }

    final audioUrl = audio['url'];
    final sha = audio['sha256'];
    final duration = _asInt(
      audio['duration'] is num
          ? ((audio['duration'] as num) * 1000).round()
          : audio['duration'],
    );
    if (audioUrl is! String ||
        !audioUrl.startsWith('https://') ||
        sha is! String ||
        !RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(sha) ||
        duration == null ||
        duration <= 0) {
      return null;
    }

    final words = <WordSpan>[];
    final occurrences = <String, int>{};
    for (final item in wordsRaw) {
      if (item is! Map) return null;
      final ayahKey = item['ayah'];
      final position = _asInt(item['position']);
      final start = _secondsToMs(item['start']);
      final end = _secondsToMs(item['end']);
      if (ayahKey is! String ||
          position == null ||
          position < 1 ||
          start == null ||
          end == null ||
          start < 0 ||
          end <= start ||
          end > duration + 3000) {
        return null;
      }

      final isBasmala = ayahKey == 'basmala';
      final match = isBasmala
          ? null
          : RegExp(r'^([1-9][0-9]*):([1-9][0-9]*)$')
              .firstMatch(ayahKey);
      if (!isBasmala && match == null) return null;
      final wordSurah = isBasmala ? surah : int.parse(match!.group(1)!);
      final ayah = isBasmala ? 0 : int.parse(match!.group(2)!);
      if (wordSurah != surah || ayah < 0) return null;

      final key = isBasmala ? 'basmala:$position' : '$ayah:$position';
      final occurrence = (occurrences[key] ?? 0) + 1;
      occurrences[key] = occurrence;
      final flagsRaw = item['flags'];
      final flags = flagsRaw is List
          ? flagsRaw.whereType<String>().toList(growable: false)
          : const <String>[];
      words.add(
        WordSpan(
          ayah: ayah,
          position: position,
          occurrence: occurrence,
          startMs: start,
          endMs: end,
          flags: List.unmodifiable(flags),
        ),
      );
    }

    if (words.isEmpty) return null;
    for (var i = 0; i < words.length; i++) {
      final word = words[i];
      if (i > 0 && word.startMs < words[i - 1].startMs) return null;
      if (i > 0 && word.startMs < words[i - 1].endMs) return null;
    }

    return WordTimeline._(
      surah: surah,
      audioUrl: audioUrl,
      audioSha256: sha.toLowerCase(),
      durationMs: duration,
      words: List.unmodifiable(words),
    );
  }

  /// Parses MP3Quran API v4 word timing tuples:
  /// [ayah, word_position, start_ms, end_ms, occurrence].
  ///
  /// This adapter is not enabled for app playback while the separate provider
  /// timing source remains pending owner review in the content registry.
  ///
  /// The timing response is tied to the exact chapter recording URL supplied
  /// by the caller. A local-file SHA is attached when available so later
  /// validation can reject timings for a replaced download.
  static WordTimeline? tryParseMp3QuranV4(
    Object? raw, {
    required int expectedSurah,
    required String audioUrl,
    required int durationMs,
    required int expectedAyahCount,
    String audioSha256 = '',
  }) {
    final data = raw is Map && raw['data'] is Map
        ? raw['data'] as Map
        : raw;
    if (data is! Map ||
        _asInt(data['surah']) != expectedSurah ||
        expectedSurah < 1 ||
        expectedSurah > 114 ||
        !audioUrl.startsWith('https://') ||
        durationMs <= 0 ||
        expectedAyahCount <= 0 ||
        (audioSha256.isNotEmpty &&
            !RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(audioSha256))) {
      return null;
    }
    final rawWords = data['words'];
    if (rawWords is! List || rawWords.isEmpty) return null;

    final words = <WordSpan>[];
    final occurrences = <String, int>{};
    for (final item in rawWords) {
      if (item is! List || item.length < 4) return null;
      final ayah = _asInt(item[0]);
      final position = _asInt(item[1]);
      final start = _asInt(item[2]);
      final end = _asInt(item[3]);
      final suppliedOccurrence = item.length > 4 ? _asInt(item[4]) : null;
      if (ayah == null ||
          ayah < 1 ||
          ayah > expectedAyahCount ||
          position == null ||
          position < 1 ||
          start == null ||
          end == null ||
          start < 0 ||
          end <= start ||
          end > durationMs + 3000 ||
          (suppliedOccurrence != null && suppliedOccurrence < 1)) {
        return null;
      }
      final key = '$ayah:$position';
      final occurrence = suppliedOccurrence ?? ((occurrences[key] ?? 0) + 1);
      occurrences[key] = occurrence;
      words.add(
        WordSpan(
          ayah: ayah,
          position: position,
          occurrence: occurrence,
          startMs: start,
          endMs: end,
        ),
      );
    }

    for (var i = 1; i < words.length; i++) {
      if (words[i].startMs < words[i - 1].startMs ||
          words[i].startMs < words[i - 1].endMs) {
        return null;
      }
    }

    final timeline = WordTimeline._(
      surah: expectedSurah,
      audioUrl: audioUrl,
      audioSha256: audioSha256.toLowerCase(),
      durationMs: durationMs,
      words: List.unmodifiable(words),
    );
    // A partial response must not create a misleading live highlight. Every
    // Ayah needs a contiguous word-position sequence before this is accepted.
    for (var ayah = 1; ayah <= expectedAyahCount; ayah++) {
      if (timeline.wordCountForAyah(ayah) == null) return null;
    }
    return timeline;
  }
  /// Confirms that these timings belong to the selected recording and
  /// contain a complete word sequence for every Ayah in the Surah.
  ///
  /// When audio is downloaded, its SHA-256 is the strongest identity check.
  /// Streaming playback uses the exact provider URL and decoded duration.
  bool matchesRecording({
    String? expectedAudioUrl,
    String? expectedAudioSha256,
    int? expectedDurationMs,
    required int expectedAyahCount,
  }) {
    if (expectedAyahCount < 1 ||
        (expectedAudioUrl != null && audioUrl != expectedAudioUrl) ||
        (expectedAudioSha256 != null &&
            expectedAudioSha256.isNotEmpty &&
            audioSha256 != expectedAudioSha256.toLowerCase()) ||
        (expectedDurationMs != null &&
            (durationMs - expectedDurationMs).abs() >
                AyahTimingDurationToleranceMs)) {
      return false;
    }
    for (final word in words) {
      if (word.ayah < 0 || word.ayah > expectedAyahCount) return false;
    }
    for (var ayah = 1; ayah <= expectedAyahCount; ayah++) {
      if (wordCountForAyah(ayah) == null) return false;
    }
    return true;
  }

  /// Number of distinct Quran.com word positions represented for an ayah.
  /// Repeated recitations keep the same position and do not inflate this count.
  int? wordCountForAyah(int ayah) {
    final positions = <int>{};
    for (final word in words) {
      if (word.ayah == ayah) positions.add(word.position);
    }
    if (positions.isEmpty) return null;
    final maximum = positions.reduce((a, b) => a > b ? a : b);
    if (positions.length != maximum) return null;
    for (var position = 1; position <= maximum; position++) {
      if (!positions.contains(position)) return null;
    }
    return maximum;
  }

  /// Returns the word occurrence active at [positionMs].
  /// Gaps, the recitation intro, and trailing silence return null.
  WordSpan? wordAt(int positionMs) {
    var low = 0;
    var high = words.length - 1;
    var found = -1;
    while (low <= high) {
      final mid = (low + high) >> 1;
      if (words[mid].startMs <= positionMs) {
        found = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    if (found < 0) return null;
    final word = words[found];
    return positionMs < word.endMs ? word : null;
  }

  static int? _secondsToMs(Object? value) {
    if (value is num) {
      if (!value.isFinite || value < 0) return null;
      return (value * 1000).round();
    }
    return null;
  }

  static int? _asInt(Object? value) {
    if (value is int) return value;
    if (value is num && value.isFinite && value == value.roundToDouble()) {
      return value.toInt();
    }
    if (value is String) return int.tryParse(value);
    return null;
  }
}