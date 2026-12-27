/// One occurrence of a Quran word in a specific recording.
///
/// [position] follows Quran.com/QUL word numbering. [occurrence] distinguishes
/// repeated recitations of the same written word; repeated words are kept in
/// audio order rather than collapsed by their key.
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

  String get key => '$ayah:$position';
}

/// Word-level timing bound to one exact audio recording.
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
    final duration = _asInt(audio['duration'] is num
        ? (audio['duration'] as num * 1000).round()
        : audio['duration']);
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
          : RegExp(r'^([1-9][0-9]*):([1-9][0-9]*)

      final key = isBasmala ? 'basmala:$position' : '$ayah:$position';
      final occurrence = (occurrences[key] ?? 0) + 1;
      occurrences[key] = occurrence;
      final flagsRaw = item['flags'];
      final flags = flagsRaw is List
          ? flagsRaw.whereType<String>().toList(growable: false)
          : const <String>[];
      words.add(WordSpan(
        ayah: ayah,
        position: position,
        occurrence: occurrence,
        startMs: start,
        endMs: end,
        flags: List.unmodifiable(flags),
      ));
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
)
              .firstMatch(ayahKey);
      if (!isBasmala && match == null) return null;
      final wordSurah = isBasmala ? surah : int.parse(match!.group(1)!);
      final ayah = isBasmala ? 0 : int.parse(match!.group(2)!);
      if (wordSurah != surah || ayah < 0) return null;

      final key = '$ayah:$position';
      final occurrence = (occurrences[key] ?? 0) + 1;
      occurrences[key] = occurrence;
      final flagsRaw = item['flags'];
      final flags = flagsRaw is List
          ? flagsRaw.whereType<String>().toList(growable: false)
          : const <String>[];
      words.add(WordSpan(
        ayah: ayah,
        position: position,
        occurrence: occurrence,
        startMs: start,
        endMs: end,
        flags: List.unmodifiable(flags),
      ));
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
