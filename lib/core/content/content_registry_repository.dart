import 'dart:io';

import 'package:sqflite/sqflite.dart';

import 'content_models.dart';

class OfflineContentSummary {
  const OfflineContentSummary({
    required this.quranAyahCount,
    required this.downloadedAudioCount,
    required this.installedPackCount,
  });

  final int quranAyahCount;
  final int downloadedAudioCount;
  final int installedPackCount;
}

class ContentRegistryRepository {
  ContentRegistryRepository(this._db);
  final Database _db;

  static bool? _bool(Object? v) => v == null ? null : (v as int) != 0;

  Future<OfflineContentSummary> offlineSummary() async {
    Future<int> count(String sql) async {
      final rows = await _db.rawQuery(sql);
      return (rows.first['total'] as int?) ?? 0;
    }

    final quranAyahCount = await count(
      'SELECT COUNT(*) AS total FROM quran_ayah',
    );
    final audioRows = await _db.rawQuery("""
      SELECT local_path
      FROM quran_audio_download
      WHERE status = 'downloaded' AND local_path IS NOT NULL
    """);
    var downloadedAudioCount = 0;
    for (final row in audioRows) {
      final path = row['local_path'] as String?;
      if (path == null || path.trim().isEmpty) continue;
      try {
        final file = File(path);
        if (await file.exists() && await file.length() > 0) {
          downloadedAudioCount++;
        }
      } on FileSystemException {
        // A stale or inaccessible path is not an offline-ready download.
      }
    }
    final installedPackCount = await count(
      'SELECT COUNT(*) AS total FROM content_version WHERE installed = 1',
    );

    return OfflineContentSummary(
      quranAyahCount: quranAyahCount,
      downloadedAudioCount: downloadedAudioCount,
      installedPackCount: installedPackCount,
    );
  }

  Future<List<RegistryEntry>> entries() async {
    final rows = await _db.rawQuery('''
      SELECT
        s.id AS s_id, s.name AS s_name, s.owner AS s_owner, s.url AS s_url,
        s.category AS s_category, s.notes AS s_notes,
        l.id AS l_id, l.licence_name AS l_name, l.licence_url AS l_url,
        l.attribution AS l_attribution,
        l.redistribution_allowed AS l_redistribution,
        l.offline_storage_allowed AS l_offline,
        l.update_policy AS l_update, l.verification_status AS l_status,
        l.verified_on AS l_verified_on, l.notes AS l_notes
      FROM content_source s
      LEFT JOIN content_licence l ON l.source_id = s.id
      ORDER BY s.name
    ''');

    return rows.map((r) {
      final source = ContentSource(
        id: r['s_id']! as String,
        name: r['s_name']! as String,
        category: r['s_category']! as String,
        owner: r['s_owner'] as String?,
        url: r['s_url'] as String?,
        notes: r['s_notes'] as String?,
      );
      final licence = r['l_id'] == null
          ? null
          : ContentLicence(
              id: r['l_id']! as String,
              sourceId: source.id,
              status: VerificationStatus.parse(r['l_status'] as String?),
              licenceName: r['l_name'] as String?,
              licenceUrl: r['l_url'] as String?,
              attribution: r['l_attribution'] as String?,
              redistributionAllowed: _bool(r['l_redistribution']),
              offlineStorageAllowed: _bool(r['l_offline']),
              updatePolicy: r['l_update'] as String?,
              verifiedOn: r['l_verified_on'] as String?,
              notes: r['l_notes'] as String?,
            );
      return RegistryEntry(source: source, licence: licence);
    }).toList();
  }
}
