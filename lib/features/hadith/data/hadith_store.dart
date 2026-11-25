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

class HadithRow {
  const HadithRow({
    required this.id,
    required this.book,
    required this.hno,
    required this.bookSource,
    required this.ar,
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

  factory HadithRow.fromMap(Map<String, Object?> m) => HadithRow(
    id: m['id'] as String,
    book: m['book'] as int?,
    hno: m['hno'] as int?,
    bookSource: m['book_source'] as String?,
    ar: m['ar'] as String,
  );
}

class BookSummary {
  const BookSummary(this.book, this.count);
  final int book;
  final int count;
}

const _cols = 'id, book, hno, book_source, ar';

/// Read-only access to the bundled Hadith database. While the manifest says
/// termsConfirmed is not "true", nothing is returned.
class HadithStore {
  HadithStore._(this._db, this.meta);

  final Database _db;
  final Map<String, String> meta;

  bool get termsConfirmed => meta['termsConfirmed'] == 'true';

  /// True only when this file carries a translation AND says it may be shown.
  bool get hasUrdu => termsConfirmed && meta['ur_enabled'] == 'true';

  /// Urdu translation for [id], or null when none is stored or shown.
  Future<String?> urduFor(String id) async {
    if (!hasUrdu) return null;
    try {
      final r = await _db.rawQuery('SELECT ur FROM hadith WHERE id = ?', [id]);
      if (r.isEmpty) return null;
      final v = (r.first['ur'] as String?)?.trim();
      return v == null || v.isEmpty ? null : v;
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

  /// Null if the file is missing or is not a valid Hadith database.
  static Future<HadithStore?> open(
    String path, {
    DatabaseFactory? factory,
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
      await db.rawQuery('SELECT id FROM hadith LIMIT 1');
      return HadithStore._(db, {
        for (final r in rows) r['key'] as String: r['value'] as String,
      });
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
      'SELECT book, COUNT(*) AS c FROM hadith WHERE book IS NOT NULL '
      'GROUP BY book ORDER BY book',
    );
    return [for (final m in r) BookSummary(m['book'] as int, m['c'] as int)];
  }

  Future<int> unplacedCount() async {
    if (!termsConfirmed) return 0;
    final r = await _db.rawQuery(
      'SELECT COUNT(*) AS c FROM hadith WHERE book IS NULL',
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
      where = 'book IS NULL';
    } else if (book != null) {
      where = 'book = ?';
      args.add(book);
    } else {
      where = '1';
    }
    final r = await _db.rawQuery(
      'SELECT $_cols FROM hadith WHERE $where ORDER BY sort LIMIT ? OFFSET ?',
      [...args, limit, offset],
    );
    return [for (final m in r) HadithRow.fromMap(m)];
  }

  Future<HadithRow?> byId(String id) async {
    if (!termsConfirmed) return null;
    final r = await _db.rawQuery('SELECT $_cols FROM hadith WHERE id = ?', [
      id,
    ]);
    return r.isEmpty ? null : HadithRow.fromMap(r.first);
  }

  /// Every word of [query] must appear (diacritics and hamza forms ignored).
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
    final where = terms
        .map((_) => "ar_search LIKE ? ESCAPE '\\'")
        .join(' AND ');
    final args = <Object?>[
      for (final t in terms)
        '%${t.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_')}%',
    ];
    final r = await _db.rawQuery(
      'SELECT $_cols FROM hadith WHERE $where ORDER BY sort LIMIT ? OFFSET ?',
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
    final r = await _db.rawQuery('SELECT $_cols FROM hadith ORDER BY sort');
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
      'SELECT $_cols FROM hadith ORDER BY sort LIMIT 1 OFFSET ?',
      [days % n],
    );
    return r.isEmpty ? null : HadithRow.fromMap(r.first);
  }

  Future<void> close() => _db.close();
}
