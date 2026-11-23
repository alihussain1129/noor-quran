import 'dart:convert';

import 'package:sqflite/sqflite.dart';

class DuaPack {
  const DuaPack({
    required this.id,
    required this.title,
    required this.sourceId,
    required this.sourceName,
    this.publisher,
    this.edition,
    this.attribution,
  });

  final String id;
  final String title;
  final String sourceId;
  final String sourceName;
  final String? publisher;
  final String? edition;

  /// From the licence record in the registry. Shown wherever the text is.
  final String? attribution;
}

class DuaCategory {
  const DuaCategory(this.name, this.count);
  final String name;
  final int count;
}

class DuaEntry {
  const DuaEntry({
    required this.packId,
    required this.entryId,
    required this.category,
    required this.arabic,
    this.title,
    this.transliteration,
    this.translations = const {},
    this.reference,
  });

  final String packId;
  final String entryId;
  final String category;
  final String? title;

  /// Arabic exactly as installed.
  final String arabic;
  final String? transliteration;
  final Map<String, String> translations;
  final String? reference;

  factory DuaEntry.fromMap(Map<String, Object?> m) {
    final raw = m['translations_json'] as String?;
    var tr = <String, String>{};
    if (raw != null) {
      try {
        final d = jsonDecode(raw);
        if (d is Map) {
          tr = {
            for (final k in d.keys)
              if (k is String && d[k] is String) k: d[k] as String,
          };
        }
      } on FormatException {
        tr = {};
      }
    }
    return DuaEntry(
      packId: m['pack_id']! as String,
      entryId: m['entry_id']! as String,
      category: m['category']! as String,
      title: m['title'] as String?,
      arabic: m['arabic']! as String,
      transliteration: m['transliteration'] as String?,
      translations: tr,
      reference: m['reference'] as String?,
    );
  }
}

const _cols =
    'pack_id, entry_id, category, title, arabic, transliteration, '
    'translations_json, reference';

/// Read-only access to installed duas packs.
class DuasRepository {
  DuasRepository(this._db);
  final Database _db;

  Future<List<DuaPack>> packs() async {
    final rows = await _db.rawQuery('''
      SELECT p.id AS id, p.title AS title, p.publisher AS publisher,
             p.edition AS edition, s.name AS source_name, s.id AS source_id,
             l.attribution AS attribution
      FROM dua_pack p
      JOIN content_source s ON s.id = p.content_source_id
      LEFT JOIN content_licence l ON l.source_id = s.id
      ORDER BY p.title
    ''');
    return [
      for (final r in rows)
        DuaPack(
          id: r['id']! as String,
          title: r['title']! as String,
          sourceId: r['source_id']! as String,
          sourceName: r['source_name']! as String,
          publisher: r['publisher'] as String?,
          edition: r['edition'] as String?,
          attribution: r['attribution'] as String?,
        ),
    ];
  }

  Future<List<DuaCategory>> categories() async {
    final rows = await _db.rawQuery(
      'SELECT category, COUNT(*) AS c FROM dua_entry '
      'GROUP BY category ORDER BY category',
    );
    return [
      for (final r in rows)
        DuaCategory(r['category']! as String, r['c']! as int),
    ];
  }

  Future<List<DuaEntry>> entries(String category) async {
    final rows = await _db.rawQuery(
      'SELECT $_cols FROM dua_entry WHERE category = ? '
      'ORDER BY pack_id, sort',
      [category],
    );
    return [for (final r in rows) DuaEntry.fromMap(r)];
  }

  Future<DuaEntry?> entry(String packId, String entryId) async {
    final rows = await _db.rawQuery(
      'SELECT $_cols FROM dua_entry WHERE pack_id = ? AND entry_id = ?',
      [packId, entryId],
    );
    return rows.isEmpty ? null : DuaEntry.fromMap(rows.first);
  }

  Future<int> count() async {
    final r = await _db.rawQuery('SELECT COUNT(*) AS c FROM dua_entry');
    return (r.first['c'] as int?) ?? 0;
  }
}
