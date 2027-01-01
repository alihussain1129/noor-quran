import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:sqflite/sqflite.dart';

import 'quran_installer.dart' show LicenceNotCleared;
import 'tafseer_prebuilt_builder.dart' show prebuiltTafseerSchemaVersion;

/// Thrown when a prebuilt database or its manifest cannot be trusted.
class PrebuiltIntegrityError implements Exception {
  const PrebuiltIntegrityError(this.message);
  final String message;

  @override
  String toString() => 'Prebuilt tafseer database refused: $message';
}

/// The manifest written next to a prebuilt database by the builder.
class PrebuiltManifest {
  const PrebuiltManifest({
    required this.packId,
    required this.sourceId,
    required this.schemaVersion,
    required this.blockCount,
    this.emptyTextBlocks,
    this.uncoveredAyahCount,
    this.sourceFileSha256,
    required this.dbSha256,
    required this.dbBytes,
  });

  final String packId;
  final String sourceId;
  final int schemaVersion;
  final int blockCount;
  final int? emptyTextBlocks;
  final int? uncoveredAyahCount;
  final String? sourceFileSha256;
  final String dbSha256;
  final int dbBytes;

  static final _hex64 = RegExp(r'^[0-9a-f]{64}$');

  /// Throws [PrebuiltIntegrityError] for anything that is not exactly right.
  static PrebuiltManifest parse(String raw) {
    final Object? json;
    try {
      json = jsonDecode(raw);
    } on FormatException catch (e) {
      throw PrebuiltIntegrityError('manifest is not valid JSON: ${e.message}');
    }
    if (json is! Map<String, Object?>) {
      throw const PrebuiltIntegrityError('manifest is not a JSON object');
    }
    final map = json;
    String str(String k) {
      final v = map[k];
      if (v is! String || v.isEmpty) {
        throw PrebuiltIntegrityError('manifest field "$k" is missing');
      }
      return v;
    }

    int num_(String k) {
      final v = map[k];
      if (v is! int || v < 0) {
        throw PrebuiltIntegrityError('manifest field "$k" is missing');
      }
      return v;
    }

    String? optionalSha(String key) {
      final value = map[key];
      if (value == null) return null;
      if (value is! String || !_hex64.hasMatch(value)) {
        throw PrebuiltIntegrityError(
          'manifest $key is not 64 lowercase hex characters',
        );
      }
      return value;
    }

    int? optionalNum(String key) {
      final value = map[key];
      if (value == null) return null;
      if (value is! int || value < 0) {
        throw PrebuiltIntegrityError(
          'manifest field "$key" is not a non-negative integer',
        );
      }
      return value;
    }

    final sourceSha = optionalSha('sourceFileSha256');
    final sha = str('dbSha256');
    if (!_hex64.hasMatch(sha)) {
      throw const PrebuiltIntegrityError(
        'manifest dbSha256 is not 64 lowercase hex characters',
      );
    }
    if (json['integrityCheck'] != 'ok') {
      throw const PrebuiltIntegrityError(
        'manifest does not record a passed integrity check',
      );
    }
    final blockCount = num_('blockCount');
    final emptyTextBlocks = optionalNum('emptyTextBlocks');
    final uncoveredAyahCount = optionalNum('uncoveredAyahCount');
    if (emptyTextBlocks != null && emptyTextBlocks > blockCount) {
      throw const PrebuiltIntegrityError(
        'manifest emptyTextBlocks exceeds blockCount',
      );
    }
    return PrebuiltManifest(
      packId: str('packId'),
      sourceId: str('sourceId'),
      schemaVersion: num_('schemaVersion'),
      blockCount: blockCount,
      emptyTextBlocks: emptyTextBlocks,
      uncoveredAyahCount: uncoveredAyahCount,
      sourceFileSha256: sourceSha,
      dbSha256: sha,
      dbBytes: num_('dbBytes'),
    );
  }
}

class PrebuiltOpenResult {
  const PrebuiltOpenResult({
    required this.db,
    required this.copied,
    required this.manifest,
  });

  /// Read-only database. The caller closes it.
  final Database db;

  /// True when the file was copied now, false when it was already in place.
  final bool copied;
  final PrebuiltManifest manifest;
}

bool _matches(List<int> bytes, PrebuiltManifest m) =>
    bytes.length == m.dbBytes && sha256.convert(bytes).toString() == m.dbSha256;

void _requireMatch(List<int> bytes, PrebuiltManifest m, String what) {
  if (bytes.length != m.dbBytes) {
    throw PrebuiltIntegrityError(
      '$what has ${bytes.length} bytes, the manifest says ${m.dbBytes}',
    );
  }
  if (sha256.convert(bytes).toString() != m.dbSha256) {
    throw PrebuiltIntegrityError('$what does not match the manifest SHA-256');
  }
}

/// Same rule as RegistryEntry.canBundle and the blocks installer.
Future<bool> isTafseerSourceCleared(
  DatabaseExecutor appDb,
  String sourceId,
) async {
  final rows = await appDb.query(
    'content_licence',
    columns: [
      'verification_status',
      'redistribution_allowed',
      'offline_storage_allowed',
    ],
    where: 'source_id = ?',
    whereArgs: [sourceId],
    limit: 1,
  );
  if (rows.isEmpty) return false;
  final l = rows.first;
  return l['verification_status'] == 'verified' &&
      l['redistribution_allowed'] == 1 &&
      l['offline_storage_allowed'] == 1;
}

/// Opens a prebuilt tafseer database only if its licence is cleared and its
/// bytes match the manifest.
///
/// Order: manifest, licence, source checksum, atomic copy with a second
/// checksum, read-only open and content checks. If the licence is not
/// cleared, nothing is written. A wrong or half-copied destination is
/// replaced, never opened.
Future<PrebuiltOpenResult> openLicensedPrebuiltTafseerDb({
  required DatabaseFactory factory,
  required DatabaseExecutor appDb,
  required File sourceDb,
  required String expectedSourceId,
  required String destPath,
  File? manifestFile,
}) async {
  // sqflite_common_ffi resolves relative paths against its own folder.
  final dest = File(destPath).absolute.path;
  final mf = manifestFile ?? File('${sourceDb.path}.manifest.json');

  final String rawManifest;
  try {
    rawManifest = await mf.readAsString();
  } on FileSystemException catch (e) {
    throw PrebuiltIntegrityError('cannot read the manifest: ${e.message}');
  }
  final m = PrebuiltManifest.parse(rawManifest);

  if (m.sourceId != expectedSourceId) {
    throw PrebuiltIntegrityError(
      'manifest sourceId "${m.sourceId}" is not the expected '
      '"$expectedSourceId"',
    );
  }
  // The bundled QuranEnc Sa'di edition is advertised as a complete Quran
  // reference. Other user-imported prebuilt packs may intentionally be partial.
  if (m.sourceId == 'quranenc_urdu_saadi_ur' &&
      (m.uncoveredAyahCount != 0 ||
          m.emptyTextBlocks == null ||
          m.sourceFileSha256 == null)) {
    throw const PrebuiltIntegrityError(
      'manifest reports uncovered Ayahs',
    );
  }
  if (m.schemaVersion != prebuiltTafseerSchemaVersion) {
    throw PrebuiltIntegrityError(
      'manifest schemaVersion ${m.schemaVersion} is not supported',
    );
  }

  if (!await isTafseerSourceCleared(appDb, expectedSourceId)) {
    throw LicenceNotCleared(expectedSourceId);
  }

  var copied = false;
  final destFile = File(dest);
  final alreadyGood =
      destFile.existsSync() && _matches(await destFile.readAsBytes(), m);

  if (!alreadyGood) {
    final List<int> bytes;
    try {
      bytes = await sourceDb.readAsBytes();
    } on FileSystemException catch (e) {
      throw PrebuiltIntegrityError('cannot read the source: ${e.message}');
    }
    _requireMatch(bytes, m, 'source file');

    Directory(destFile.parent.path).createSync(recursive: true);
    final tmp = File('$dest.tmp');
    if (tmp.existsSync()) tmp.deleteSync();
    try {
      await tmp.writeAsBytes(bytes, flush: true);
      _requireMatch(await tmp.readAsBytes(), m, 'copied file');
      tmp.renameSync(dest);
    } catch (_) {
      if (tmp.existsSync()) tmp.deleteSync();
      rethrow;
    }
    copied = true;
  }

  final db = await factory.openDatabase(
    dest,
    options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
  );
  try {
    final version = Sqflite.firstIntValue(
      await db.rawQuery('PRAGMA user_version'),
    );
    if (version != m.schemaVersion) {
      throw PrebuiltIntegrityError('user_version is $version');
    }
    final pack = await db.query(
      'tafseer_block_pack',
      columns: ['id'],
      where: 'id = ?',
      whereArgs: [m.packId],
    );
    if (pack.length != 1) {
      throw PrebuiltIntegrityError('pack "${m.packId}" not found in the file');
    }
    final rows = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM tafseer_block'),
    );
    if (rows != m.blockCount) {
      throw PrebuiltIntegrityError(
        'file has $rows blocks, the manifest says ${m.blockCount}',
      );
    }
    if (m.emptyTextBlocks != null) {
      final emptyRows = Sqflite.firstIntValue(
        await db.rawQuery(
          "SELECT COUNT(*) FROM tafseer_block WHERE TRIM(text) = ''",
        ),
      );
      if (emptyRows != m.emptyTextBlocks) {
        throw PrebuiltIntegrityError(
          'file has $emptyRows empty text blocks, the manifest says '
          '${m.emptyTextBlocks}',
        );
      }
    }
  } catch (_) {
    try {
      await db.close();
    } catch (_) {}
    // A database that fails any manifest/content check must never be left at
    // the active destination where a later launch could mistake it as usable.
    try {
      if (destFile.existsSync()) await destFile.delete();
    } catch (_) {}
    rethrow;
  }
  return PrebuiltOpenResult(db: db, copied: copied, manifest: m);
}
