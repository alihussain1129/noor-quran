import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../features/quran/data/surah_meta_data.dart';

const tafseerPackFormat = 'noor-tafseer-pack';
const tafseerPackVersion = 1;

const _maxChars = 60 * 1024 * 1024;
const _textFormats = {'plain', 'markdown', 'html'};
const _rtlLanguages = {'ar', 'dv', 'fa', 'he', 'ps', 'sd', 'ug', 'ur'};

class InvalidTafseerPack implements Exception {
  const InvalidTafseerPack(this.message);
  final String message;
  @override
  String toString() => 'Invalid tafseer pack: $message';
}

class TafseerPackEntryData {
  const TafseerPackEntryData({
    required this.surah,
    required this.ayahStart,
    required this.ayahEnd,
    required this.body,
  });

  final int surah;
  final int ayahStart;
  final int ayahEnd;

  /// Exactly as given in the file. Never trimmed, cleaned or rewritten.
  final String body;

  int get ayahCount => ayahEnd - ayahStart + 1;
}

/// A tafseer pack read from a file. Nothing here says anything about the
/// licence: that is decided only in the content registry, by the owner, and a
/// pack file can never clear itself.
class TafseerPackFile {
  const TafseerPackFile({
    required this.id,
    required this.title,
    required this.author,
    required this.language,
    required this.textFormat,
    required this.sourceId,
    required this.sourceName,
    required this.entries,
    required this.checksumSha256,
    this.publisher,
    this.edition,
    this.sourceUrl,
    this.attribution,
  });

  final String id;
  final String title;
  final String author;
  final String language;
  final String textFormat;
  final String sourceId;
  final String sourceName;
  final String? publisher;
  final String? edition;
  final String? sourceUrl;
  final String? attribution;
  final List<TafseerPackEntryData> entries;

  /// SHA-256 of the whole file text, to show which exact file was reviewed.
  final String checksumSha256;

  String get direction => _rtlLanguages.contains(language) ? 'rtl' : 'ltr';

  /// How many ayahs have a tafseer entry. A pack may be partial.
  int get ayahsCovered => entries.fold(0, (n, e) => n + e.ayahCount);
}

Object? _decode(String raw) {
  try {
    return jsonDecode(raw);
  } on FormatException {
    throw const InvalidTafseerPack('the file is not valid JSON');
  }
}

String _need(Map<String, dynamic> m, String key) {
  final v = m[key];
  if (v is! String || v.trim().isEmpty) {
    throw InvalidTafseerPack('"$key" is missing or empty');
  }
  return v;
}

String? _opt(Map<String, dynamic> m, String key) {
  final v = m[key];
  if (v == null) return null;
  if (v is! String) {
    throw InvalidTafseerPack('"$key" must be text');
  }
  return v.trim().isEmpty ? null : v;
}

/// Reads and checks a pack file. Throws [InvalidTafseerPack] on anything
/// wrong. Unknown extra keys are ignored. Entry text is kept exactly.
TafseerPackFile parseTafseerPack(String raw) {
  if (raw.length > _maxChars) {
    throw const InvalidTafseerPack('the file is too large');
  }
  final j = _decode(raw);
  if (j is! Map<String, dynamic>) {
    throw const InvalidTafseerPack('the file must hold one JSON object');
  }
  if (j['format'] != tafseerPackFormat) {
    throw const InvalidTafseerPack('this is not a noor-tafseer-pack file');
  }
  if (j['v'] != tafseerPackVersion) {
    throw InvalidTafseerPack(
      'unsupported version ${j['v']} (expected $tafseerPackVersion)',
    );
  }

  final id = _need(j, 'id');
  if (!RegExp(r'^[a-z0-9_]{3,60}$').hasMatch(id)) {
    throw InvalidTafseerPack(
      'id "$id" must be 3-60 characters: a-z, 0-9 and underscore only',
    );
  }
  final sourceId = _need(j, 'sourceId');
  if (!RegExp(r'^[a-z0-9_]{3,60}$').hasMatch(sourceId)) {
    throw InvalidTafseerPack(
      'sourceId "$sourceId" must be 3-60 characters: a-z, 0-9 and underscore',
    );
  }
  final language = _need(j, 'language');
  if (!RegExp(r'^[a-z]{2,3}$').hasMatch(language)) {
    throw InvalidTafseerPack('language "$language" must be a short code');
  }
  final textFormat = _need(j, 'textFormat');
  if (!_textFormats.contains(textFormat)) {
    throw InvalidTafseerPack(
      'textFormat "$textFormat" must be plain, markdown or html',
    );
  }

  final list = j['entries'];
  if (list is! List || list.isEmpty) {
    throw const InvalidTafseerPack('"entries" must be a non-empty list');
  }
  final entries = <TafseerPackEntryData>[];
  for (var i = 0; i < list.length; i++) {
    final e = list[i];
    if (e is! Map) {
      throw InvalidTafseerPack('entry $i is not an object');
    }
    final s = e['surah'];
    final a = e['ayahStart'];
    final b = e['ayahEnd'];
    final body = e['body'];
    if (s is! int || a is! int || b is! int) {
      throw InvalidTafseerPack(
        'entry $i: surah, ayahStart and ayahEnd must be whole numbers',
      );
    }
    if (body is! String || body.trim().isEmpty) {
      throw InvalidTafseerPack('entry $i: body is missing or empty');
    }
    if (s < 1 || s > surahMetaData.length) {
      throw InvalidTafseerPack('entry $i: surah $s does not exist');
    }
    if (a < 1) {
      throw InvalidTafseerPack('entry $i: ayahStart must be 1 or more');
    }
    if (b < a) {
      throw InvalidTafseerPack('entry $i: ayahEnd is before ayahStart');
    }
    if (b > surahMetaData[s - 1].ayahs) {
      throw InvalidTafseerPack(
        'entry $i: surah $s has only ${surahMetaData[s - 1].ayahs} ayahs',
      );
    }
    entries.add(
      TafseerPackEntryData(surah: s, ayahStart: a, ayahEnd: b, body: body),
    );
  }

  final sorted = [...entries]
    ..sort(
      (x, y) => x.surah != y.surah
          ? x.surah.compareTo(y.surah)
          : x.ayahStart.compareTo(y.ayahStart),
    );
  for (var i = 1; i < sorted.length; i++) {
    final prev = sorted[i - 1];
    final cur = sorted[i];
    if (cur.surah == prev.surah && cur.ayahStart <= prev.ayahEnd) {
      throw InvalidTafseerPack(
        'entries overlap in surah ${cur.surah} at ayah ${cur.ayahStart}',
      );
    }
  }

  return TafseerPackFile(
    id: id,
    title: _need(j, 'title'),
    author: _need(j, 'author'),
    language: language,
    textFormat: textFormat,
    sourceId: sourceId,
    sourceName: _need(j, 'sourceName'),
    publisher: _opt(j, 'publisher'),
    edition: _opt(j, 'edition'),
    sourceUrl: _opt(j, 'sourceUrl'),
    attribution: _opt(j, 'attribution'),
    entries: entries,
    checksumSha256: sha256.convert(utf8.encode(raw)).toString(),
  );
}
