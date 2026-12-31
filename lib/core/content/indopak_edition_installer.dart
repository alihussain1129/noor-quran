import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:sqflite/sqflite.dart';

import '../../features/quran/data/surah_meta_data.dart';
import 'script_editions.dart';
import 'tanzil_constants.dart';

class IndopakAyahRecord {
  const IndopakAyahRecord({
    required this.surah,
    required this.ayah,
    required this.text,
  });

  final int surah;
  final int ayah;
  final String text;

  Map<String, Object> toJson() => {
    'surah': surah,
    'ayah': ayah,
    'text': text,
  };
}

/// Installs a complete, integrity-checked IndoPak verse edition atomically.
///
/// The default quran_ayah table is never modified. The exact compatible font
/// must also be installed before the edition is marked available to the
/// reader. Callers obtain the records through the trusted Content Sync
/// gateway; this class never stores credentials or accesses the network.
class IndopakEditionInstaller {
  IndopakEditionInstaller(this._db);

  final Database _db;

  static String checksumFor(List<IndopakAyahRecord> records) {
    final sorted = [...records]
      ..sort((a, b) {
        final surahOrder = a.surah.compareTo(b.surah);
        return surahOrder != 0 ? surahOrder : a.ayah.compareTo(b.ayah);
      });
    final canonical = jsonEncode(sorted.map((r) => r.toJson()).toList());
    return sha256.convert(utf8.encode(canonical)).toString();
  }

  Future<void> install({
    required List<IndopakAyahRecord> records,
    required String expectedSha256,
    required bool compatibleFontInstalled,
    DateTime? retrievedAtUtc,
  }) async {
    if (records.length != tanzilExpectedVerses) {
      throw FormatException(
        'IndoPak edition is incomplete: expected '
        '$tanzilExpectedVerses verses, received ${records.length}.',
      );
    }

    final seen = <String>{};
    for (final record in records) {
      if (record.surah < 1 || record.surah > surahMetaData.length) {
        throw FormatException('Invalid IndoPak Surah number: ${record.surah}.');
      }
      final expectedAyahs = surahMetaData[record.surah - 1].ayahs;
      if (record.ayah < 1 || record.ayah > expectedAyahs) {
        throw FormatException(
          'Invalid ayah ${record.surah}:${record.ayah}.',
        );
      }
      if (record.text.trim().isEmpty) {
        throw FormatException(
          'IndoPak text is empty at ${record.surah}:${record.ayah}.',
        );
      }
      if (!seen.add('${record.surah}:${record.ayah}')) {
        throw FormatException(
          'Duplicate IndoPak ayah ${record.surah}:${record.ayah}.',
        );
      }
    }

    for (var surah = 1; surah <= surahMetaData.length; surah++) {
      final expected = surahMetaData[surah - 1].ayahs;
      for (var ayah = 1; ayah <= expected; ayah++) {
        if (!seen.contains('$surah:$ayah')) {
          throw FormatException('Missing IndoPak ayah $surah:$ayah.');
        }
      }
    }

    final actualSha256 = checksumFor(records);
    if (actualSha256.toLowerCase() != expectedSha256.toLowerCase()) {
      throw FormatException(
        'IndoPak content checksum mismatch: expected $expectedSha256, '
        'received $actualSha256.',
      );
    }

    final sorted = [...records]
      ..sort((a, b) {
        final surahOrder = a.surah.compareTo(b.surah);
        return surahOrder != 0 ? surahOrder : a.ayah.compareTo(b.ayah);
      });

    final retrievedAt = (retrievedAtUtc ?? DateTime.now().toUtc()).toUtc();

    await _db.transaction((txn) async {
      final edition = await txn.query(
        'script_edition',
        columns: ['id'],
        where: 'id = ?',
        whereArgs: [qfIndopakEditionId],
        limit: 1,
      );
      if (edition.isEmpty) {
        throw StateError('IndoPak script edition has not been registered.');
      }

      await txn.delete(
        'quran_ayah_edition',
        where: 'edition_id = ?',
        whereArgs: [qfIndopakEditionId],
      );
      final batch = txn.batch();
      for (final record in sorted) {
        batch.insert('quran_ayah_edition', {
          'edition_id': qfIndopakEditionId,
          'surah': record.surah,
          'ayah': record.ayah,
          'text': record.text,
        });
      }
      await batch.commit(noResult: true);

      await txn.insert(
        'content_version',
        {
          'id': qfIndopakTextVersionId,
          'source_id': 'quran_foundation',
          'resource_kind': 'quran_text',
          'language': 'ar',
          'version': 'quran_core:1',
          'retrieved_on': retrievedAt.toIso8601String(),
          'checksum_sha256': actualSha256,
          'installed': 1,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      await txn.update(
        'script_edition',
        {
          'installed': compatibleFontInstalled ? 1 : 0,
          'verification_status': 'unverified',
        },
        where: 'id = ?',
        whereArgs: [qfIndopakEditionId],
      );
    });
  }
}
