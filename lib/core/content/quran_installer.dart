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
  /// Fast check used at app start: the version row is right and the verse
  /// count is exact. The full checksum check ([isInstalled]) runs afterwards.
  static Future<bool> isInstalledQuick(Database db) async {
    final versionRows = await db.query(
      'content_version',
      columns: ['source_id', 'checksum_sha256', 'installed'],
      where: 'id = ?',
      whereArgs: [tanzilVersionId],
      limit: 1,
    );
    if (versionRows.length != 1) return false;
    final version = versionRows.single;
    if (version['source_id'] != tanzilSourceId ||
        version['checksum_sha256'] != tanzilUthmaniSha256 ||
        version['installed'] != 1) {
      return false;
    }
    final count = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM quran_ayah'),
    );
    return count == tanzilExpectedVerses;
  }

  static Future<bool> isInstalled(Database db) async {
    final versionRows = await db.query(
      'content_version',
      columns: ['source_id', 'checksum_sha256', 'installed'],
      where: 'id = ?',
      whereArgs: [tanzilVersionId],
      limit: 1,
    );
    if (versionRows.length != 1) return false;
    final version = versionRows.single;
    if (version['source_id'] != tanzilSourceId ||
        version['checksum_sha256'] != tanzilUthmaniSha256 ||
        version['installed'] != 1) {
      return false;
    }

    final rows = await db.query(
      'quran_ayah',
      columns: ['surah', 'ayah', 'text', 'source_id'],
      orderBy: 'surah, ayah',
    );
    if (rows.length != tanzilExpectedVerses) return false;

    // Reconstruct the exact canonical payload installed by parseTanzilText.
    // Checking the stored text (not just its row count) catches accidental
    // edits to Arabic letters, harakat, shaddah and Quranic annotation marks.
    final canonical = StringBuffer();
    for (final row in rows) {
      if (row['source_id'] != tanzilSourceId) return false;
      canonical
        ..write(row['surah'])
        ..write('|')
        ..write(row['ayah'])
        ..write('|')
        ..write(row['text'])
        ..write('\n');
    }
    final digest = sha256.convert(utf8.encode(canonical.toString())).toString();
    return digest == tanzilDatabaseSha256;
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
