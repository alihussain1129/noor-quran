import 'package:sqflite/sqflite.dart';

/// Candidate content sources used by Noor. Nothing here claims a licence
/// is permitted: every licence starts as "licence_pending" with unknown
/// permissions. Rows use INSERT OR IGNORE, so re-running never overwrites a
/// status that was reviewed later.
Future<void> seedContentRegistry(Database db) async {
  const sources = <Map<String, Object?>>[
    {
      'id': 'tanzil',
      'name': 'Tanzil Quran Project',
      'url': 'https://tanzil.net/',
      'category': 'quran_text',
      'notes':
          'Coverage: Arabic Quran text only (CC BY 3.0), verbatim, with '
          'required attribution. Tanzil translations have separate terms '
          'and are not covered by this clearance.',
    },
    {
      'id': 'quran_foundation',
      'name': 'Quran Foundation (developer platform)',
      'url': 'https://api-docs.quran.foundation/',
      'category': 'quran_platform',
      'notes':
          'Spec: use Content Sync for offline resources, including its '
          '7-day update requirement. No API secrets in the APK.',
    },
    {
      'id': 'mp3quran_audio',
      'name': 'MP3Quran.net',
      'url': 'https://www.mp3quran.net/eng/privacy/',
      'category': 'quran_audio',
      'notes':
          'MP3Quran published permission allows visitors and developers to copy '
          'site material or use site URLs. Audio-only review is recorded '
          'separately; word timings are not covered by this source.',
    },
    {
      'id': 'luhaidan_word_timings',
      'name': 'Quran Word Timings — Muhammad Al-Luhaidan',
      'url': 'https://github.com/its3li/quran-word-timings',
      'category': 'quran_audio_timing',
      'notes':
          'Remote word-timestamp data is published under CC0 1.0. The '
          'dataset does not include the recitation audio; audio permissions '
          'must be reviewed separately with MP3Quran.net.',
    },
    {
      'id': 'sunnah_com',
      'name': 'Sunnah.com',
      'url': 'https://sunnah.com/developers',
      'category': 'hadith',
      'notes':
          'Spec: API access may need to be requested. Offline storage '
          'and redistribution rights are not assumed.',
    },
  ];

  final batch = db.batch();
  for (final s in sources) {
    batch.insert(
      'content_source',
      s,
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    batch.insert('content_licence', {
      'id': 'lic_${s['id']}',
      'source_id': s['id'],
      'verification_status': 'licence_pending',
      'notes': 'Not yet reviewed.',
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }
  await batch.commit(noResult: true);
}
