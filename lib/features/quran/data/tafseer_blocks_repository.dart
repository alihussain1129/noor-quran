import 'package:sqflite/sqflite.dart';

import '../../../core/content/tafseer_blocks_pack_file.dart';
import '../../../core/content/tafseer_blocks_writer.dart';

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

  bool get isRtl => language == 'ur' || language == 'ar';
}

class TafseerBlocksRepository {
  TafseerBlocksRepository(this._db);
  final Database _db;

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
    final r = await _db.query('tafseer_block_pack', orderBy: 'title');
    return [
      for (final m in r)
        TafseerBlocksPackInfo(
          id: m['id']! as String,
          sourceId: m['source_id']! as String,
          title: m['title']! as String,
          author: m['author']! as String,
          translator: m['translator'] as String?,
          language: m['language']! as String,
          publisher: m['publisher'] as String?,
          version: m['version'] as String?,
          sourceUrl: m['source_url'] as String?,
          attribution: m['attribution']! as String,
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
    final r = await _db.query(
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
    final r = await _db.query(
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
    final r = await _db.query(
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
