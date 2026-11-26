import 'package:sqflite/sqflite.dart';

// Search-only normalization. The stored Arabic is never changed. These rules
// must stay identical to norm() in the importer (import_bukhari_v3.py).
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
const _fold = <int, int>{
  0x0623: 0x0627,
  0x0625: 0x0627,
  0x0622: 0x0627,
  0x0671: 0x0627,
  0x0649: 0x064A,
};

bool _isStripped(int r) {
  for (final s in _stripRanges) {
    if (r >= s[0] && r <= s[1]) return true;
  }
  return false;
}

String normalizeArabicForSearch(String text) {
  final b = StringBuffer();
  for (final r in text.runes) {
    if (_isStripped(r)) continue;
    b.writeCharCode(_fold[r] ?? r);
  }
  return b
      .toString()
      .split(RegExp(r'\s+'))
      .where((s) => s.isNotEmpty)
      .join(' ');
}

int? _positiveOrNull(Object? v) => v is int && v > 0 ? v : null;

class HadithRow {
  const HadithRow({
    required this.id,
    required this.book,
    required this.hno,
    required this.bookSource,
    required this.ar,
    this.ur,
    this.en,
    this.chapterTitle,
    this.narrator,
    this.grade,
    this.gradeSource,
    this.canonicalUrl,
  });

  /// The source edition's own number, exactly as written (e.g. "402.2").
  final String id;
  final int? book;

  /// Number inside the book. Null when the source did not give one.
  final int? hno;

  /// "reference" (given by the source), "range" (derived), or null.
  final String? bookSource;

  /// Arabic exactly as imported.
  final String ar;
  final String? ur;
  final String? en;

  /// Source-supplied chapter title, if the edition provides one.
  final String? chapterTitle;

  /// Separately identified narrator, only when the source supplies it.
  final String? narrator;

  /// Source-supported collection grade or grading observation.
  final String? grade;
  final String? gradeSource;

  /// Canonical source URL, only when supplied by the source.
  final String? canonicalUrl;

  factory HadithRow.fromMap(Map<String, Object?> m) => HadithRow(
    id: m['id'] as String,
    // The source uses 0 for "no book / no number"; show that as not placed.
    book: _positiveOrNull(m['book']),
    hno: _positiveOrNull(m['hno']),
    bookSource: m['book_source'] as String?,
    ar: m['ar'] as String,
    ur: m['ur'] as String?,
    en: m['en'] as String?,
    chapterTitle: m['chapter_title'] as String?,
    narrator: m['narrator'] as String?,
    grade: m['grade'] as String?,
    gradeSource: m['grade_source'] as String?,
    canonicalUrl: m['canonical_url'] as String?,
  );
}

class BookSummary {
  const BookSummary(this.book, this.count);
  final int book;
  final int count;
}

const _baseCols = 'id, book, hno, book_source, ar';

/// Read-only access to the installed Hadith database. While the manifest says
/// termsConfirmed is not "true", nothing is returned.
class HadithStore {
  HadithStore._(this._db, this.meta, this._columns);

  final Database _db;
  final Map<String, String> meta;
  final Set<String> _columns;
  bool _closed = false;

  bool get termsConfirmed => meta['termsConfirmed'] == 'true';

  /// True only when this file carries a translation AND says it may be shown.
  bool get hasUrdu =>
      termsConfirmed && meta['ur_enabled'] == 'true' && _columns.contains('ur');

  /// True only when the database explicitly enables an English translation.
  bool get hasEnglish =>
      termsConfirmed && meta['en_enabled'] == 'true' && _columns.contains('en');

  /// Urdu translation for [id], or null when none is stored or shown.
  Future<String?> urduFor(String id) async {
    if (!hasUrdu) return null;
    try {
      final r = await _db.rawQuery('SELECT ur FROM hadith WHERE id = ?', [id]);
      if (r.isEmpty) return null;
      final v = r.first['ur'] as String?;
      return v == null || v.trim().isEmpty ? null : v;
    } catch (_) {
      return null;
    }
  }

  /// English translation for [id]. It remains unavailable unless the source
  /// manifest explicitly enables it and the database contains the column.
  Future<String?> englishFor(String id) async {
    if (!hasEnglish) return null;
    try {
      final r = await _db.rawQuery('SELECT en FROM hadith WHERE id = ?', [id]);
      if (r.isEmpty) return null;
      final v = r.first['en'] as String?;
      return v == null || v.trim().isEmpty ? null : v;
    } catch (_) {
      return null;
    }
  }

  String get collection => meta['collection'] ?? '';
  int? get importedCount => int.tryParse(meta['imported'] ?? '');

  /// 'fixture', 'candidate' or 'verified'. Missing means unknown.
  String get kind => meta['kind'] ?? '';

  bool get isFixture =>
      kind == 'fixture' || collection.toUpperCase().contains('TEST FIXTURE');

  /// The only state in which content may be used outside the Hadith tab
  /// (wallpapers). Fails closed: a missing kind is not eligible.
  bool get isProductionEligible =>
      termsConfirmed && kind == 'verified' && !isFixture;

  String get _rowColumns => [
    _baseCols,
    if (hasUrdu) 'ur',
    if (hasEnglish) 'en',
    if (_columns.contains('chapter_title')) 'chapter_title',
    if (_columns.contains('narrator')) 'narrator',
    if (_columns.contains('grade')) 'grade',
    if (_columns.contains('grade_source')) 'grade_source',
    if (_columns.contains('canonical_url')) 'canonical_url',
  ].join(', ');

  /// Null if the file is missing or is not a valid Hadith database.
  static Future<HadithStore?> open(
    String path, {
    DatabaseFactory? factory,
    bool singleInstance = true,
  }) async {
    final f = factory ?? databaseFactory;
    Database? db;
    try {
      if (!await f.databaseExists(path)) return null;
      db = await f.openDatabase(
        path,
        options: OpenDatabaseOptions(
          readOnly: true,
          singleInstance: singleInstance,
        ),
      );
      final rows = await db.rawQuery('SELECT key, value FROM meta');
      await db.rawQuery('SELECT id FROM hadith LIMIT 1');
      final columnRows = await db.rawQuery('PRAGMA table_info(hadith)');
      final columns = {for (final r in columnRows) r['name'] as String};
      return HadithStore._(db, {
        for (final r in rows) r['key'] as String: r['value'] as String,
      }, columns);
    } catch (_) {
      await db?.close();
      return null;
    }
  }

  Future<int> count() async {
    if (!termsConfirmed) return 0;
    final r = await _db.rawQuery('SELECT COUNT(*) AS c FROM hadith');
    return (r.first['c'] as int?) ?? 0;
  }

  Future<List<BookSummary>> books() async {
    if (!termsConfirmed) return const [];
    final r = await _db.rawQuery(
      'SELECT book, COUNT(*) AS c FROM hadith WHERE book IS NOT NULL AND book > 0 '
      'GROUP BY book ORDER BY book',
    );
    return [for (final m in r) BookSummary(m['book'] as int, m['c'] as int)];
  }

  Future<int> unplacedCount() async {
    if (!termsConfirmed) return 0;
    final r = await _db.rawQuery(
      'SELECT COUNT(*) AS c FROM hadith WHERE book IS NULL OR book <= 0',
    );
    return (r.first['c'] as int?) ?? 0;
  }

  Future<List<HadithRow>> page({
    int? book,
    bool unplaced = false,
    int limit = 50,
    int offset = 0,
  }) async {
    if (!termsConfirmed) return const [];
    final String where;
    final args = <Object?>[];
    if (unplaced) {
      where = '(book IS NULL OR book <= 0)';
    } else if (book != null) {
      where = 'book = ?';
      args.add(book);
    } else {
      where = '1';
    }
    final r = await _db.rawQuery(
      'SELECT $_rowColumns FROM hadith WHERE $where ORDER BY sort LIMIT ? OFFSET ?',
      [...args, limit, offset],
    );
    return [for (final m in r) HadithRow.fromMap(m)];
  }

  Future<HadithRow?> byId(String id) async {
    if (!termsConfirmed) return null;
    final r = await _db.rawQuery(
      'SELECT $_rowColumns FROM hadith WHERE id = ?',
      [id],
    );
    return r.isEmpty ? null : HadithRow.fromMap(r.first);
  }

  /// Every query word must appear in at least one enabled language column.
  /// Arabic search uses the importer's normalized index; Urdu and English
  /// search their original text and are available only when source flags and
  /// columns are both present.
  Future<List<HadithRow>> search(
    String query, {
    int limit = 50,
    int offset = 0,
  }) async {
    if (!termsConfirmed) return const [];
    final terms = normalizeArabicForSearch(query)
        .split(' ')
        .where((t) => t.isNotEmpty)
        .toList();
    if (terms.isEmpty) return const [];
    final columns = <String>['ar_search'];
    if (hasUrdu) columns.add('ur');
    if (hasEnglish) columns.add('en');
    // Match the query as a literal substring, but do not accept a match
    // that ends in the middle of an ASCII word or number.
    final columnClause = columns
        .map(
          (c) =>
              "(instr(lower($c), lower(?)) > 0 AND "
              "(substr(lower($c), instr(lower($c), lower(?)) + length(?), 1) = '' "
              "OR substr(lower($c), instr(lower($c), lower(?)) + length(?), 1) "
              "NOT GLOB '[a-z0-9]'))",
        )
        .join(' OR ');
    final where = terms.map((_) => '($columnClause)').join(' AND ');
    final args = <Object?>[];
    for (final t in terms) {
      for (final _ in columns) {
        args.addAll([t, t, t, t, t]);
      }
    }
    final r = await _db.rawQuery(
      'SELECT $_rowColumns FROM hadith WHERE $where ORDER BY sort LIMIT ? OFFSET ?',
      [...args, limit, offset],
    );
    return [for (final m in r) HadithRow.fromMap(m)];
  }

  /// Ids that production features (wallpapers) may use. Empty unless this
  /// database is verified, licensed and not a fixture.
  Future<List<String>> eligibleIds() async {
    if (!isProductionEligible) return const [];
    final r = await _db.rawQuery('SELECT id FROM hadith ORDER BY sort');
    return [for (final m in r) m['id'] as String];
  }

  /// All rows, only when this database is production-eligible.
  Future<List<HadithRow>> eligibleRows() async {
    if (!isProductionEligible) return const [];
    final r = await _db.rawQuery(
      'SELECT $_rowColumns FROM hadith ORDER BY sort',
    );
    return [for (final m in r) HadithRow.fromMap(m)];
  }

  /// The id before or after [id] in reading order, or null at either end.
  Future<String?> adjacentId(String id, {required bool next}) async {
    if (!termsConfirmed) return null;
    final op = next ? '>' : '<';
    final dir = next ? 'ASC' : 'DESC';
    final r = await _db.rawQuery(
      'SELECT id FROM hadith WHERE sort $op '
      '(SELECT sort FROM hadith WHERE id = ?) ORDER BY sort $dir LIMIT 1',
      [id],
    );
    return r.isEmpty ? null : r.first['id'] as String;
  }

  /// One hadith per calendar day, chosen from production-eligible records
  /// only. Null for fixtures, candidates and unverified databases.
  Future<HadithRow?> dailyHadith(DateTime day) async {
    if (!isProductionEligible) return null;
    final n = await count();
    if (n == 0) return null;
    final days = DateTime.utc(
      day.year,
      day.month,
      day.day,
    ).difference(DateTime.utc(1970)).inDays;
    final r = await _db.rawQuery(
      'SELECT $_rowColumns FROM hadith ORDER BY sort LIMIT 1 OFFSET ?',
      [days % n],
    );
    return r.isEmpty ? null : HadithRow.fromMap(r.first);
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _db.close();
  }
}
