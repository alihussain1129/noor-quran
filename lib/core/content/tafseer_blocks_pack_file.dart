import 'dart:convert';

const tafseerBlocksFormat = 'noor-tafseer-blocks-pack';
const tafseerBlocksVersion = 1;

/// One typed block exactly as the source gave it. Ranges may overlap other
/// blocks. Sura-level blocks use ayahStart = ayahEnd = 0.
class TafseerBlock {
  const TafseerBlock({
    required this.id,
    required this.surah,
    required this.ayahStart,
    required this.ayahEnd,
    required this.type,
    required this.text,
  });

  final int id;
  final int surah;
  final int ayahStart;
  final int ayahEnd;
  final String type;
  final String text;

  bool get isSuraLevel => ayahStart == 0 && ayahEnd == 0;
  bool get hasText => text.trim().isNotEmpty;
}

class TafseerBlocksPack {
  const TafseerBlocksPack({
    required this.id,
    required this.sourceId,
    required this.title,
    required this.author,
    required this.language,
    required this.attribution,
    required this.blocks,
    this.translator,
    this.publisher,
    this.edition,
    this.version,
    this.sourceUrl,
    this.sourceLastUpdate,
    this.retrievedAtUtc,
    this.licenceNote,
    this.rawSha256,
  });

  final String id;
  final String sourceId;
  final String title;
  final String author;
  final String? translator;
  final String language;
  final String? publisher;
  final String? edition;
  final String? version;
  final String? sourceUrl;
  final String? sourceLastUpdate;
  final String? retrievedAtUtc;
  final String attribution;
  final String? licenceNote;
  final String? rawSha256;
  final List<TafseerBlock> blocks;
}

String _req(Map<String, Object?> m, String k) {
  final v = m[k];
  if (v is! String || v.trim().isEmpty) {
    throw FormatException('Missing or empty "$k"');
  }
  return v;
}

String? _opt(Map<String, Object?> m, String k) {
  final v = m[k];
  if (v == null) return null;
  if (v is String) return v;
  if (v is num) return '$v';
  throw FormatException('"$k" has an unexpected type');
}

int _int(Map<String, Object?> m, String k, String where) {
  final v = m[k];
  if (v is! int) throw FormatException('$where: "$k" is not an integer');
  return v;
}

/// Strict parser. Overlapping ranges are allowed; anything malformed is
/// rejected as a whole, never repaired.
TafseerBlocksPack parseTafseerBlocksPack(String source) {
  final Object? decoded;
  try {
    decoded = jsonDecode(source);
  } on FormatException {
    throw const FormatException('Not valid JSON');
  }
  if (decoded is! Map<String, Object?>) {
    throw const FormatException('Pack must be a JSON object');
  }
  final m = decoded;
  if (m['format'] != tafseerBlocksFormat) {
    throw const FormatException('Not a tafseer blocks pack');
  }
  if (m['v'] != tafseerBlocksVersion) {
    throw FormatException('Unsupported pack version: ${m['v']}');
  }
  final raw = m['blocks'];
  if (raw is! List) throw const FormatException('"blocks" is not a list');
  if (raw.isEmpty) throw const FormatException('"blocks" is empty');
  if (m['blockCount'] != raw.length) {
    throw FormatException(
      'blockCount ${m['blockCount']} does not match ${raw.length} blocks',
    );
  }

  final seen = <int>{};
  final blocks = <TafseerBlock>[];
  for (final e in raw) {
    if (e is! Map<String, Object?>) {
      throw const FormatException('A block is not an object');
    }
    final id = _int(e, 'id', 'block');
    final where = 'block $id';
    final surah = _int(e, 'surah', where);
    final a = _int(e, 'ayahStart', where);
    final b = _int(e, 'ayahEnd', where);
    final type = e['type'];
    final text = e['text'];
    if (type is! String) throw FormatException('$where: type is not a string');
    if (text is! String) throw FormatException('$where: text is not a string');
    if (surah < 1 || surah > 114) {
      throw FormatException('$where: surah $surah out of range');
    }
    if (a < 0 || a > b) {
      throw FormatException('$where: bad ayah range $a-$b');
    }
    if (!seen.add(id)) throw FormatException('Duplicate block id $id');
    blocks.add(
      TafseerBlock(
        id: id,
        surah: surah,
        ayahStart: a,
        ayahEnd: b,
        type: type,
        text: text,
      ),
    );
  }

  return TafseerBlocksPack(
    id: _req(m, 'id'),
    sourceId: _req(m, 'sourceId'),
    title: _req(m, 'title'),
    author: _req(m, 'author'),
    language: _req(m, 'language'),
    attribution: _req(m, 'attribution'),
    translator: _opt(m, 'translator'),
    publisher: _opt(m, 'publisher'),
    edition: _opt(m, 'edition'),
    version: _opt(m, 'version'),
    sourceUrl: _opt(m, 'sourceUrl'),
    sourceLastUpdate: _opt(m, 'sourceLastUpdate'),
    retrievedAtUtc: _opt(m, 'retrievedAtUtc'),
    licenceNote: _opt(m, 'licenceNote'),
    rawSha256: _opt(m, 'rawSha256'),
    blocks: blocks,
  );
}
