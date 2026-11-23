import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'duas_pack_file.dart';
import 'quran_installer.dart' show LicenceNotCleared;

/// Where packs are put with adb. This is the app's own folder on shared
/// storage, which the app can read without any extra permission.
const duasImportDirPath =
    '/storage/emulated/0/Android/data/com.noor.noor/files/duas_import';

const _pendingNote =
    'Duas pack installed from a file. Its licence has not been reviewed '
    'by the project owner. Installed for personal testing only. Not cleared '
    'for release.';

/// The pack names a source that already exists and is not a duas source.
/// Without this check a pack could borrow the clearance of another source.
class DuasSourceMismatch implements Exception {
  const DuasSourceMismatch(this.sourceId);
  final String sourceId;
  @override
  String toString() =>
      'Source "$sourceId" already exists and is not a duas source.';
}

class DuasInstallResult {
  const DuasInstallResult(this.file, this.ok, this.message);
  final String file;
  final bool ok;
  final String message;
}

abstract final class DuasPackInstaller {
  /// Installs one pack. Returns true when something was written and false when
  /// the same file was already installed. Everything happens in one
  /// transaction: if the licence check refuses, or anything fails, nothing is
  /// written. Text is stored exactly as the file gave it.
  static Future<bool> install(
    Database db,
    String raw, {
    required bool allowUncleared,
  }) async {
    final pack = parseDuasPack(raw);

    final existing = await db.query(
      'dua_pack',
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
        'category': 'duas',
        'notes': _pendingNote,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);

      final src = await txn.query(
        'content_source',
        columns: ['category'],
        where: 'id = ?',
        whereArgs: [pack.sourceId],
        limit: 1,
      );
      if (src.isEmpty || src.first['category'] != 'duas') {
        throw DuasSourceMismatch(pack.sourceId);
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
      await txn.delete('dua_entry', where: 'pack_id = ?', whereArgs: [pack.id]);
      await txn.delete('dua_pack', where: 'id = ?', whereArgs: [pack.id]);
      await txn.insert('dua_pack', {
        'id': pack.id,
        'content_source_id': pack.sourceId,
        'title': pack.title,
        'publisher': pack.publisher,
        'edition': pack.edition,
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
      for (var i = 0; i < pack.entries.length; i++) {
        final e = pack.entries[i];
        batch.insert('dua_entry', {
          'pack_id': pack.id,
          'entry_id': e.entryId,
          'sort': i,
          'category': e.category,
          'title': e.title,
          'arabic': e.arabic,
          'transliteration': e.transliteration,
          'translations_json': e.translations.isEmpty
              ? null
              : jsonEncode(e.translations),
          'reference': e.reference,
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
      await txn.delete('dua_entry', where: 'pack_id = ?', whereArgs: [packId]);
      await txn.delete('dua_pack', where: 'id = ?', whereArgs: [packId]);
    });
  }

  /// Installs every .json file in [dir]. One bad or refused file never blocks
  /// the others. Returns one result per file.
  static Future<List<DuasInstallResult>> installFolder(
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
    final out = <DuasInstallResult>[];
    for (final f in files) {
      final name = p.basename(f.path);
      try {
        final changed = await install(
          db,
          await f.readAsString(),
          allowUncleared: allowUncleared,
        );
        out.add(
          DuasInstallResult(
            name,
            true,
            changed ? 'Installed.' : 'Already installed, nothing changed.',
          ),
        );
      } on LicenceNotCleared catch (e) {
        out.add(
          DuasInstallResult(
            name,
            false,
            'Not installed: the licence for "${e.sourceId}" is not verified '
            'in the registry. Record your licence review first.',
          ),
        );
      } on DuasSourceMismatch catch (e) {
        out.add(DuasInstallResult(name, false, 'Not installed: $e'));
      } on InvalidDuasPack catch (e) {
        out.add(DuasInstallResult(name, false, 'Not installed: ${e.message}'));
      } catch (e) {
        out.add(DuasInstallResult(name, false, 'Could not install: $e'));
      }
    }
    return out;
  }
}
