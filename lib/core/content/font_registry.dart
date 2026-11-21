import 'package:sqflite/sqflite.dart';

const qfIndopakFontSourceId = 'qf_indopak_font';
const qfIndopakFontVersionId = 'qf_indopak_nastaleeq_waqf_lazim_v4_2_1';
const qfIndopakFontFamily = 'IndoPakNastaleeq';
const qfIndopakFontAsset = 'assets/fonts/indopak-nastaleeq-waqf-lazim-v4.2.1.ttf';
const qfIndopakFontSha256 =
    '4c8f002e7538ef6351ac676eb0f2c1708ecd17f6f8a5fc4a19dbc8eaf4dddff5';
const qfFontCredit = 'Quran fonts provided by Quran Foundation.';

/// Registers the Quran Foundation IndoPak Nastaleeq font as a pending source.
/// Nothing here marks the licence verified: that needs an explicit review
/// after the Developer Console account is confirmed active. INSERT OR IGNORE,
/// so re-running never overwrites a later review.
Future<void> seedFontRegistry(Database db) async {
  final batch = db.batch();
  batch.insert('content_source', {
    'id': qfIndopakFontSourceId,
    'name': 'Quran Foundation IndoPak Nastaleeq font (waqf-lazim v4.2.1)',
    'owner': 'Quran Foundation',
    'url':
        'https://api-docs.quran.foundation/docs/tutorials/fonts/font-rendering/',
    'category': 'font',
    'notes':
        'Required companion font for text_indopak_nastaleeq. Bundling is '
        'allowed only with an active Developer Console account, a visible '
        'credit to Quran Foundation, and distribution only as part of the '
        'app. Do not substitute another font.',
  }, conflictAlgorithm: ConflictAlgorithm.ignore);
  batch.insert('content_licence', {
    'id': 'lic_$qfIndopakFontSourceId',
    'source_id': qfIndopakFontSourceId,
    'licence_name': 'Quran Foundation Developer Terms (font bundling clause)',
    'licence_url': 'https://api-docs.quran.foundation/legal/developer-terms/',
    'attribution': qfFontCredit,
    'update_policy':
        'Refresh bundled copies in new app releases. Not redistributable '
        'separately from the app.',
    'verification_status': 'licence_pending',
    'notes':
        'Conditions read from the terms. Awaiting owner confirmation that '
        'the Developer Console account is active.',
  }, conflictAlgorithm: ConflictAlgorithm.ignore);
  batch.insert('content_version', {
    'id': qfIndopakFontVersionId,
    'source_id': qfIndopakFontSourceId,
    'resource_kind': 'font',
    'language': 'ar',
    'version': 'waqf-lazim-v4.2.1',
    'checksum_sha256': qfIndopakFontSha256,
    'installed': 0,
  }, conflictAlgorithm: ConflictAlgorithm.ignore);
  await batch.commit(noResult: true);
}
