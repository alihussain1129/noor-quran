import 'package:sqflite/sqflite.dart';

import 'quran_language.dart' show isRightToLeftLanguage;

class TafseerPack {
  const TafseerPack({
    required this.id,
    required this.sourceId,
    required this.language,
    required this.isRtl,
    required this.title,
    required this.author,
    required this.textFormat,
    this.publisher,
    this.edition,
  });

  final String id;
  final String sourceId;
  final String language;
  final bool isRtl;
  final String title;
  final String author;
  final String textFormat; // plain | markdown | html
  final String? publisher;
  final String? edition;
}

class TafseerEntry {
  const TafseerEntry({
    required this.ayahStart,
    required this.ayahEnd,
    required this.body,
  });

  final int ayahStart;
  final int ayahEnd;
  final String body;

  bool get isRange => ayahEnd > ayahStart;
}

class TafseerRepository {
  TafseerRepository(this._db);
  final Database _db;

  Future<List<TafseerPack>> packs() async {
    final rows = await _db.query('tafseer_pack', orderBy: 'id');
    return rows
        .map(
          (r) => TafseerPack(
            id: r['id']! as String,
            sourceId: r['content_source_id']! as String,
            language: r['language']! as String,
            isRtl:
                (r['direction'] as String?)?.trim().toLowerCase() == 'rtl' ||
                isRightToLeftLanguage(r['language']! as String),
            title: r['title']! as String,
            author: r['author']! as String,
            textFormat: r['text_format']! as String,
            publisher: r['publisher'] as String?,
            edition: r['edition'] as String?,
          ),
        )
        .toList();
  }

  /// The entry whose range contains [ayah], exactly as stored, or null.
  Future<TafseerEntry?> entry(String packId, int surah, int ayah) async {
    final rows = await _db.query(
      'tafseer_entry',
      where: 'pack_id = ? AND surah = ? AND ayah_start <= ? AND ayah_end >= ?',
      whereArgs: [packId, surah, ayah, ayah],
      orderBy: 'ayah_start DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final r = rows.first;
    return TafseerEntry(
      ayahStart: r['ayah_start']! as int,
      ayahEnd: r['ayah_end']! as int,
      body: r['body']! as String,
    );
  }
}
