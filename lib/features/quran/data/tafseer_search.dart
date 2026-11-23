import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/content/content_providers.dart';

const tafseerSearchMinChars = 2;
const tafseerSearchMaxChars = 100;
const tafseerSearchPageSize = 50;

class TafseerSearchHit {
  const TafseerSearchHit({
    required this.pack,
    required this.surah,
    required this.ayahStart,
    required this.ayahEnd,
    required this.snippet,
  });

  final String pack;
  final int surah;
  final int ayahStart;
  final int ayahEnd;
  final String snippet;
}

class TafseerSearchPage {
  const TafseerSearchPage(this.hits, this.hasMore, this.nextOffset);

  /// Hits on this page, in surah and ayah order.
  final List<TafseerSearchHit> hits;

  /// True when another page may exist.
  final bool hasMore;

  /// Pass this as `offset` to get the next page.
  final int nextOffset;
}

/// The text a reader sees: HTML tags removed, nothing else changed.
String tafseerPlainText(String body, String format) =>
    format == 'html' ? body.replaceAll(RegExp(r'<[^>]*>'), '') : body;

/// A short excerpt around the first match, for the result list only. The
/// stored text is never changed.
String tafseerSnippet(
  String body,
  String format,
  String query, {
  int radius = 60,
}) {
  final plain = tafseerPlainText(
    body,
    format,
  ).replaceAll(RegExp(r'\s+'), ' ').trim();
  final q = query.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
  var i = q.isEmpty ? -1 : plain.toLowerCase().indexOf(q);
  if (i < 0) i = 0;
  final start = (i - radius).clamp(0, plain.length);
  final end = (i + q.length + radius).clamp(0, plain.length);
  final core = plain.substring(start, end);
  return '${start > 0 ? '…' : ''}$core${end < plain.length ? '…' : ''}';
}

String _escapeLike(String s) =>
    s.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_');

class TafseerSearchRepository {
  TafseerSearchRepository(this._db);
  final Database _db;

  /// Substring search over installed tafseer text. `%` and `_` in the query
  /// are literal. Results are ordered by surah, ayah and pack.
  Future<TafseerSearchPage> search(
    String query, {
    String? packId,
    int limit = tafseerSearchPageSize,
    int offset = 0,
  }) async {
    final q = query.trim();
    if (q.length < tafseerSearchMinChars ||
        q.length > tafseerSearchMaxChars ||
        limit < 1 ||
        offset < 0) {
      return const TafseerSearchPage([], false, 0);
    }
    final args = <Object?>['%${_escapeLike(q)}%'];
    var sql =
        'SELECT e.pack_id, e.surah, e.ayah_start, e.ayah_end, e.body, '
        'p.text_format '
        'FROM tafseer_entry e JOIN tafseer_pack p ON p.id = e.pack_id '
        "WHERE e.body LIKE ? ESCAPE '\\' ";
    if (packId != null) {
      sql += 'AND e.pack_id = ? ';
      args.add(packId);
    }
    sql += 'ORDER BY e.surah, e.ayah_start, e.pack_id LIMIT ? OFFSET ?';
    args
      ..add(limit)
      ..add(offset);
    final rows = await _db.rawQuery(sql, args);
    final hits = <TafseerSearchHit>[];
    for (final r in rows) {
      final body = r['body']! as String;
      final fmt = r['text_format']! as String;
      if (fmt == 'html' &&
          !tafseerPlainText(
            body,
            fmt,
          ).toLowerCase().contains(q.toLowerCase())) {
        continue; // matched only inside a tag
      }
      hits.add(
        TafseerSearchHit(
          pack: r['pack_id']! as String,
          surah: r['surah']! as int,
          ayahStart: r['ayah_start']! as int,
          ayahEnd: r['ayah_end']! as int,
          snippet: tafseerSnippet(body, fmt, q),
        ),
      );
    }
    return TafseerSearchPage(hits, rows.length == limit, offset + rows.length);
  }
}

final tafseerSearchRepositoryProvider = Provider<TafseerSearchRepository>(
  (ref) => TafseerSearchRepository(ref.watch(databaseProvider)),
);
