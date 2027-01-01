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
      'url': 'https://www.mp3quran.org/eng/privacy',
      'category': 'quran_audio',
      'notes':
          'MP3Quran.net recitation audio. Personal offline storage is covered '
          'by the bundled owner review with selected-reciter attribution. '
          'MP3Quran API Ayah/word timing metadata is a separate source and remains '
          'pending explicit owner review.',
    },
    {
      'id': 'luhaidan_taraweeh_podcast',
      'name': 'Sheikh Muhammad Al-Luhaidan Jamaat & Taraweeh podcast',
      'url': 'https://anchor.fm/s/110841e10/podcast/rss',
      'category': 'quran_audio',
      'notes':
          'Publisher podcast feed and Apple directory metadata for Jamaat and '
          'Taraweeh recordings. Online streaming is available. App-managed '
          'offline storage and redistribution remain pending explicit owner '
          'review; do not download recordings until cleared.',
    },
    {
      'id': 'mp3quran_word_timings',
      'name': 'MP3Quran.net recitation timing API',
      'url': 'https://docs.mp3quran.net/api/v4/',
      'category': 'quran_audio_timing',
      'notes':
          'Provider-generated Ayah and word timing metadata for MP3Quran recitations. '
          'Separate from the CC0 Al-Luhaidan timing dataset. Streaming or '
          'display permission does not imply offline-storage or redistribution '
          'permission; keep disabled until explicit source review.',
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
