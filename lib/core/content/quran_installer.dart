import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:sqflite/sqflite.dart';

import 'content_registry_repository.dart';
import 'tanzil_constants.dart';

class LicenceNotCleared implements Exception {
  const LicenceNotCleared(this.sourceId);
  final String sourceId;
  @override
  String toString() => 'Source "$sourceId" is not cleared for bundling.';
}

class ChecksumMismatch implements Exception {
  const ChecksumMismatch(this.actual);
  final String actual;
  @override
  String toString() => 'Quran file checksum does not match: $actual';
}

class InvalidQuranFile implements Exception {
  const InvalidQuranFile(this.message);
  final String message;
  @override
  String toString() => 'Invalid Quran file: $message';
}

class QuranAyahRow {
  const QuranAyahRow(this.surah, this.ayah, this.text);
  final int surah;
  final int ayah;
  final String text;
}

/// Parses Tanzil "surah|ayah|text" lines. Lines starting with # are the
/// copyright header and are skipped. The text itself is never changed.
List<QuranAyahRow> parseTanzilText(String raw) {
  final rows = <QuranAyahRow>[];
  for (final line in const LineSplitter().convert(raw)) {
    if (line.trim().isEmpty || line.startsWith('#')) {
      continue;
    }
    final a = line.indexOf('|');
    final b = a < 0 ? -1 : line.indexOf('|', a + 1);
    if (a < 0 || b < 0) {
      throw InvalidQuranFile('bad line: $line');
    }
    final surah = int.tryParse(line.substring(0, a));
    final ayah = int.tryParse(line.substring(a + 1, b));
    if (surah == null || ayah == null) {
      throw InvalidQuranFile('bad numbers: $line');
    }
    rows.add(QuranAyahRow(surah, ayah, line.substring(b + 1)));
  }
  if (rows.length != tanzilExpectedVerses) {
    throw InvalidQuranFile(
      'expected $tanzilExpectedVerses verses, found ${rows.length}',
    );
  }
  return rows;
}

abstract final class QuranInstaller {
  static Future<bool> isInstalled(Database db) async {
    final n =
        (await db.rawQuery('SELECT COUNT(*) AS c FROM quran_ayah')).first['c']!
            as int;
    final v =
        (await db.rawQuery(
              'SELECT COUNT(*) AS c FROM content_version WHERE id = ? AND installed = 1',
              [tanzilVersionId],
            )).first['c']!
            as int;
    return n == tanzilExpectedVerses && v == 1;
  }

  /// Installs the Tanzil text. Refuses unless the registry clears the source
  /// and the file matches the checksum that was reviewed.
  static Future<void> install(Database db, String rawText) async {
    final entries = await ContentRegistryRepository(db).entries();
    final tanzil = entries
        .where((e) => e.source.id == tanzilSourceId)
        .firstOrNull;
    if (tanzil == null || !tanzil.canBundle) {
      throw const LicenceNotCleared(tanzilSourceId);
    }

    final hash = sha256.convert(utf8.encode(rawText)).toString();
    if (hash != tanzilUthmaniSha256) {
      throw ChecksumMismatch(hash);
    }
    final rows = parseTanzilText(rawText);

    await db.transaction((txn) async {
      await txn.delete('quran_ayah');
      final batch = txn.batch();
      for (final r in rows) {
        batch.insert('quran_ayah', {
          'surah': r.surah,
          'ayah': r.ayah,
          'text': r.text,
          'source_id': tanzilSourceId,
        });
      }
      batch.insert('content_version', {
        'id': tanzilVersionId,
        'source_id': tanzilSourceId,
        'resource_kind': 'quran_text',
        'language': 'ar',
        'version': '1.1',
        'retrieved_on': '2026-11-21',
        'checksum_sha256': hash,
        'installed': 1,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await batch.commit(noResult: true);
    });
  }

  static Future<void> ensureInstalled(
    Database db,
    Future<String> Function() loadText,
  ) async {
    if (await isInstalled(db)) {
      return;
    }
    await install(db, await loadText());
  }
}
