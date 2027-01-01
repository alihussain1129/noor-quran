import 'package:sqflite/sqflite.dart';

import '../../../core/content/tafseer_blocks_pack_file.dart';
import '../../../core/content/tafseer_blocks_writer.dart';
import 'quran_language.dart' show isRightToLeftLanguage;

export '../../../core/content/tafseer_blocks_pack_file.dart'
    show TafseerBlock, TafseerBlocksPack;

class TafseerBlocksPackInfo {
  const TafseerBlocksPackInfo({
    required this.id,
    required this.sourceId,
    required this.title,
    required this.author,
    required this.language,
    required this.attribution,
    required this.blockCount,
    this.translator,
    this.publisher,
    this.version,
    this.sourceUrl,
    this.licenceNote,
  });

  final String id;
  final String sourceId;
  final String title;
  final String author;
  final String? translator;
  final String language;
  final String? publisher;
  final String? version;
  final String? sourceUrl;
  final String attribution;
  final String? licenceNote;
  final int blockCount;

  bool get isRtl => isRightToLeftLanguage(language);
}

class TafseerBlocksRepository {
  TafseerBlocksRepository(
    this._db, {
    this._prebuilt,
    this._prebuiltPackIds = const {},
  });

  final Database _db;

  /// Optional read-only database of prebuilt packs. A pack id listed in
  /// [_prebuiltPackIds] is always read from it, and hides a same-id pack in
  /// the main database. Everything else uses the main database as before.
  final Database? _prebuilt;
  final Set<String> _prebuiltPackIds;

  Database _dbFor(String packId) {
    final pre = _prebuilt;
    return pre != null && _prebuiltPackIds.contains(packId) ? pre : _db;
  }

  /// Replaces any earlier copy of the same pack, all or nothing.
  Future<void> install(TafseerBlocksPack p) =>
      _db.transaction((txn) => writeTafseerBlocksPack(txn, p));

  Future<void> remove(String packId) async {
    await _db.transaction((txn) async {
      await txn.delete(
        'tafseer_block',
        where: 'pack_id = ?',
        whereArgs: [packId],
      );
      await txn.delete(
        'tafseer_block_pack',
        where: 'id = ?',
        whereArgs: [packId],
      );
    });
  }

  Future<List<TafseerBlocksPackInfo>> packs() async {
    final main = await _packsFrom(_db);
    final pre = _prebuilt;
    if (pre == null || _prebuiltPackIds.isEmpty) return main;
    final extra = [
      for (final p in await _packsFrom(pre))
        if (_prebuiltPackIds.contains(p.id)) p,
    ];
    final all = [
      for (final p in main)
        if (!_prebuiltPackIds.contains(p.id)) p,
      ...extra,
    ]..sort((a, b) => a.title.compareTo(b.title));
    return all;
  }

  String _displayTitle(String sourceId, String sourceTitle) {
    if (sourceId == 'quranenc_urdu_saadi_ur') {
      return "Tafsir al-Sa'di (Urdu)";
    }
    return sourceTitle;
  }

  String _displayAttribution(String sourceId, String sourceAttribution) {
    if (sourceId == 'quranenc_urdu_saadi_ur') {
      return "Tafsir al-Sa'di (Urdu). Author: Abd al-Rahman ibn Nasir al-Sa'di. "
          'Publisher: QuranEnc.com. Language: Urdu. Edition: 1.0.0. '
          'Source: https://quranenc.com/en/browse/urdu_saadi. '
          'Reproduced under QuranEnc.com publishing terms.';
    }
    return sourceAttribution;
  }

  Future<List<TafseerBlocksPackInfo>> _packsFrom(Database db) async {
    final r = await db.query('tafseer_block_pack', orderBy: 'title');
    return [
      for (final m in r)
        TafseerBlocksPackInfo(
          id: m['id']! as String,
          sourceId: m['source_id']! as String,
          title: _displayTitle(
            m['source_id']! as String,
            m['title']! as String,
          ),
          author: m['author']! as String,
          translator: m['translator'] as String?,
          language: m['language']! as String,
          publisher: m['publisher'] as String?,
          version: m['version'] as String?,
          sourceUrl: m['source_url'] as String?,
          attribution: _displayAttribution(
            m['source_id']! as String,
            m['attribution']! as String,
          ),
          licenceNote: m['licence_note'] as String?,
          blockCount: m['block_count']! as int,
        ),
    ];
  }

  TafseerBlock _block(Map<String, Object?> m) => TafseerBlock(
    id: m['block_id']! as int,
    surah: m['surah']! as int,
    ayahStart: m['ayah_start']! as int,
    ayahEnd: m['ayah_end']! as int,
    type: m['type']! as String,
    text: m['text']! as String,
  );

  /// Every block with text whose range contains [ayah], in source order.
  /// A passage block for ayat 1-5 and the per-ayah commentary both appear.
  Future<List<TafseerBlock>> forAyah(String packId, int surah, int ayah) async {
    final r = await _dbFor(packId).query(
      'tafseer_block',
      where:
          'pack_id = ? AND surah = ? AND ayah_start <= ? AND ayah_end >= ? '
          'AND ayah_start >= 1',
      whereArgs: [packId, surah, ayah, ayah],
      orderBy: 'pos',
    );
    return [
      for (final m in r)
        if ((m['text']! as String).trim().isNotEmpty) _block(m),
    ];
  }

  /// Sura-level blocks (introductions, benefits, notes) that have text.
  Future<List<TafseerBlock>> forSurah(String packId, int surah) async {
    final r = await _dbFor(packId).query(
      'tafseer_block',
      where: 'pack_id = ? AND surah = ? AND ayah_start = 0 AND ayah_end = 0',
      whereArgs: [packId, surah],
      orderBy: 'pos',
    );
    return [
      for (final m in r)
        if ((m['text']! as String).trim().isNotEmpty) _block(m),
    ];
  }

  /// Blocks with text for one surah, grouped under their first ayah, in
  /// source order. Sura-level blocks (ayah 0) are left out.
  Future<Map<int, List<TafseerBlock>>> byAyahStart(
    String packId,
    int surah,
  ) async {
    final r = await _dbFor(packId).query(
      'tafseer_block',
      where: 'pack_id = ? AND surah = ? AND ayah_start >= 1',
      whereArgs: [packId, surah],
      orderBy: 'pos',
    );
    final out = <int, List<TafseerBlock>>{};
    for (final m in r) {
      if ((m['text']! as String).trim().isEmpty) continue;
      final b = _block(m);
      (out[b.ayahStart] ??= []).add(b);
    }
    return out;
  }
}
