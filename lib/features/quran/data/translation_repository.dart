import 'package:sqflite/sqflite.dart';

import 'quran_language.dart' show isRightToLeftLanguage;

class TranslationPack {
  const TranslationPack({
    required this.id,
    required this.sourceId,
    required this.language,
    required this.isRtl,
    required this.title,
    required this.translator,
    this.publisher,
    this.edition,
    this.sourceReference,
  });

  final String id;
  final String sourceId;
  final String language;
  final bool isRtl;
  final String title;
  final String translator;
  final String? publisher;
  final String? edition;
  final String? sourceReference;
}

class TranslationRepository {
  TranslationRepository(this._db);
  final Database _db;

  Future<List<TranslationPack>> packs() async {
    final rows = await _db.query('translation_pack', orderBy: 'id');
    return rows
        .map(
          (r) => TranslationPack(
            id: r['id']! as String,
            sourceId: r['content_source_id']! as String,
            language: r['language']! as String,
            isRtl:
                (r['direction'] as String?)?.trim().toLowerCase() == 'rtl' ||
                isRightToLeftLanguage(r['language']! as String),
            title: r['title']! as String,
            translator: r['translator']! as String,
            publisher: r['publisher'] as String?,
            edition: r['edition'] as String?,
            sourceReference: r['source_reference'] as String?,
          ),
        )
        .toList();
  }

  /// ayah number -> text, exactly as stored.
  Future<Map<int, String>> surahTexts(String packId, int surah) async {
    final rows = await _db.query(
      'translation_text',
      columns: ['ayah', 'text'],
      where: 'pack_id = ? AND surah = ?',
      whereArgs: [packId, surah],
      orderBy: 'ayah',
    );
    return {for (final r in rows) r['ayah']! as int: r['text']! as String};
  }
}
