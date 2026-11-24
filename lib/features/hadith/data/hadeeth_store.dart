import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'hadith_store.dart' show normalizeArabicForSearch;

/// Read-only access to the installed HadeethEnc database. Every text is
/// returned exactly as stored. Only the two search columns are normalised,
/// and they are never shown. While termsConfirmed is not "true" in the file's
/// meta table, nothing is returned.
const hadeethSchemaName = 'noor-hadeethenc-db';
const hadeethSchemaVersion = '1';

const _stripRanges = <List<int>>[
  [0x064B, 0x065F],
  [0x0670, 0x0670],
  [0x0640, 0x0640],
  [0x06D6, 0x06ED],
  [0x200B, 0x200F],
  [0x202A, 0x202E],
  [0x2066, 0x2069],
  [0xFEFF, 0xFEFF],
];

// Must stay identical to UR_FOLD in build_reader_db.py.
const _urduFold = <int, int>{
  0x0643: 0x06A9,
  0x064A: 0x06CC,
  0x0649: 0x06CC,
  0x0647: 0x06C1,
};

/// Search-only normalisation for Urdu. The stored text is never changed.
String normalizeUrduForSearch(String text) {
  final b = StringBuffer();
  for (final r in text.runes) {
    var skip = false;
    for (final s in _stripRanges) {
      if (r >= s[0] && r <= s[1]) {
        skip = true;
        break;
      }
    }
    if (skip) continue;
    b.writeCharCode(_urduFold[r] ?? r);
  }
  return b
      .toString()
      .split(RegExp(r'\s+'))
      .where((s) => s.isNotEmpty)
      .join(' ');
}

class HadeethCategory {
  const HadeethCategory({
    required this.id,
    this.parentId,
    this.count,
    this.titleUr,
    this.titleAr,
    this.titleEn,
  });

  final String id;
  final String? parentId;
  final int? count;
  final String? titleUr;
  final String? titleAr;
  final String? titleEn;

  String? title(String lang) => switch (lang) {
    'ar' => titleAr,
    'en' => titleEn,
    _ => titleUr,
  };
}

class HadeethWord {
  const HadeethWord(this.word, this.meaning);
  final String word;
  final String meaning;
}

/// One language's record, exactly as the source gave it. A null field means
/// the source did not supply it.
class HadeethText {
  const HadeethText({
    this.title,
    this.hadeeth,
    this.intro,
    this.grade,
    this.attribution,
    this.explanation,
    this.hints,
    this.wordMeanings,
    this.arabicVariant,
  });

  final String? title;
  final String? hadeeth;
  final String? intro;
  final String? grade;
  final String? attribution;
  final String? explanation;
  final List<String>? hints;
  final List<HadeethWord>? wordMeanings;

  /// For Urdu and English records only: the Arabic wording this translation
  /// was made from, kept only when it differs from the Arabic record.
  final String? arabicVariant;
}

class HadeethRecord {
  const HadeethRecord({
    required this.id,
    this.reference,
    this.ar,
    this.ur,
    this.en,
  });

  final String id;

  /// Every reference line the Arabic record gave, separated by newlines.
  final String? reference;
  final HadeethText? ar;
  final HadeethText? ur;
  final HadeethText? en;

  HadeethText? text(String lang) => switch (lang) {
    'ar' => ar,
    'en' => en,
    _ => ur,
  };
}

class HadeethListItem {
  const HadeethListItem({required this.id, this.title});
  final String id;
  final String? title;
}

List<String>? _strings(Object? raw) {
  if (raw is! String) return null;
  try {
    final j = jsonDecode(raw);
    if (j is List) {
      return [
        for (final e in j)
          if (e is String) e,
      ];
    }
  } on FormatException {
    return null;
  }
  return null;
}

List<HadeethWord>? _words(Object? raw) {
  if (raw is! String) return null;
  try {
    final j = jsonDecode(raw);
    if (j is List) {
      return [
        for (final e in j)
          if (e is Map && e['word'] is String && e['meaning'] is String)
            HadeethWord(e['word'] as String, e['meaning'] as String),
      ];
    }
  } on FormatException {
    return null;
  }
  return null;
}

HadeethText _text(Map<String, Object?> m) => HadeethText(
  title: m['title'] as String?,
  hadeeth: m['hadeeth'] as String?,
  intro: m['intro'] as String?,
  grade: m['grade'] as String?,
  attribution: m['attribution'] as String?,
  explanation: m['explanation'] as String?,
  hints: _strings(m['hints_json']),
  wordMeanings: _words(m['words_meanings_json']),
  arabicVariant: m['arabic_variant'] as String?,
);

HadeethCategory _category(Map<String, Object?> m) => HadeethCategory(
  id: m['id']! as String,
  parentId: m['parent_id'] as String?,
  count: m['hadeeths_count'] as int?,
  titleUr: m['title_ur'] as String?,
  titleAr: m['title_ar'] as String?,
  titleEn: m['title_en'] as String?,
);

String _like(String t) =>
    '%${t.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_')}%';

const _noNeighbours = (prev: null as String?, next: null as String?);

class HadeethStore {
  HadeethStore._(this._db, this.meta, this._cleared);

  final Database _db;
  final Map<String, String> meta;

  /// When set, the registry's decision replaces the flag inside the file.
  final bool? _cleared;

  bool get termsConfirmed => _cleared ?? meta['termsConfirmed'] == 'true';
  String get collection => meta['collection'] ?? '';
  String get source => meta['source'] ?? '';
  String get sourceUrl => meta['sourceUrl'] ?? '';
  String get terms => meta['terms'] ?? '';
  String get builtAtUtc => meta['builtAtUtc'] ?? '';
  String get rawSha256 => meta['rawSha256'] ?? '';
  int? get importedCount => int.tryParse(meta['imported'] ?? '');

  /// Null if the file is missing or is not a HadeethEnc database of the
  /// supported schema.
  static Future<HadeethStore?> open(
    String path, {
    DatabaseFactory? factory,
    bool? cleared,
  }) async {
    final f = factory ?? databaseFactory;
    Database? db;
    try {
      if (!await f.databaseExists(path)) return null;
      db = await f.openDatabase(
        path,
        options: OpenDatabaseOptions(readOnly: true),
      );
      final rows = await db.rawQuery('SELECT key, value FROM meta');
      final meta = {
        for (final r in rows) r['key']! as String: r['value']! as String,
      };
      if (meta['schema'] != hadeethSchemaName ||
          meta['schemaVersion'] != hadeethSchemaVersion) {
        await db.close();
        return null;
      }
      await db.rawQuery('SELECT id FROM hadith LIMIT 1');
      await db.rawQuery('SELECT hadith_id FROM hadith_text LIMIT 1');
      await db.rawQuery('SELECT id FROM category LIMIT 1');
      await db.rawQuery('SELECT hadith_id FROM hadith_category LIMIT 1');
      return HadeethStore._(db, meta, cleared);
    } catch (_) {
      await db?.close();
      return null;
    }
  }

  Future<void> close() => _db.close();

  Future<int> count() async {
    if (!termsConfirmed) return 0;
    final r = await _db.rawQuery('SELECT COUNT(*) AS c FROM hadith');
    return (r.first['c'] as int?) ?? 0;
  }

  /// Top-level categories when [parentId] is null, else its children.
  Future<List<HadeethCategory>> categories({String? parentId}) async {
    if (!termsConfirmed) return const [];
    final r = parentId == null
        ? await _db.rawQuery(
            "SELECT * FROM category WHERE parent_id IS NULL OR parent_id IN ('', '0') ORDER BY sort",
          )
        : await _db.rawQuery(
            'SELECT * FROM category WHERE parent_id = ? ORDER BY sort',
            [parentId],
          );
    return [for (final m in r) _category(m)];
  }

  Future<HadeethCategory?> category(String id) async {
    if (!termsConfirmed) return null;
    final r = await _db.rawQuery('SELECT * FROM category WHERE id = ?', [id]);
    return r.isEmpty ? null : _category(r.first);
  }

  Future<int> countIn(String categoryId) async {
    if (!termsConfirmed) return 0;
    final r = await _db.rawQuery(
      'SELECT COUNT(*) AS c FROM hadith_category WHERE category_id = ?',
      [categoryId],
    );
    return (r.first['c'] as int?) ?? 0;
  }

  Future<List<HadeethListItem>> page(
    String categoryId, {
    String lang = 'ur',
    int limit = 30,
    int offset = 0,
  }) async {
    if (!termsConfirmed) return const [];
    final r = await _db.rawQuery(
      'SELECT hc.hadith_id AS id, t.title AS title FROM hadith_category hc '
      'LEFT JOIN hadith_text t ON t.hadith_id = hc.hadith_id AND t.lang = ? '
      'WHERE hc.category_id = ? ORDER BY hc.pos LIMIT ? OFFSET ?',
      [lang, categoryId, limit, offset],
    );
    return [
      for (final m in r)
        HadeethListItem(id: m['id']! as String, title: m['title'] as String?),
    ];
  }

  Future<HadeethRecord?> byId(String id) async {
    if (!termsConfirmed) return null;
    final h = await _db.rawQuery(
      'SELECT id, reference FROM hadith WHERE id = ?',
      [id],
    );
    if (h.isEmpty) return null;
    final t = await _db.rawQuery(
      'SELECT * FROM hadith_text WHERE hadith_id = ?',
      [id],
    );
    final byLang = {for (final m in t) m['lang']! as String: _text(m)};
    return HadeethRecord(
      id: id,
      reference: h.first['reference'] as String?,
      ar: byLang['ar'],
      ur: byLang['ur'],
      en: byLang['en'],
    );
  }

  /// Hadith related to [id]: same HadeethEnc section, Arabic grade exactly
  /// "Sahih" (no qualified grades), and a non-empty source attribution.
  /// Sharing a section is a real but coarse topic signal. The grade is the
  /// source's own text, not a verdict made here. More shared sections rank
  /// first. Empty when nothing qualifies or terms are not confirmed.
  Future<List<({String id, String ar, String attribution})>> relatedSahih(
    String id, {
    int limit = 5,
  }) async {
    if (!termsConfirmed) return const [];
    final rows = await _db.rawQuery(
      'SELECT h.id AS id, a.hadeeth AS ar, a.attribution AS attribution, '
      'COUNT(*) AS shared '
      'FROM hadith_category hc '
      'JOIN hadith_category mine ON mine.category_id = hc.category_id '
      'AND mine.hadith_id = ? '
      'JOIN hadith h ON h.id = hc.hadith_id '
      "JOIN hadith_text a ON a.hadith_id = h.id AND a.lang = 'ar' "
      'WHERE hc.hadith_id <> ? AND TRIM(a.grade) = ? '
      "AND a.attribution IS NOT NULL AND TRIM(a.attribution) <> '' "
      'AND a.hadeeth IS NOT NULL AND TRIM(a.hadeeth) <> \'\' '
      'GROUP BY h.id ORDER BY shared DESC, h.sort LIMIT ?',
      [id, id, '\u0635\u062D\u064A\u062D', limit],
    );
    return [
      for (final r in rows)
        (
          id: r['id']! as String,
          ar: r['ar']! as String,
          attribution: (r['attribution']! as String).trim(),
        ),
    ];
  }

  /// Previous and next hadith inside [categoryId], or in the whole
  /// collection when it is null.
  Future<({String? prev, String? next})> adjacent(
    String id, {
    String? categoryId,
  }) async {
    if (!termsConfirmed) return _noNeighbours;
    if (categoryId != null) {
      final p = await _db.rawQuery(
        'SELECT pos FROM hadith_category WHERE hadith_id = ? AND category_id = ?',
        [id, categoryId],
      );
      if (p.isEmpty) return _noNeighbours;
      final pos = p.first['pos']! as int;
      final prev = await _db.rawQuery(
        'SELECT hadith_id AS id FROM hadith_category '
        'WHERE category_id = ? AND pos < ? ORDER BY pos DESC LIMIT 1',
        [categoryId, pos],
      );
      final next = await _db.rawQuery(
        'SELECT hadith_id AS id FROM hadith_category '
        'WHERE category_id = ? AND pos > ? ORDER BY pos ASC LIMIT 1',
        [categoryId, pos],
      );
      return (
        prev: prev.isEmpty ? null : prev.first['id'] as String?,
        next: next.isEmpty ? null : next.first['id'] as String?,
      );
    }
    final s = await _db.rawQuery('SELECT sort FROM hadith WHERE id = ?', [id]);
    if (s.isEmpty) return _noNeighbours;
    final sort = s.first['sort']! as int;
    final prev = await _db.rawQuery(
      'SELECT id FROM hadith WHERE sort < ? ORDER BY sort DESC LIMIT 1',
      [sort],
    );
    final next = await _db.rawQuery(
      'SELECT id FROM hadith WHERE sort > ? ORDER BY sort ASC LIMIT 1',
      [sort],
    );
    return (
      prev: prev.isEmpty ? null : prev.first['id'] as String?,
      next: next.isEmpty ? null : next.first['id'] as String?,
    );
  }

  /// The same hadith all day, chosen from the installed content by date.
  Future<String?> dailyId(DateTime day) async {
    if (!termsConfirmed) return null;
    final n = await count();
    if (n == 0) return null;
    final days =
        DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
    final r = await _db.rawQuery(
      'SELECT id FROM hadith ORDER BY sort LIMIT 1 OFFSET ?',
      [days % n],
    );
    return r.isEmpty ? null : r.first['id'] as String?;
  }

  /// Every word must appear in the Arabic text, or in the Urdu title and
  /// text. Vowel marks and letter variants are ignored in the comparison only.
  Future<List<HadeethListItem>> search(
    String query, {
    String lang = 'ur',
    int limit = 30,
    int offset = 0,
  }) async {
    if (!termsConfirmed) return const [];
    final where = <String>[];
    final args = <Object?>[lang];
    for (final w in query.split(RegExp(r'\s+'))) {
      if (w.isEmpty) continue;
      final ar = normalizeArabicForSearch(w);
      final ur = normalizeUrduForSearch(w);
      if (ar.isEmpty && ur.isEmpty) continue;
      where.add(
        "(h.ar_search LIKE ? ESCAPE '\\' OR h.ur_search LIKE ? ESCAPE '\\')",
      );
      args
        ..add(_like(ar))
        ..add(_like(ur));
    }
    if (where.isEmpty) return const [];
    args
      ..add(limit)
      ..add(offset);
    final r = await _db.rawQuery(
      'SELECT h.id AS id, t.title AS title FROM hadith h '
      'LEFT JOIN hadith_text t ON t.hadith_id = h.id AND t.lang = ? '
      'WHERE ${where.join(' AND ')} ORDER BY h.sort LIMIT ? OFFSET ?',
      args,
    );
    return [
      for (final m in r)
        HadeethListItem(id: m['id']! as String, title: m['title'] as String?),
    ];
  }
}

/// Grade words exactly as the source writes them, for the home filter chips.
/// Qualified grades (for example a grade with a scholar's name) match none of
/// these and appear under "All" only.
const hadeethGradeBuckets = <String, String>{
  'sahih': 'صحيح',
  'hasan': 'حسن',
  'daif': 'ضعيف',
};

extension HadeethGradeQueries on HadeethStore {
  Future<int> countByGrade(String grade) async {
    if (!termsConfirmed) return 0;
    final r = await _db.rawQuery(
      "SELECT COUNT(*) AS c FROM hadith_text WHERE lang = 'ar' AND TRIM(grade) = ?",
      [grade],
    );
    return (r.first['c'] as int?) ?? 0;
  }

  Future<List<HadeethListItem>> pageByGrade(
    String grade, {
    String lang = 'ur',
    int limit = 30,
    int offset = 0,
  }) async {
    if (!termsConfirmed) return const [];
    final r = await _db.rawQuery(
      'SELECT h.id AS id, COALESCE(t.title, a.title) AS title FROM hadith h '
      "JOIN hadith_text a ON a.hadith_id = h.id AND a.lang = 'ar' "
      'LEFT JOIN hadith_text t ON t.hadith_id = h.id AND t.lang = ? '
      'WHERE TRIM(a.grade) = ? ORDER BY h.sort LIMIT ? OFFSET ?',
      [lang, grade, limit, offset],
    );
    return [
      for (final m in r)
        HadeethListItem(id: m['id']! as String, title: m['title'] as String?),
    ];
  }
}
