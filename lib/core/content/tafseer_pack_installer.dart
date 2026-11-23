import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'quran_installer.dart' show LicenceNotCleared;
import 'tafseer_pack_file.dart';

/// Where packs are put with adb. This is the app's own folder on shared
/// storage, which the app can read without any extra permission.
const tafseerImportDirPath =
    '/storage/emulated/0/Android/data/com.noor.noor/files/tafseer_import';

const _pendingNote =
    'Tafseer pack installed from a file. Its licence has not been reviewed '
    'by the project owner. Installed for personal testing only. Not cleared '
    'for release.';

/// The pack names a source that already exists and is not a tafseer source.
/// Without this check a pack could borrow the clearance of another source.
class TafseerSourceMismatch implements Exception {
  const TafseerSourceMismatch(this.sourceId);
  final String sourceId;
  @override
  String toString() =>
      'Source "$sourceId" already exists and is not a tafseer source.';
}

class TafseerInstallResult {
  const TafseerInstallResult(this.file, this.ok, this.message);
  final String file;
  final bool ok;
  final String message;
}

abstract final class TafseerPackInstaller {
  /// Installs one pack. Returns true when something was written and false when
  /// the same file was already installed. Everything happens in one
  /// transaction: if the licence check refuses, or anything fails, nothing is
  /// written. Text is stored exactly as the file gave it.
  static Future<bool> install(
    Database db,
    String raw, {
    required bool allowUncleared,
  }) async {
    final pack = parseTafseerPack(raw);

    final existing = await db.query(
      'tafseer_pack',
      columns: ['checksum_sha256'],
      where: 'id = ?',
      whereArgs: [pack.id],
    );
    if (existing.isNotEmpty &&
        existing.first['checksum_sha256'] == pack.checksumSha256) {
      return false;
    }

    await db.transaction((txn) async {
      // INSERT OR IGNORE: a licence decision made later is never overwritten.
      await txn.insert('content_source', {
        'id': pack.sourceId,
        'name': pack.sourceName,
        'url': pack.sourceUrl,
        'category': 'tafseer',
        'notes': _pendingNote,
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

      // Replacing an updated file: remove this pack only.
      await txn.delete(
        'tafseer_entry',
        where: 'pack_id = ?',
        whereArgs: [pack.id],
      );
      await txn.delete('tafseer_pack', where: 'id = ?', whereArgs: [pack.id]);
      await txn.insert('tafseer_pack', {
        'id': pack.id,
        'content_source_id': pack.sourceId,
        'language': pack.language,
        'direction': pack.direction,
        'title': pack.title,
        'author': pack.author,
        'publisher': pack.publisher,
        'edition': pack.edition,
        'text_format': pack.textFormat,
        'source_reference': pack.sourceUrl == null
            ? pack.sourceName
            : '${pack.sourceName} - ${pack.sourceUrl}',
        'checksum_sha256': pack.checksumSha256,
        'installed_on': DateTime.now().toUtc().toIso8601String().substring(
          0,
          10,
        ),
      });
      final batch = txn.batch();
      for (final e in pack.entries) {
        batch.insert('tafseer_entry', {
          'pack_id': pack.id,
          'surah': e.surah,
          'ayah_start': e.ayahStart,
          'ayah_end': e.ayahEnd,
          'body': e.body,
        });
      }
      await batch.commit(noResult: true);
    });
    return true;
  }

  /// Removes one pack and its entries. The registry rows stay, so a licence
  /// decision is never lost.
  static Future<void> remove(Database db, String packId) async {
    await db.transaction((txn) async {
      await txn.delete(
        'tafseer_entry',
        where: 'pack_id = ?',
        whereArgs: [packId],
      );
      await txn.delete('tafseer_pack', where: 'id = ?', whereArgs: [packId]);
    });
  }

  /// Installs every .json file in [dir]. One bad or refused file never blocks
  /// the others. Returns one result per file.
  static Future<List<TafseerInstallResult>> installFolder(
    Database db,
    Directory dir, {
    required bool allowUncleared,
  }) async {
    if (!dir.existsSync()) {
      return const [];
    }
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
      } on InvalidTafseerPack catch (e) {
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
