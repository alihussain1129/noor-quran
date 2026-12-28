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

const _mp3QuranReviewNote =
    'Reviewed against MP3Quran.net published copyright statement at '
    'https://www.mp3quran.net/eng/privacy/ and its contact page. The site '
    'expressly permits visitors and developers to copy site material or use '
    'site URLs. Scope: MP3Quran-hosted recitation audio used by URL and '
    'downloaded for offline listening in Noor. Recheck if provider terms or '
    'hosting source changes.';

const _tanzilReviewNote =
    'Reviewed by the project owner from the terms inside the downloaded '
    'file (sha256 bf4f57b9...12c8) and tanzil.net. Scope: Arabic Quran '
    'text only. This clearance does not cover any translations.';

const _luhaidanTimingReviewNote =
    'Reviewed against the quran-word-timings repository README and its '
    'CC0 1.0 dedication. Scope: word timing metadata for Muhammad Al-Luhaidan '
    'recitations only; the dataset does not include audio or Quran text. '
    'Timing is machine-aligned and may contain explicitly flagged uncertain '
    'words. Keep those uncertainty flags visible and do not treat timestamps '
    'as religious text or authoritative recitation content.';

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

  // MP3Quran expressly permits visitors and developers to copy site
  // material or use site URLs. This review covers its hosted recitation audio
  // only; the separately sourced word-timing dataset is not covered.
  await db.update(
    'content_licence',
    {
      'licence_name': 'MP3Quran.net published permission',
      'licence_url': 'https://www.mp3quran.net/eng/privacy/',
      'attribution': 'Recitation audio: MP3Quran.net; reciter: as displayed.',
      'redistribution_allowed': 1,
      'offline_storage_allowed': 1,
      'update_policy': 'Use HTTPS URLs from MP3Quran.net. Attribute MP3Quran.net and the reciter. Do not alter recitation audio. Recheck provider policy before changing provider or bundling audio in a public release.',
      'verification_status': 'verified',
      'verified_on': '2026-12-28',
      'notes': _mp3QuranReviewNote,
    },
    where: 'id = ? AND verification_status = ?',
    whereArgs: ['lic_mp3quran_audio', 'licence_pending'],
  );

  await db.update(
    'content_source',
    {
      'url': 'https://www.mp3quran.net/eng/privacy/',
      'notes': 'MP3Quran.net expressly permits visitors and developers to copy site material or use site URLs. Audio only; timing data is reviewed separately.',
    },
    where: 'id = ?',
    whereArgs: ['mp3quran_audio'],
  );

  // Word timing metadata is dedicated to the public domain under CC0 1.0.
  // This does not grant rights to the separately hosted recitation audio.
  await db.update(
    'content_licence',
    {
      'licence_name': 'Creative Commons CC0 1.0 Universal',
      'licence_url': 'https://creativecommons.org/publicdomain/zero/1.0/',
      'attribution': 'Word timing data: its3li/quran-word-timings (CC0 1.0).',
      'redistribution_allowed': 1,
      'offline_storage_allowed': 1,
      'update_policy': 'CC0 1.0 public-domain dedication. Timing metadata may be copied, stored and redistributed. Keep this permission separate from recitation audio rights; preserve uncertainty flags and identify the dataset/version used.',
      'verification_status': 'verified',
      'verified_on': '2026-12-28',
      'notes': _luhaidanTimingReviewNote,
    },
    where: 'id = ? AND verification_status = ?',
    whereArgs: ['lic_luhaidan_word_timings', 'licence_pending'],
  );

  await db.update(
    'content_source',
    {
      'notes': 'Word timing metadata only (CC0 1.0). Audio files are not included; recitation audio rights are reviewed separately. Machine-aligned timestamps may contain uncertainty flags.',
    },
    where: 'id = ?',
    whereArgs: ['luhaidan_word_timings'],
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
