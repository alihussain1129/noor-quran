import 'package:sqflite/sqflite.dart';

/// Licence decisions made by the project owner after reading the provider's
/// terms. Each review applies once, only to a licence still pending.
Future<void> applyRegistryReviews(Database db) async {
  await db.update(
    'content_licence',
    {
      'licence_name': 'Creative Commons Attribution 3.0',
      'licence_url': 'https://creativecommons.org/licenses/by/3.0/',
      'attribution': 'Tanzil Quran Text (Uthmani, Version 1.1). Copyright (C) 2007-2026 Tanzil Project. tanzil.net',
      'redistribution_allowed': 1,
      'offline_storage_allowed': 1,
      'update_policy': 'Text must stay verbatim. Credit the Tanzil Project, link to tanzil.net, keep the copyright notice.',
      'verification_status': 'verified',
      'verified_on': '2026-11-21',
      'notes': 'Reviewed by the project owner from the terms inside the downloaded file (sha256 bf4f57b9...12c8) and tanzil.net.',
    },
    where: 'id = ? AND verification_status = ?',
    whereArgs: ['lic_tanzil', 'licence_pending'],
  );
}
