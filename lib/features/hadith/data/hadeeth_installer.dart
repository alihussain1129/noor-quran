import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../../core/content/quran_installer.dart' show LicenceNotCleared;
import '../../../core/content/tafseer_pack_installer.dart'
    show TafseerInstallResult;
import 'hadeeth_store.dart';

const hadeethSourceId = 'hadeethenc';
const hadeethImportFileName = 'hadeethenc.db';

/// Where the database is put with adb (the app's own folder on shared storage).
const hadeethImportDirPath =
    '/storage/emulated/0/Android/data/com.noor.noor/files/hadeethenc_import';

const _pendingNote =
    'HadeethEnc database installed from a file. Its licence has not been '
    'reviewed by the project owner. Installed for personal testing only. Not '
    'cleared for release.';

class HadeethSourceMismatch implements Exception {
  const HadeethSourceMismatch(this.sourceId);
  final String sourceId;
  @override
  String toString() =>
      'Source "$sourceId" already exists and is not a hadith source.';
}

class HadeethInvalidFile implements Exception {
  const HadeethInvalidFile(this.message);
  final String message;
  @override
  String toString() => message;
}

abstract final class HadeethInstaller {
  /// True when the registry clears the source (same rule as
  /// RegistryEntry.canBundle), or when [allowUncleared] is set and the source
  /// was installed through this installer. False when never installed.
  static Future<bool> isCleared(
    Database db, {
    required bool allowUncleared,
  }) async {
    final r = await db.query(
      'content_licence',
      where: 'source_id = ?',
      whereArgs: [hadeethSourceId],
      limit: 1,
    );
    if (r.isEmpty) return false;
    final l = r.first;
    final cleared =
        l['verification_status'] == 'verified' &&
        l['redistribution_allowed'] == 1 &&
        l['offline_storage_allowed'] == 1;
    return cleared || allowUncleared;
  }

  /// Returns true when something was installed, false when the same build is
  /// already installed. The registry check runs first in one transaction: if
  /// it refuses, nothing is written and no file is copied.
  static Future<bool> install(
    Database db,
    String sourcePath,
    String destPath, {
    required bool allowUncleared,
    DatabaseFactory? factory,
  }) async {
    final f = factory ?? databaseFactory;
    final incoming = await HadeethStore.open(sourcePath, factory: f);
    if (incoming == null) {
      throw const HadeethInvalidFile(
        'Not a HadeethEnc database of the supported version.',
      );
    }
    final meta = Map<String, String>.of(incoming.meta);
    await incoming.close();

    final installed = await HadeethStore.open(destPath, factory: f);
    if (installed != null) {
      final sha = meta['rawSha256'] ?? '';
      final same =
          sha.isNotEmpty &&
          installed.rawSha256 == sha &&
          installed.builtAtUtc == (meta['builtAtUtc'] ?? '');
      await installed.close();
      if (same) return false;
    }

    await db.transaction((txn) async {
      await txn.insert('content_source', {
        'id': hadeethSourceId,
        'name': meta['source'] ?? 'HadeethEnc',
        'url': meta['sourceUrl'],
        'category': 'hadith',
        'notes': '$_pendingNote ${meta['terms'] ?? ''}'.trim(),
      }, conflictAlgorithm: ConflictAlgorithm.ignore);

      final src = await txn.query(
        'content_source',
        columns: ['category'],
        where: 'id = ?',
        whereArgs: [hadeethSourceId],
        limit: 1,
      );
      if (src.isEmpty || src.first['category'] != 'hadith') {
        throw const HadeethSourceMismatch(hadeethSourceId);
      }

      final has = await txn.query(
        'content_licence',
        columns: ['id'],
        where: 'source_id = ?',
        whereArgs: [hadeethSourceId],
        limit: 1,
      );
      if (has.isEmpty) {
        await txn.insert('content_licence', {
          'id': 'lic_$hadeethSourceId',
          'source_id': hadeethSourceId,
          'attribution': meta['source'],
          'verification_status': 'licence_pending',
          'notes': _pendingNote,
        });
      }

      final lic = await txn.query(
        'content_licence',
        where: 'source_id = ?',
        whereArgs: [hadeethSourceId],
        limit: 1,
      );
      final l = lic.isEmpty ? null : lic.first;
      final cleared =
          l != null &&
          l['verification_status'] == 'verified' &&
          l['redistribution_allowed'] == 1 &&
          l['offline_storage_allowed'] == 1;
      if (!cleared && !allowUncleared) {
        throw const LicenceNotCleared(hadeethSourceId);
      }
    });

    await Directory(p.dirname(destPath)).create(recursive: true);
    final tmp = '$destPath.tmp';
    await File(sourcePath).copy(tmp);
    final check = await HadeethStore.open(tmp, factory: f);
    if (check == null) {
      await File(tmp).delete();
      throw const HadeethInvalidFile('The copied file did not verify.');
    }
    await check.close();
    await File(tmp).rename(destPath);
    return true;
  }

  static Future<List<TafseerInstallResult>> installFromFolder(
    Database db,
    Directory dir,
    String destPath, {
    required bool allowUncleared,
    DatabaseFactory? factory,
  }) async {
    final file = File(p.join(dir.path, hadeethImportFileName));
    if (!file.existsSync()) {
      return const [
        TafseerInstallResult(
          hadeethImportFileName,
          false,
          'Not found in the import folder. Push it with adb first.',
        ),
      ];
    }
    const name = hadeethImportFileName;
    try {
      final changed = await install(
        db,
        file.path,
        destPath,
        allowUncleared: allowUncleared,
        factory: factory,
      );
      return [
        TafseerInstallResult(
          name,
          true,
          changed ? 'Installed.' : 'Already installed, nothing changed.',
        ),
      ];
    } on LicenceNotCleared catch (e) {
      return [
        TafseerInstallResult(
          name,
          false,
          'Not installed: the licence for "${e.sourceId}" is not verified in '
          'the registry. Record your licence review first.',
        ),
      ];
    } on HadeethSourceMismatch catch (e) {
      return [TafseerInstallResult(name, false, 'Not installed: $e')];
    } on HadeethInvalidFile catch (e) {
      return [TafseerInstallResult(name, false, 'Not installed: $e')];
    } catch (e) {
      return [TafseerInstallResult(name, false, 'Could not install: $e')];
    }
  }
}
