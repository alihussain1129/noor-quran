import 'package:sqflite/sqflite.dart';

/// Revokes previous unsupported QuranEnc approvals.
///
/// The Sa'di review contained placeholder licence wording. The two QuranEnc
/// translation approvals were applied automatically even though the owner
/// had not personally reviewed the terms. Permissions return to unknown.
///
/// This migration deliberately touches only these three licence records.
Future<void> migrationV10(Database db) async {
  const unsupportedLicenceIds = [
    'lic_quranenc_urdu_saadi_ur',
    'lic_quranenc_urdu_junagarhi',
    'lic_quranenc_english_saheeh',
  ];

  for (final id in unsupportedLicenceIds) {
    await db.update(
      'content_licence',
      {
        'licence_name': null,
        'redistribution_allowed': null,
        'offline_storage_allowed': null,
        'update_policy': null,
        'verification_status': 'licence_pending',
        'verified_on': null,
        'notes':
            'Previous unsupported clearance revoked. Owner review of the '
            'provider terms and permissions is required before bundling.',
      },
      where: 'id = ? AND verification_status = ?',
      whereArgs: [id, 'verified'],
    );
  }
}
