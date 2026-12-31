import 'package:sqflite_common/sqlite_api.dart';

import 'tafseer_blocks_pack_file.dart';

/// Writes one pack inside an open transaction, replacing any earlier copy of
/// the same pack. Text is stored exactly as the file gave it, empty blocks
/// included. The caller owns the transaction.
Future<void> writeTafseerBlocksPack(
  DatabaseExecutor txn,
  TafseerBlocksPack p,
) async {
  await txn.delete('tafseer_block', where: 'pack_id = ?', whereArgs: [p.id]);
  await txn.delete('tafseer_block_pack', where: 'id = ?', whereArgs: [p.id]);
  await txn.insert('tafseer_block_pack', {
    'id': p.id,
    'source_id': p.sourceId,
    'title': p.title,
    'author': p.author,
    'translator': p.translator,
    'language': p.language,
    'publisher': p.publisher,
    'edition': p.edition,
    'version': p.version,
    'source_url': p.sourceUrl,
    'source_last_update': p.sourceLastUpdate,
    'retrieved_at_utc': p.retrievedAtUtc,
    'attribution': p.attribution,
    'licence_note': p.licenceNote,
    'raw_sha256': p.rawSha256,
    'block_count': p.blocks.length,
  });
  final batch = txn.batch();
  for (var i = 0; i < p.blocks.length; i++) {
    final b = p.blocks[i];
    batch.insert('tafseer_block', {
      'pack_id': p.id,
      'block_id': b.id,
      'pos': i,
      'surah': b.surah,
      'ayah_start': b.ayahStart,
      'ayah_end': b.ayahEnd,
      'type': b.type,
      'text': b.text,
    });
  }
  await batch.commit(noResult: true);
}
