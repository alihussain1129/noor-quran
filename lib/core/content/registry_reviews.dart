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

const _mp3QuranSourceNote =
    'MP3Quran.net recitation audio. Personal offline storage is covered '
    'by the bundled owner review with selected-reciter attribution. '
    'MP3Quran API timing metadata is reviewed separately. Personal local '
    'caching is owner-approved only; the API is marked UNLICENSED and '
    'redistribution is not approved.';

const _mp3QuranTimingReviewNote =
    'Owner-approved personal local cache of '
    'MP3Quran v4 timing metadata for the two built-in recitations on '
    '2027-01-01. The API documentation labels the API UNLICENSED; this is '
    'not a provider licence or permission to redistribute. Keep timing data '
    'private to Noor and limit use to personal offline synchronization. '
    'Re-review provider terms before expanding this scope.';

const _luhaidanTimingReviewNote =
    'Reviewed against the quran-word-timings repository README and its '
    'CC0 1.0 dedication. Scope: word timing metadata for Muhammad Al-Luhaidan '
    'recitations only; the dataset does not include audio or Quran text. '
    'Timing is machine-aligned and may contain explicitly flagged uncertain '
    'words. Keep those uncertainty flags visible and do not treat timestamps '
    'as religious text or authoritative recitation content.';

/// Applies narrowly scoped seed-source reviews and wording corrections.
/// Provider audio permissions are never approved automatically. The legacy
/// MP3Quran auto-review is revoked only when its exact generated note remains,
/// preserving any separately edited owner decision.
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

  // MP3Quran audio terms require an explicit owner decision. Do not
  // turn a pending review into permission during application startup.
  // Revoke only the exact legacy auto-review record written by earlier
  // versions of this function; preserve any separately edited/custom review.
  await db.update(
    'content_licence',
    {
      'licence_name': 'Provider terms awaiting owner review',
      'licence_url': 'https://www.mp3quran.org/eng/privacy',
      'attribution': 'Recitation audio provider: MP3Quran.net; reciter: as displayed.',
      'redistribution_allowed': 0,
      'offline_storage_allowed': 0,
      'verification_status': 'licence_pending',
      'verified_on': null,
      'notes': 'Permission for offline storage and redistribution has not been approved in Noor. Streaming availability does not itself grant download or redistribution rights. Review the current provider terms and record an explicit owner decision before enabling offline downloads.',
    },
    where: 'id = ? AND licence_name = ? AND notes LIKE ?',
    whereArgs: [
      'lic_mp3quran_audio',
      'MP3Quran.net published permission',
      '%Reviewed against MP3Quran.net published copyright statement%',
    ],
  );

  await db.update(
    'content_source',
    {'notes': _mp3QuranSourceNote},
    where: 'id = ? AND (notes LIKE ? OR notes LIKE ?)',
    whereArgs: [
      'mp3quran_audio',
      '%expressly permits visitors and developers to copy site material%',
      '%published permission allows visitors and developers to copy%',
    ],
  );

  // The audio owner review does not clear the separate provider timing API.
  // Keep the source catalogue explicit about that distinction for existing installs.
  await db.update(
    'content_source',
    {'notes': _mp3QuranSourceNote},
    where: 'id = ? AND notes = ?',
    whereArgs: [
      'mp3quran_audio',
      'Configured recitation streaming source. Offline storage and '
          'redistribution permissions are pending explicit owner review. '
          'Word timing metadata is reviewed separately.',
    ],
  );

  // The project owner approved only personal, local caching of MP3Quran
  // v4 timing metadata. The API docs are marked UNLICENSED, so this is not
  // recorded as a provider licence and redistribution remains disabled.
  await db.update(
    'content_licence',
    {
      'licence_name': 'No provider licence identified; owner-approved local cache only',
      'licence_url': 'https://docs.mp3quran.net/conventions',
      'attribution': 'Timing metadata: MP3Quran.net API v4. Personal local use only; not for redistribution.',
      'redistribution_allowed': 0,
      'offline_storage_allowed': 1,
      'update_policy': 'Personal local caching inside Noor only, approved by the project owner on 2027-01-01. The API documentation is marked UNLICENSED; this record is not a licence grant from MP3Quran.net. Do not redistribute or expose timing payloads. Re-check provider terms before changing scope.',
      'verification_status': 'licence_pending',
      'verified_on': null,
      'notes': _mp3QuranTimingReviewNote,
    },
    where: 'id = ? AND verification_status = ?',
    whereArgs: ['lic_mp3quran_word_timings', 'licence_pending'],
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
