import 'package:sqflite/sqflite.dart';

import 'arabic_normalizer.dart';

class SearchHit {
  const SearchHit({
    required this.surah,
    required this.ayah,
    required this.text,
  });
  final int surah;
  final int ayah;

  /// The original stored Quran text, never the normalized form.
  final String text;
}

class SearchResults {
  const SearchResults(this.hits, {this.hasMore = false});
  final List<SearchHit> hits;
  final bool hasMore;
  static const empty = SearchResults(<SearchHit>[]);
}

class SearchRepository {
  SearchRepository(this._db);
  final Database _db;

  static const _kVersion = 'norm_version';
  static final Map<Database, Future<void>> _indexBuilds = {};

  /// Concurrent callers sharing a database also share one index build.
  Future<void> ensureIndex() {
    final active = _indexBuilds[_db];
    if (active != null) return active;

    final build = _ensureIndex();
    _indexBuilds[_db] = build;
    return build.whenComplete(() {
      if (identical(_indexBuilds[_db], build)) {
        _indexBuilds.remove(_db);
      }
    });
  }

  Future<void> _ensureIndex() async {
    final ayahs =
        Sqflite.firstIntValue(
          await _db.rawQuery('SELECT COUNT(*) FROM quran_ayah'),
        ) ??
        0;
    if (ayahs == 0) return;
    final indexed =
        Sqflite.firstIntValue(
          await _db.rawQuery('SELECT COUNT(*) FROM quran_search'),
        ) ??
        0;
    final meta = await _db.query(
      'search_meta',
      where: 'key = ?',
      whereArgs: [_kVersion],
    );
    final version = meta.isEmpty ? null : meta.first['value'];
    if (indexed == ayahs && version == '$normalizationVersion') return;
    await rebuild();
  }

  /// Rebuilds the derived index from quran_ayah. Call after any content update.
  Future<void> rebuild() async {
    final rows = await _db.query(
      'quran_ayah',
      columns: ['surah', 'ayah', 'text'],
    );
    await _db.transaction((txn) async {
      await txn.delete('quran_search');
      final batch = txn.batch();
      for (final r in rows) {
        final text = r['text']! as String;
        batch.insert('quran_search', {
          'surah': r['surah'],
          'ayah': r['ayah'],
          'norm_plain': normalizeArabic(text),
          'norm_alef': normalizeArabic(text, daggerAsAlef: true),
        });
      }
      batch.insert('search_meta', {
        'key': _kVersion,
        'value': '$normalizationVersion',
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await batch.commit(noResult: true);
    });
  }

  static String _escape(String t) =>
      t.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_');

  Future<SearchResults> search(String query, {int limit = 50}) async {
    final ref = parseAyahReference(query);
    if (ref != null) {
      final rows = await _db.query(
        'quran_ayah',
        columns: ['surah', 'ayah', 'text'],
        where: 'surah = ? AND ayah = ?',
        whereArgs: [ref.$1, ref.$2],
        limit: 1,
      );
      return SearchResults(rows.map(_hit).toList());
    }

    final q = normalizeArabic(query);
    if (q.isEmpty) return SearchResults.empty;
    final args = q.split(' ').map((t) => '%${_escape(t)}%').toList();
    String clause(String col) =>
        args.map((_) => "$col LIKE ? ESCAPE '\\'").join(' AND ');

    final rows = await _db.rawQuery(
      'SELECT a.surah AS surah, a.ayah AS ayah, a.text AS text '
      'FROM quran_search s JOIN quran_ayah a '
      'ON a.surah = s.surah AND a.ayah = s.ayah '
      'WHERE (${clause('s.norm_plain')}) OR (${clause('s.norm_alef')}) '
      'ORDER BY a.surah, a.ayah LIMIT ?',
      [...args, ...args, limit + 1],
    );
    final hits = rows.map(_hit).toList();
    return SearchResults(
      hits.length > limit ? hits.sublist(0, limit) : hits,
      hasMore: hits.length > limit,
    );
  }

  SearchHit _hit(Map<String, Object?> r) => SearchHit(
    surah: r['surah']! as int,
    ayah: r['ayah']! as int,
    text: r['text']! as String,
  );
}
