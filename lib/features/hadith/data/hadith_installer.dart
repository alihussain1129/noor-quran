import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Where the owner-confirmed database is placed before building the app.
const hadithBundledAssetPath = 'assets/hadith/hadith.db';

enum HadithInstallOutcome {
  /// A valid database was copied into place just now.
  installed,

  /// A database already exists. It is never replaced.
  alreadyPresent,

  /// The app was built without a bundled database.
  notBundled,

  /// The bundled file failed checks (not confirmed, damaged, too small).
  rejected,
}

class HadithInstallResult {
  const HadithInstallResult(this.outcome, [this.detail]);
  final HadithInstallOutcome outcome;
  final String? detail;
}

typedef AssetLoader = Future<Uint8List?> Function(String assetPath);

Future<Uint8List?> _defaultLoader(String assetPath) async {
  try {
    final data = await rootBundle.load(assetPath);
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  } catch (_) {
    return null; // asset not bundled
  }
}

/// Returns null when the file is acceptable, otherwise the reason.
Future<String?> validateHadithDatabaseFile(
  String path, {
  int minRecords = 6000,
}) async {
  Database? db;
  try {
    db = await openDatabase(path, readOnly: true, singleInstance: false);
    final check = await db.rawQuery('PRAGMA integrity_check');
    if (check.first.values.first != 'ok') return 'integrity check failed';
    final rows = await db.rawQuery('SELECT key, value FROM meta');
    final meta = {for (final r in rows) r['key'] as String: r['value']};
    if (meta['collection'] != 'Sahih al-Bukhari') return 'wrong collection';
    if (meta['termsConfirmed'] != 'true' || meta['kind'] != 'verified') {
      return 'not owner-confirmed';
    }
    final count = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM hadith'),
    );
    if (count == null || count < minRecords) return 'too few records';
    return null;
  } catch (e) {
    return 'unreadable: $e';
  } finally {
    await db?.close();
  }
}

/// Installs the bundled Hadith database on first run, only if none exists.
///
/// The file is written to a temporary name, checked, then renamed into place,
/// so a crash or a bad file never leaves a half-written `hadith.db`.
Future<HadithInstallResult> installBundledHadithIfMissing({
  required String databasesPath,
  String fileName = 'hadith.db',
  AssetLoader loadAsset = _defaultLoader,
  Future<String?> Function(String path) validate = validateHadithDatabaseFile,
}) async {
  final target = File(p.join(databasesPath, fileName));
  final temp = File('${target.path}.installing');

  // Leftovers from an interrupted install are always safe to remove.
  try {
    if (await temp.exists()) await temp.delete();
  } catch (_) {}

  if (await target.exists()) {
    return const HadithInstallResult(HadithInstallOutcome.alreadyPresent);
  }

  final bytes = await loadAsset(hadithBundledAssetPath);
  if (bytes == null || bytes.isEmpty) {
    return const HadithInstallResult(HadithInstallOutcome.notBundled);
  }

  try {
    await Directory(databasesPath).create(recursive: true);
    final sink = temp.openSync(mode: FileMode.write);
    try {
      sink.writeFromSync(bytes);
      sink.flushSync();
    } finally {
      sink.closeSync();
    }
    final problem = await validate(temp.path);
    if (problem != null) {
      await temp.delete();
      return HadithInstallResult(HadithInstallOutcome.rejected, problem);
    }
    // A database may have appeared while we worked; never replace it.
    if (await target.exists()) {
      await temp.delete();
      return const HadithInstallResult(HadithInstallOutcome.alreadyPresent);
    }
    await temp.rename(target.path);
    return const HadithInstallResult(HadithInstallOutcome.installed);
  } catch (e) {
    try {
      if (await temp.exists()) await temp.delete();
    } catch (_) {}
    return HadithInstallResult(HadithInstallOutcome.rejected, '$e');
  }
}
