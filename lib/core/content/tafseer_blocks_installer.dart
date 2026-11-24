import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'quran_installer.dart' show LicenceNotCleared;
import 'tafseer_blocks_pack_file.dart';
import 'tafseer_blocks_writer.dart';
import 'tafseer_pack_installer.dart'
    show TafseerInstallResult, TafseerSourceMismatch;

/// Where blocks packs are put with adb. Separate from the v1 folder, because
/// the v1 installer rejects this format.
const tafseerBlocksImportDirPath =
    '/storage/emulated/0/Android/data/com.noor.noor/files/tafseer_blocks_import';

const _pendingNote =
    'Tafseer blocks pack installed from a file. Its licence has not been '
    'reviewed by the project owner. Installed for personal testing only. Not '
    'cleared for release.';

abstract final class TafseerBlocksInstaller {
  /// Returns true when something was written and false when the same file
  /// (same checksum) was already installed. One transaction: if the licence
  /// check refuses, or anything fails, nothing is written.
  static Future<bool> install(
    Database db,
    String raw, {
    required bool allowUncleared,
  }) async {
    final pack = parseTafseerBlocksPack(raw);

    final sha = pack.rawSha256;
    if (sha != null) {
      final existing = await db.query(
        'tafseer_block_pack',
        columns: ['raw_sha256'],
        where: 'id = ?',
        whereArgs: [pack.id],
      );
      if (existing.isNotEmpty && existing.first['raw_sha256'] == sha) {
        return false;
      }
    }

    await db.transaction((txn) async {
      // INSERT OR IGNORE: a licence decision made later is never overwritten.
      await txn.insert('content_source', {
        'id': pack.sourceId,
        'name': pack.publisher ?? pack.sourceId,
        'url': pack.sourceUrl,
        'category': 'tafseer',
        'notes': pack.licenceNote == null
            ? _pendingNote
            : '$_pendingNote ${pack.licenceNote}',
      }, conflictAlgorithm: ConflictAlgorithm.ignore);

      final src = await txn.query(
        'content_source',
        columns: ['category'],
        where: 'id = ?',
        whereArgs: [pack.sourceId],
        limit: 1,
      );
      if (src.isEmpty || src.first['category'] != 'tafseer') {
        throw TafseerSourceMismatch(pack.sourceId);
      }

      final hasLicence = await txn.query(
        'content_licence',
        columns: ['id'],
        where: 'source_id = ?',
        whereArgs: [pack.sourceId],
        limit: 1,
      );
      if (hasLicence.isEmpty) {
        await txn.insert('content_licence', {
          'id': 'lic_${pack.sourceId}',
          'source_id': pack.sourceId,
          'attribution': pack.attribution,
          'verification_status': 'licence_pending',
          'notes': _pendingNote,
        });
      }

      // Same rule as RegistryEntry.canBundle.
      final lic = await txn.query(
        'content_licence',
        where: 'source_id = ?',
        whereArgs: [pack.sourceId],
        limit: 1,
      );
      final l = lic.isEmpty ? null : lic.first;
      final cleared =
          l != null &&
          l['verification_status'] == 'verified' &&
          l['redistribution_allowed'] == 1 &&
          l['offline_storage_allowed'] == 1;
      if (!cleared && !allowUncleared) {
        throw LicenceNotCleared(pack.sourceId);
      }

      await writeTafseerBlocksPack(txn, pack);
    });
    return true;
  }

  /// Installs every .json file in [dir]. One bad or refused file never blocks
  /// the others.
  static Future<List<TafseerInstallResult>> installFolder(
    Database db,
    Directory dir, {
    required bool allowUncleared,
  }) async {
    if (!dir.existsSync()) return const [];
    final files =
        dir
            .listSync()
            .whereType<File>()
            .where((f) => f.path.toLowerCase().endsWith('.json'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    final out = <TafseerInstallResult>[];
    for (final f in files) {
      final name = p.basename(f.path);
      try {
        final changed = await install(
          db,
          await f.readAsString(),
          allowUncleared: allowUncleared,
        );
        out.add(
          TafseerInstallResult(
            name,
            true,
            changed ? 'Installed.' : 'Already installed, nothing changed.',
          ),
        );
      } on LicenceNotCleared catch (e) {
        out.add(
          TafseerInstallResult(
            name,
            false,
            'Not installed: the licence for "${e.sourceId}" is not verified '
            'in the registry. Record your licence review first.',
          ),
        );
      } on TafseerSourceMismatch catch (e) {
        out.add(TafseerInstallResult(name, false, 'Not installed: $e'));
      } on FormatException catch (e) {
        out.add(
          TafseerInstallResult(name, false, 'Not installed: ${e.message}'),
        );
      } catch (e) {
        out.add(TafseerInstallResult(name, false, 'Could not install: $e'));
      }
    }
    return out;
  }
}
