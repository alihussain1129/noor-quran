import 'package:sqflite/sqflite.dart';

const _tanzilSourceNote =
    'Coverage: Arabic Quran text only (CC BY 3.0), verbatim, with '
    'required attribution. Tanzil translations have separate terms '
    'and are not covered by this clearance.';

const _tanzilUpdatePolicy =
    'Arabic Quran text only: keep the text verbatim. Credit the Tanzil '
    'Project, link to tanzil.net, and keep the copyright notice. '
    'This review does not cover translations; each translation has '
    'separate terms.';

const _tanzilReviewNote =
    'Reviewed by the project owner from the terms inside the downloaded '
    'file (sha256 bf4f57b9...12c8) and tanzil.net. Scope: Arabic Quran '
    'text only. This clearance does not cover any translations.';

/// Licence decisions made by the project owner after reading the
/// provider's terms. The initial review applies only to pending records.
/// Narrow wording corrections below also update known older default text,
/// without overwriting custom notes or changing an existing review status.
Future<void> applyRegistryReviews(Database db) async {
  await db.update(
    'content_licence',
    {
      'licence_name': 'Creative Commons Attribution 3.0',
      'licence_url': 'https://creativecommons.org/licenses/by/3.0/',
      'attribution':
          'Tanzil Quran Text (Uthmani, Version 1.1). Copyright (C) '
          '2007-2026 Tanzil Project. tanzil.net',
      'redistribution_allowed': 1,
      'offline_storage_allowed': 1,
      'update_policy': _tanzilUpdatePolicy,
      'verification_status': 'verified',
      'verified_on': '2026-11-21',
      'notes': _tanzilReviewNote,
    },
    where: 'id = ? AND verification_status = ?',
    whereArgs: ['lic_tanzil', 'licence_pending'],
  );

  // Upgrade only the original seeded source note. Preserve custom notes.
  await db.update(
    'content_source',
    {'notes': _tanzilSourceNote},
    where: 'id = ? AND notes = ?',
    whereArgs: [
      'tanzil',
      'Spec: recommended Arabic text source. Confirm exact licence '
          'terms and required attribution before bundling.',
    ],
  );

  // Clarify known older review wording without changing permissions,
  // verification status, or any user-edited text.
  await db.update(
    'content_licence',
    {'update_policy': _tanzilUpdatePolicy},
    where: 'id = ? AND update_policy = ?',
    whereArgs: [
      'lic_tanzil',
      'Text must stay verbatim. Credit the Tanzil Project, link to '
          'tanzil.net, keep the copyright notice.',
    ],
  );

  await db.update(
    'content_licence',
    {'notes': _tanzilReviewNote},
    where: 'id = ? AND notes = ?',
    whereArgs: [
      'lic_tanzil',
      'Reviewed by the project owner from the terms inside the '
          'downloaded file (sha256 bf4f57b9...12c8) and tanzil.net.',
    ],
  );
}

const quranEncReviewDate = '2026-11-25';

const _quranEncConditions =
    'QuranEnc.com terms for translations: the content may be downloaded and '
    're-published if (1) nothing is modified, added or deleted, footnotes '
    'included; (2) the publisher and QuranEnc.com are clearly named; (3) the '
    'version number is shown; (4) the transcript information stays inside '
    'the document; (5) notes on the translation are reported to QuranEnc.com; '
    '(6) the latest version from QuranEnc.com is used; (7) no inappropriate '
    'advertisements are shown with it.';

const _quranEncReviewNote =
    'Terms read from the saved QuranEnc page for this translation '
    '(~/noor_data/quranenc/terms_<key>.html, downloaded 2026-11-25) by the '
    'assistant, at the project owner\'s request. The owner has not read them '
    'personally. Scope: free, non-commercial sharing inside the app, text '
    'and footnotes unmodified. The terms do not mention commercial use, and '
    'this review does not cover it. Open duties for the owner: report notes '
    'to QuranEnc (5) and refresh to the latest version (6).';

/// Review of the QuranEnc translations. Applies only to records that are still
/// pending, so a later decision by the owner is never overwritten.
Future<void> applyQuranEncReviews(DatabaseExecutor db) async {
  for (final key in const ['urdu_junagarhi', 'english_saheeh']) {
    await db.update(
      'content_licence',
      {
        'licence_name': 'QuranEnc.com terms for translations',
        'licence_url': 'https://quranenc.com/en/browse/$key',
        'redistribution_allowed': 1,
        'offline_storage_allowed': 1,
        'update_policy': _quranEncConditions,
        'verification_status': 'verified',
        'verified_on': quranEncReviewDate,
        'notes': _quranEncReviewNote,
      },
      where: 'id = ? AND verification_status = ?',
      whereArgs: ['lic_quranenc_$key', 'licence_pending'],
    );
  }
}
