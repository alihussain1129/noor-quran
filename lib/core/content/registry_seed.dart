import 'package:sqflite/sqflite.dart';

/// Candidate sources named in the Noor spec. Nothing here claims a licence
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
          'Spec: recommended Arabic text source. Confirm exact licence '
          'terms and required attribution before bundling.',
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
