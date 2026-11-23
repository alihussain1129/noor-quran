import 'dart:convert';

import 'package:crypto/crypto.dart';

const duasPackFormat = 'noor-duas-pack';
const duasPackVersion = 1;

const _maxChars = 20 * 1024 * 1024;
final _idPattern = RegExp(r'^[a-z0-9_]{3,60}$');
final _entryIdPattern = RegExp(r'^[a-z0-9_]{1,60}$');
final _langPattern = RegExp(r'^[a-z]{2,3}$');

class InvalidDuasPack implements Exception {
  const InvalidDuasPack(this.message);
  final String message;
  @override
  String toString() => 'Invalid duas pack: $message';
}

class DuaEntryData {
  const DuaEntryData({
    required this.entryId,
    required this.category,
    required this.arabic,
    this.title,
    this.transliteration,
    this.translations = const {},
    this.reference,
  });

  /// Unique inside the pack.
  final String entryId;
  final String category;
  final String? title;

  /// Exactly as given in the file. Never trimmed, cleaned or rewritten.
  final String arabic;
  final String? transliteration;

  /// Language code to text, exactly as given.
  final Map<String, String> translations;

  /// Where the source says this dua comes from. Shown as given.
  final String? reference;
}

/// A duas pack read from a file. Nothing here says anything about the
/// licence: that is decided only in the content registry, by the owner, and a
/// pack file can never clear itself.
class DuasPackFile {
  const DuasPackFile({
    required this.id,
    required this.title,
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
  final String sourceId;
  final String sourceName;
  final String? publisher;
  final String? edition;
  final String? sourceUrl;
  final String? attribution;
  final List<DuaEntryData> entries;

  /// SHA-256 of the whole file text, to show which exact file was reviewed.
  final String checksumSha256;
}

Object? _decode(String raw) {
  try {
    return jsonDecode(raw);
  } on FormatException {
    throw const InvalidDuasPack('the file is not valid JSON');
  }
}

String _need(Map<Object?, Object?> m, String key, {String where = ''}) {
  final v = m[key];
  if (v is! String || v.trim().isEmpty) {
    throw InvalidDuasPack('$where"$key" is missing or empty');
  }
  return v;
}

String? _opt(Map<Object?, Object?> m, String key, {String where = ''}) {
  final v = m[key];
  if (v == null) return null;
  if (v is! String) {
    throw InvalidDuasPack('$where"$key" must be text');
  }
  return v.trim().isEmpty ? null : v;
}

/// Reads and checks a pack file. Throws [InvalidDuasPack] on anything wrong.
/// Unknown extra keys are ignored. Dua text is kept exactly.
DuasPackFile parseDuasPack(String raw) {
  if (raw.length > _maxChars) {
    throw const InvalidDuasPack('the file is too large');
  }
  final j = _decode(raw);
  if (j is! Map) {
    throw const InvalidDuasPack('the file must hold one JSON object');
  }
  if (j['format'] != duasPackFormat) {
    throw const InvalidDuasPack('this is not a noor-duas-pack file');
  }
  if (j['v'] != duasPackVersion) {
    throw InvalidDuasPack(
      'unsupported version ${j['v']} (expected $duasPackVersion)',
    );
  }

  final id = _need(j, 'id');
  if (!_idPattern.hasMatch(id)) {
    throw InvalidDuasPack(
      'id "$id" must be 3-60 characters: a-z, 0-9 and underscore only',
    );
  }
  final sourceId = _need(j, 'sourceId');
  if (!_idPattern.hasMatch(sourceId)) {
    throw InvalidDuasPack(
      'sourceId "$sourceId" must be 3-60 characters: a-z, 0-9 and underscore',
    );
  }

  final list = j['entries'];
  if (list is! List || list.isEmpty) {
    throw const InvalidDuasPack('"entries" must be a non-empty list');
  }
  final entries = <DuaEntryData>[];
  final seen = <String>{};
  for (var i = 0; i < list.length; i++) {
    final e = list[i];
    if (e is! Map) {
      throw InvalidDuasPack('entry $i is not an object');
    }
    final where = 'entry $i: ';
    final entryId = _need(e, 'id', where: where);
    if (!_entryIdPattern.hasMatch(entryId)) {
      throw InvalidDuasPack(
        '${where}id "$entryId" must be 1-60 characters: a-z, 0-9, underscore',
      );
    }
    if (!seen.add(entryId)) {
      throw InvalidDuasPack('${where}id "$entryId" is used twice');
    }
    final category = _need(e, 'category', where: where);
    if (category.length > 80) {
      throw InvalidDuasPack('${where}category is longer than 80 characters');
    }
    final arabic = e['arabic'];
    if (arabic is! String || arabic.trim().isEmpty) {
      throw InvalidDuasPack('${where}arabic is missing or empty');
    }

    final tr = e['translations'];
    final translations = <String, String>{};
    if (tr != null) {
      if (tr is! Map) {
        throw InvalidDuasPack('${where}translations must be an object');
      }
      for (final k in tr.keys) {
        final v = tr[k];
        if (k is! String || !_langPattern.hasMatch(k)) {
          throw InvalidDuasPack(
            '${where}translation language "$k" is not a '
            'short code',
          );
        }
        if (v is! String || v.trim().isEmpty) {
          throw InvalidDuasPack('${where}translation "$k" is missing or empty');
        }
        translations[k] = v;
      }
    }

    entries.add(
      DuaEntryData(
        entryId: entryId,
        category: category,
        title: _opt(e, 'title', where: where),
        arabic: arabic,
        transliteration: _opt(e, 'transliteration', where: where),
        translations: translations,
        reference: _opt(e, 'reference', where: where),
      ),
    );
  }

  return DuasPackFile(
    id: id,
    title: _need(j, 'title'),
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
