import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart' as sqflite;

import 'backup_archive.dart';
import 'prebuilt_file_rule.dart';
import '../database/app_migrations.dart';
import '../database/migration.dart';

const _backupChannel = MethodChannel('com.noor.noor/backup');
const _restoreMarkerName = 'noor_restore_in_progress.json';
const _safetyFolderName = 'noor_restore_safety';

class NoorBackupService {
  NoorBackupService._();

  static Future<String> filesDirectory() async {
    final path = await _backupChannel.invokeMethod<String>('getFilesDirectory');
    if (path == null || path.isEmpty) {
      throw const NoorBackupException(
        'Noor could not access its private files directory.',
      );
    }
    return path;
  }

  static Future<void> createAndExport({
    required sqflite.Database database,
    required SharedPreferences preferences,
    required String password,
  }) async {
    final temp = await Directory.systemTemp.createTemp('noor-backup-');
    try {
      final databaseDir = Directory(await sqflite.getDatabasesPath());
      await databaseDir.create(recursive: true);
      await database.rawQuery('PRAGMA wal_checkpoint(FULL)');

      final databaseFiles = <String, Uint8List>{};
      final mainSnapshot = File(p.join(temp.path, 'noor.db'));
      final escapedPath = mainSnapshot.path.replaceAll("'", "''");
      await database.execute("VACUUM INTO '$escapedPath'");
      databaseFiles['noor.db'] = await mainSnapshot.readAsBytes();

      await for (final entity in databaseDir.list(followLinks: false)) {
        if (entity is! File || p.extension(entity.path) != '.db') continue;
        // Prebuilt packs are re-copied and re-verified at app start.
        if (isPrebuiltDbFileName(p.basename(entity.path))) continue;
        final name = p.basename(entity.path);
        if (name == 'noor.db') continue;
        final length = await entity.length();
        if (length > NoorBackupArchive.maxEntryBytes) {
          throw NoorBackupException('Database is too large to back up: $name');
        }
        databaseFiles[name] = await entity.readAsBytes();
      }

      final prefsMap = <String, Object?>{};
      for (final key in preferences.getKeys()) {
        final value = preferences.get(key);
        if (value is String ||
            value is bool ||
            value is int ||
            value is double ||
            (value is List<String>)) {
          prefsMap[key] = value;
        }
      }

      final appFiles = <String, Uint8List>{};
      final filesRoot = Directory(await filesDirectory());
      if (await filesRoot.exists()) {
        await for (final entity in filesRoot.list(
          recursive: true,
          followLinks: false,
        )) {
          if (entity is! File) continue;
          final relative = p.relative(entity.path, from: filesRoot.path);
          final parts = p.split(relative);
          if (parts.contains(_safetyFolderName) ||
              parts.contains(_restoreMarkerName) ||
              parts.any((part) => part.startsWith('.tmp')) ||
              p.basename(relative) == 'auto.lock') {
            continue;
          }
          final length = await entity.length();
          if (length > NoorBackupArchive.maxEntryBytes) {
            throw NoorBackupException(
              'App file is too large to back up: $relative',
            );
          }
          appFiles[p.posix.joinAll(parts)] = await entity.readAsBytes();
        }
      }

      final nativePrefs =
          await _backupChannel.invokeMapMethod<String, dynamic>(
            'getNativePreferences',
          ) ??
          <String, dynamic>{};
      final archive = NoorBackupArchive.encode(
        databases: databaseFiles,
        preferences: prefsMap,
        nativePreferences: nativePrefs,
        files: appFiles,
      );
      final archiveFile = File(p.join(temp.path, 'noor-backup.noorpack'));
      await archiveFile.writeAsBytes(archive, flush: true);

      final saved = await _backupChannel.invokeMethod<bool>(
        'saveEncryptedBackup',
        {
          'sourcePath': archiveFile.path,
          'password': password,
          'suggestedName':
              'Noor-Backup-${DateTime.now().toIso8601String().substring(0, 10)}.noorbackup',
        },
      );
      if (saved != true) {
        throw const NoorBackupException(
          'Backup export was cancelled or could not be saved.',
        );
      }
      await preferences.setString(
        'noor.backup.lastCreated',
        DateTime.now().toUtc().toIso8601String(),
      );
    } finally {
      await temp.delete(recursive: true);
    }
  }

  static Future<NoorBackupPayload?> chooseAndReadBackup({
    required String password,
  }) async {
    final path = await _backupChannel.invokeMethod<String>(
      'openEncryptedBackup',
      {'password': password},
    );
    if (path == null) return null;
    final decrypted = File(path);
    try {
      if (!await decrypted.exists()) {
        throw const NoorBackupException(
          'The decrypted backup file is missing.',
        );
      }
      final bytes = await decrypted.readAsBytes();
      return NoorBackupArchive.decode(Uint8List.fromList(bytes));
    } finally {
      try {
        await decrypted.delete();
      } catch (_) {}
    }
  }

  static Future<void> validatePayload(NoorBackupPayload payload) async {
    for (final name in payload.databases.keys) {
      if (isPrebuiltDbFileName(name)) {
        throw NoorBackupException('Backup contains a reserved database: $name');
      }
    }
    final temp = await Directory.systemTemp.createTemp('noor-validate-');
    try {
      for (final entry in payload.databases.entries) {
        final file = File(p.join(temp.path, entry.key));
        await file.writeAsBytes(entry.value, flush: true);
        sqflite.Database? db;
        try {
          db = await sqflite.databaseFactory.openDatabase(
            file.path,
            options: sqflite.OpenDatabaseOptions(
              readOnly: true,
              singleInstance: false,
            ),
          );
          final integrity = await db.rawQuery('PRAGMA integrity_check');
          if (integrity.isEmpty || integrity.first.values.first != 'ok') {
            throw NoorBackupException(
              'Database integrity check failed: ${entry.key}',
            );
          }
          if (entry.key == 'noor.db') {
            final versionRows = await db.rawQuery('PRAGMA user_version');
            final version = (versionRows.first.values.first as int?) ?? 0;
            if (version > latestVersion(appMigrations)) {
              throw const NoorBackupException(
                'This backup was created by a newer Noor database version.',
              );
            }
            final requiredTables = await db.rawQuery(
              "SELECT name FROM sqlite_master WHERE type = 'table' "
              "AND name IN ('content_source', 'quran_ayah')",
            );
            final tableNames = requiredTables
                .map((row) => row['name'] as String?)
                .whereType<String>()
                .toSet();
            if (!tableNames.containsAll({'content_source', 'quran_ayah'})) {
              throw const NoorBackupException(
                "The main database does not contain Noor's required tables.",
              );
            }
            final foreignKeys = await db.rawQuery('PRAGMA foreign_key_check');
            if (foreignKeys.isNotEmpty) {
              throw const NoorBackupException(
                'The Noor database contains broken references.',
              );
            }
          }
        } finally {
          await db?.close();
        }
      }
    } finally {
      await temp.delete(recursive: true);
    }
  }

  static Future<String> restorePayload({
    required NoorBackupPayload payload,
    required sqflite.Database database,
    required SharedPreferences preferences,
  }) async {
    await validatePayload(payload);

    final dbDir = Directory(await sqflite.getDatabasesPath());
    final filesDir = Directory(await filesDirectory());
    final stamp = DateTime.now().toUtc().toIso8601String().replaceAll(':', '-');
    final safety = Directory(p.join(filesDir.path, _safetyFolderName, stamp));
    final safetyDb = Directory(p.join(safety.path, 'databases'));
    final safetyFiles = Directory(p.join(safety.path, 'app_files'));
    await safetyDb.create(recursive: true);
    await safetyFiles.create(recursive: true);

    // Create a consistent safety copy before closing the live database.
    await database.rawQuery('PRAGMA wal_checkpoint(FULL)');
    final safetyMain = File(p.join(safetyDb.path, 'noor.db'));
    await database.execute(
      "VACUUM INTO '${safetyMain.path.replaceAll("'", "''")}'",
    );

    final oldDatabaseNames = <String>[];
    await for (final entity in dbDir.list(followLinks: false)) {
      if (entity is! File || p.extension(entity.path) != '.db') continue;
      // Prebuilt packs are re-copied and re-verified at app start.
      if (isPrebuiltDbFileName(p.basename(entity.path))) continue;
      final name = p.basename(entity.path);
      oldDatabaseNames.add(name);
      if (name == 'noor.db') continue;
      await entity.copy(p.join(safetyDb.path, name));
    }

    await _copyAppFiles(filesDir, safetyFiles);
    final oldPreferences = _readPreferences(preferences);
    final oldNativePreferences =
        await _backupChannel.invokeMapMethod<String, dynamic>(
          'getNativePreferences',
        ) ??
        <String, dynamic>{};
    await File(p.join(safety.path, 'preferences.json'))
        .writeAsString(jsonEncode(oldPreferences), flush: true);
    await File(p.join(safety.path, 'native_preferences.json'))
        .writeAsString(jsonEncode(oldNativePreferences), flush: true);
    await File(p.join(safety.path, 'manifest.json')).writeAsString(
      jsonEncode({
        'databaseNames': oldDatabaseNames,
        'createdAt': DateTime.now().toUtc().toIso8601String(),
      }),
      flush: true,
    );

    final marker = File(p.join(filesDir.path, _restoreMarkerName));
    await marker.writeAsString(
      jsonEncode({'safetyPath': safety.path}),
      flush: true,
    );

    try {
      await database.close();

      // Remove old databases and SQLite sidecars only after all open handles
      // have been closed. The recovery snapshot contains every old DB file.
      await for (final entity in dbDir.list(followLinks: false)) {
        if (entity is! File) continue;
        final name = p.basename(entity.path);
        // Prebuilt packs are managed by the loader, not by backup or restore.
        if (isPrebuiltDbFileName(name)) continue;
        if (name.endsWith('.db') ||
            name.endsWith('.db-wal') ||
            name.endsWith('.db-shm') ||
            name.endsWith('.restore.tmp')) {
          await entity.delete();
        }
      }
      for (final entry in payload.databases.entries) {
        final staged = File(p.join(dbDir.path, '.${entry.key}.restore.tmp'));
        await staged.writeAsBytes(entry.value, flush: true);
        await staged.rename(p.join(dbDir.path, entry.key));
      }

      await _clearAppFiles(
        filesDir,
        preserve: {p.join(filesDir.path, _safetyFolderName), marker.path},
      );
      for (final entry in payload.files.entries) {
        final target = File(
          p.joinAll([filesDir.path, ...entry.key.split('/')]),
        );
        final resolved = p.normalize(target.path);
        if (!p.isWithin(filesDir.path, resolved)) {
          throw const NoorBackupException('Unsafe app file path in backup.');
        }
        await target.parent.create(recursive: true);
        await target.writeAsBytes(entry.value, flush: true);
      }

      final restoredPreferences = Map<String, Object?>.from(
        payload.preferences,
      );
      if (restoredPreferences.containsKey('wallpaper.auto.root')) {
        restoredPreferences['wallpaper.auto.root'] = p.join(
          filesDir.path,
          'noor_wallpaper',
        );
      }
      await _writePreferences(preferences, restoredPreferences);
      await preferences.setString(
        'noor.backup.lastCreated',
        payload.createdAt.toUtc().toIso8601String(),
      );
      await preferences.setString(
        'noor.backup.lastRestoredAt',
        DateTime.now().toUtc().toIso8601String(),
      );
      await _backupChannel.invokeMethod<void>('setNativePreferences', {
        'preferences': payload.nativePreferences,
      });
      await marker.delete();
      try {
        await pruneRecoverySnapshots(
          Directory(p.join(filesDir.path, _safetyFolderName)),
          keep: 2,
          protectPath: safety.path,
        );
      } catch (_) {
        // Pruning is housekeeping; a failure must never undo a good restore.
      }
      return safety.path;
    } catch (_) {
      await _rollbackFromSafety(
        safetyPath: safety.path,
        databaseDirectory: dbDir.path,
        filesDirectory: filesDir.path,
        preferences: preferences,
        markerPath: marker.path,
      );
      rethrow;
    }
  }

  /// Keeps only the newest [keep] recovery snapshots under [root].
  ///
  /// Snapshot folder names are UTC ISO timestamps, so sorting by name sorts by
  /// age. [protectPath] is never deleted. Returns the number removed.
  static Future<int> pruneRecoverySnapshots(
    Directory root, {
    int keep = 2,
    String? protectPath,
  }) async {
    if (keep < 1 || !await root.exists()) return 0;
    final folders = <Directory>[
      await for (final entity in root.list(followLinks: false))
        if (entity is Directory) entity,
    ]..sort((a, b) => p.basename(a.path).compareTo(p.basename(b.path)));
    var removed = 0;
    final surplus = folders.length - keep;
    for (var i = 0; i < surplus; i++) {
      if (protectPath != null && folders[i].path == protectPath) continue;
      await folders[i].delete(recursive: true);
      removed++;
    }
    return removed;
  }

  /// Removes plaintext temporary archives left behind if Android killed Noor
  /// while a backup was being prepared or decrypted.
  static Future<void> cleanupStaleTemporaryFiles() async {
    if (!Platform.isAndroid) return;
    await _backupChannel.invokeMethod<bool>('cleanupBackupTemps');
  }

  /// Called before opening SQLite during startup. If Android killed Noor in
  /// the middle of a restore, the pre-restore snapshot is put back first.
  static Future<void> recoverInterruptedRestore(
    SharedPreferences preferences,
  ) async {
    if (!Platform.isAndroid) return;
    try {
      final filesDir = await filesDirectory();
      final marker = File(p.join(filesDir, _restoreMarkerName));
      if (!await marker.exists()) return;
      final decoded = jsonDecode(await marker.readAsString());
      if (decoded is! Map || decoded['safetyPath'] is! String) {
        throw const NoorBackupException('Restore recovery marker is invalid.');
      }
      await _rollbackFromSafety(
        safetyPath: decoded['safetyPath'] as String,
        databaseDirectory: await sqflite.getDatabasesPath(),
        filesDirectory: filesDir,
        preferences: preferences,
        markerPath: marker.path,
      );
    } catch (e) {
      // Fail closed: main() logs this and does not erase the marker or safety copy.
      rethrow;
    }
  }

  static Map<String, Object?> _readPreferences(SharedPreferences prefs) {
    final out = <String, Object?>{};
    for (final key in prefs.getKeys()) {
      final value = prefs.get(key);
      if (value is String ||
          value is bool ||
          value is int ||
          value is double ||
          value is List<String>) {
        out[key] = value;
      }
    }
    return out;
  }

  static Future<void> _writePreferences(
    SharedPreferences prefs,
    Map<String, Object?> values,
  ) async {
    await prefs.clear();
    for (final entry in values.entries) {
      final value = entry.value;
      if (value is String) {
        await prefs.setString(entry.key, value);
      } else if (value is bool) {
        await prefs.setBool(entry.key, value);
      } else if (value is int) {
        await prefs.setInt(entry.key, value);
      } else if (value is double) {
        await prefs.setDouble(entry.key, value);
      } else if (value is List<String>) {
        await prefs.setStringList(entry.key, value);
      }
    }
  }

  static Future<void> _copyAppFiles(
    Directory source,
    Directory destination,
  ) async {
    await for (final entity in source.list(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is! File) continue;
      final relative = p.relative(entity.path, from: source.path);
      final parts = p.split(relative);
      if (parts.contains(_safetyFolderName) ||
          parts.contains(_restoreMarkerName) ||
          parts.any((part) => part.startsWith('.tmp')) ||
          p.basename(relative) == 'auto.lock') {
        continue;
      }
      final target = File(p.join(destination.path, relative));
      await target.parent.create(recursive: true);
      await entity.copy(target.path);
    }
  }

  static Future<void> _clearAppFiles(
    Directory root, {
    required Set<String> preserve,
  }) async {
    await for (final entity in root.list(followLinks: false)) {
      if (preserve.contains(entity.path)) continue;
      await entity.delete(recursive: true);
    }
  }

  /// Reject malformed or unsafe database names before rollback touches live data.
  static void validateRecoveryDatabaseNames(List<String> names) {
    final unique = <String>{};
    for (final name in names) {
      if (!RegExp(r'^[A-Za-z0-9_.-]+\.db$').hasMatch(name) ||
          isPrebuiltDbFileName(name) ||
          !unique.add(name)) {
        throw NoorBackupException('Invalid recovery database filename: $name');
      }
    }
    if (!unique.contains('noor.db')) {
      throw const NoorBackupException('Recovery snapshot is missing the main database.');
    }
  }

  static Future<void> _rollbackFromSafety({
    required String safetyPath,
    required String databaseDirectory,
    required String filesDirectory,
    required SharedPreferences preferences,
    required String markerPath,
  }) async {
    final normalizedSafetyPath = p.normalize(safetyPath);
    final safetyRoot = p.normalize(p.join(filesDirectory, _safetyFolderName));
    if (!p.isWithin(safetyRoot, normalizedSafetyPath)) {
      throw const NoorBackupException('The recovery snapshot path is unsafe.');
    }
    final safety = Directory(normalizedSafetyPath);
    final manifestFile = File(p.join(normalizedSafetyPath, 'manifest.json'));
    final prefsFile = File(p.join(normalizedSafetyPath, 'preferences.json'));
    final nativePrefsFile = File(p.join(normalizedSafetyPath, 'native_preferences.json'));
    if (!await safety.exists() ||
        !await manifestFile.exists() ||
        !await prefsFile.exists() ||
        !await nativePrefsFile.exists()) {
      throw const NoorBackupException('The recovery snapshot is incomplete.');
    }
    final manifestValue = jsonDecode(await manifestFile.readAsString());
    if (manifestValue is! Map || manifestValue['databaseNames'] is! List) {
      throw const NoorBackupException('Recovery manifest is invalid.');
    }
    final rawNames = manifestValue['databaseNames'] as List;
    if (rawNames.any((name) => name is! String)) {
      throw const NoorBackupException('Recovery database list is invalid.');
    }
    final oldNames = rawNames.cast<String>();
    validateRecoveryDatabaseNames(oldNames);
    final dbDir = Directory(databaseDirectory);
    await dbDir.create(recursive: true);

    final safetyDb = Directory(p.join(normalizedSafetyPath, 'databases'));
    // Validate every recovery database before deleting anything from the live
    // database directory. A damaged snapshot must never destroy the only copy.
    final recoveryDatabases = <String, File>{};
    for (final name in oldNames) {
      final source = File(p.join(safetyDb.path, name));
      if (!await source.exists()) {
        throw NoorBackupException('Recovery database is missing: $name');
      }
      recoveryDatabases[name] = source;
    }

    await for (final entity in dbDir.list(followLinks: false)) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      if (isPrebuiltDbFileName(name)) continue;
      if (name.endsWith('.db') ||
          name.endsWith('.db-wal') ||
          name.endsWith('.db-shm') ||
          name.endsWith('.restore.tmp')) {
        await entity.delete();
      }
    }
    for (final entry in recoveryDatabases.entries) {
      await entry.value.copy(p.join(dbDir.path, entry.key));
    }

    final filesRoot = Directory(filesDirectory);
    final safetyFiles = Directory(p.join(safetyPath, 'app_files'));
    await _clearAppFiles(
      filesRoot,
      preserve: {p.join(filesDirectory, _safetyFolderName), markerPath},
    );
    if (await safetyFiles.exists()) {
      await for (final entity in safetyFiles.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is! File) continue;
        final relative = p.relative(entity.path, from: safetyFiles.path);
        final target = File(p.join(filesRoot.path, relative));
        await target.parent.create(recursive: true);
        await entity.copy(target.path);
      }
    }

    final rawPrefs = jsonDecode(await prefsFile.readAsString());
    if (rawPrefs is! Map<String, dynamic>) {
      throw const NoorBackupException('Recovery settings are invalid.');
    }
    await _writePreferences(preferences, rawPrefs.cast<String, Object?>());
    final rawNativePrefs = jsonDecode(await nativePrefsFile.readAsString());
    if (rawNativePrefs is! Map<String, dynamic>) {
      throw const NoorBackupException('Recovery native settings are invalid.');
    }
    await _backupChannel.invokeMethod<void>('setNativePreferences', {
      'preferences': rawNativePrefs,
    });
    final marker = File(markerPath);
    if (await marker.exists()) await marker.delete();
  }
}
).hasMatch(name) ||
          isPrebuiltDbFileName(name) ||
          !unique.add(name)) {
        throw NoorBackupException('Invalid recovery database filename: $name');
      }
    }
    if (!unique.contains('noor.db')) {
      throw const NoorBackupException('Recovery snapshot is missing the main database.');
    }
  }

  static Future<void> _rollbackFromSafety({
    required String safetyPath,
    required String databaseDirectory,
    required String filesDirectory,
    required SharedPreferences preferences,
    required String markerPath,
  }) async {
    final normalizedSafetyPath = p.normalize(safetyPath);
    final safetyRoot = p.normalize(p.join(filesDirectory, _safetyFolderName));
    if (!p.isWithin(safetyRoot, normalizedSafetyPath)) {
      throw const NoorBackupException('The recovery snapshot path is unsafe.');
    }
    final safety = Directory(normalizedSafetyPath);
    final manifestFile = File(p.join(normalizedSafetyPath, 'manifest.json'));
    final prefsFile = File(p.join(normalizedSafetyPath, 'preferences.json'));
    final nativePrefsFile = File(p.join(normalizedSafetyPath, 'native_preferences.json'));
    if (!await safety.exists() ||
        !await manifestFile.exists() ||
        !await prefsFile.exists() ||
        !await nativePrefsFile.exists()) {
      throw const NoorBackupException('The recovery snapshot is incomplete.');
    }
    final manifestValue = jsonDecode(await manifestFile.readAsString());
    if (manifestValue is! Map || manifestValue['databaseNames'] is! List) {
      throw const NoorBackupException('Recovery manifest is invalid.');
    }
    final rawNames = manifestValue['databaseNames'] as List;
    if (rawNames.any((name) => name is! String)) {
      throw const NoorBackupException('Recovery database list is invalid.');
    }
    final oldNames = rawNames.cast<String>();
    validateRecoveryDatabaseNames(oldNames);
    final dbDir = Directory(databaseDirectory);
    await dbDir.create(recursive: true);

    final safetyDb = Directory(p.join(normalizedSafetyPath, 'databases'));
    // Validate every recovery database before deleting anything from the live
    // database directory. A damaged snapshot must never destroy the only copy.
    final recoveryDatabases = <String, File>{};
    for (final name in oldNames) {
      final source = File(p.join(safetyDb.path, name));
      if (!await source.exists()) {
        throw NoorBackupException('Recovery database is missing: $name');
      }
      recoveryDatabases[name] = source;
    }

    await for (final entity in dbDir.list(followLinks: false)) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      if (isPrebuiltDbFileName(name)) continue;
      if (name.endsWith('.db') ||
          name.endsWith('.db-wal') ||
          name.endsWith('.db-shm') ||
          name.endsWith('.restore.tmp')) {
        await entity.delete();
      }
    }
    for (final entry in recoveryDatabases.entries) {
      await entry.value.copy(p.join(dbDir.path, entry.key));
    }

    final filesRoot = Directory(filesDirectory);
    final safetyFiles = Directory(p.join(safetyPath, 'app_files'));
    await _clearAppFiles(
      filesRoot,
      preserve: {p.join(filesDirectory, _safetyFolderName), markerPath},
    );
    if (await safetyFiles.exists()) {
      await for (final entity in safetyFiles.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is! File) continue;
        final relative = p.relative(entity.path, from: safetyFiles.path);
        final target = File(p.join(filesRoot.path, relative));
        await target.parent.create(recursive: true);
        await entity.copy(target.path);
      }
    }

    final rawPrefs = jsonDecode(await prefsFile.readAsString());
    if (rawPrefs is! Map<String, dynamic>) {
      throw const NoorBackupException('Recovery settings are invalid.');
    }
    await _writePreferences(preferences, rawPrefs.cast<String, Object?>());
    final rawNativePrefs = jsonDecode(await nativePrefsFile.readAsString());
    if (rawNativePrefs is! Map<String, dynamic>) {
      throw const NoorBackupException('Recovery native settings are invalid.');
    }
    await _backupChannel.invokeMethod<void>('setNativePreferences', {
      'preferences': rawNativePrefs,
    });
    final marker = File(markerPath);
    if (await marker.exists()) await marker.delete();
  }
}
).hasMatch(name) ||
          isPrebuiltDbFileName(name) ||
          !unique.add(name)) {
        throw NoorBackupException('Invalid recovery database filename: $name');
      }
    }
    if (!unique.contains('noor.db')) {
      throw const NoorBackupException('Recovery snapshot is missing the main database.');
    }
  }

  static Future<void> _rollbackFromSafety({
    required String safetyPath,
    required String databaseDirectory,
    required String filesDirectory,
    required SharedPreferences preferences,
    required String markerPath,
  }) async {
    final normalizedSafetyPath = p.normalize(safetyPath);
    final safetyRoot = p.normalize(p.join(filesDirectory, _safetyFolderName));
    if (!p.isWithin(safetyRoot, normalizedSafetyPath)) {
      throw const NoorBackupException('The recovery snapshot path is unsafe.');
    }
    final safety = Directory(normalizedSafetyPath);
    final manifestFile = File(p.join(normalizedSafetyPath, 'manifest.json'));
    final prefsFile = File(p.join(normalizedSafetyPath, 'preferences.json'));
    final nativePrefsFile = File(p.join(normalizedSafetyPath, 'native_preferences.json'));
    if (!await safety.exists() ||
        !await manifestFile.exists() ||
        !await prefsFile.exists() ||
        !await nativePrefsFile.exists()) {
      throw const NoorBackupException('The recovery snapshot is incomplete.');
    }
    final manifestValue = jsonDecode(await manifestFile.readAsString());
    if (manifestValue is! Map || manifestValue['databaseNames'] is! List) {
      throw const NoorBackupException('Recovery manifest is invalid.');
    }
    final rawNames = manifestValue['databaseNames'] as List;
    if (rawNames.any((name) => name is! String)) {
      throw const NoorBackupException('Recovery database list is invalid.');
    }
    final oldNames = rawNames.cast<String>();
    validateRecoveryDatabaseNames(oldNames);
    final dbDir = Directory(databaseDirectory);
    await dbDir.create(recursive: true);

    final safetyDb = Directory(p.join(normalizedSafetyPath, 'databases'));
    // Validate every recovery database before deleting anything from the live
    // database directory. A damaged snapshot must never destroy the only copy.
    final recoveryDatabases = <String, File>{};
    for (final name in oldNames) {
      final source = File(p.join(safetyDb.path, name));
      if (!await source.exists()) {
        throw NoorBackupException('Recovery database is missing: $name');
      }
      recoveryDatabases[name] = source;
    }

    await for (final entity in dbDir.list(followLinks: false)) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      if (isPrebuiltDbFileName(name)) continue;
      if (name.endsWith('.db') ||
          name.endsWith('.db-wal') ||
          name.endsWith('.db-shm') ||
          name.endsWith('.restore.tmp')) {
        await entity.delete();
      }
    }
    for (final entry in recoveryDatabases.entries) {
      await entry.value.copy(p.join(dbDir.path, entry.key));
    }

    final filesRoot = Directory(filesDirectory);
    final safetyFiles = Directory(p.join(safetyPath, 'app_files'));
    await _clearAppFiles(
      filesRoot,
      preserve: {p.join(filesDirectory, _safetyFolderName), markerPath},
    );
    if (await safetyFiles.exists()) {
      await for (final entity in safetyFiles.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is! File) continue;
        final relative = p.relative(entity.path, from: safetyFiles.path);
        final target = File(p.join(filesRoot.path, relative));
        await target.parent.create(recursive: true);
        await entity.copy(target.path);
      }
    }

    final rawPrefs = jsonDecode(await prefsFile.readAsString());
    if (rawPrefs is! Map<String, dynamic>) {
      throw const NoorBackupException('Recovery settings are invalid.');
    }
    await _writePreferences(preferences, rawPrefs.cast<String, Object?>());
    final rawNativePrefs = jsonDecode(await nativePrefsFile.readAsString());
    if (rawNativePrefs is! Map<String, dynamic>) {
      throw const NoorBackupException('Recovery native settings are invalid.');
    }
    await _backupChannel.invokeMethod<void>('setNativePreferences', {
      'preferences': rawNativePrefs,
    });
    final marker = File(markerPath);
    if (await marker.exists()) await marker.delete();
  }
}
).hasMatch(name) ||
          isPrebuiltDbFileName(name) ||
          !unique.add(name)) {
        throw NoorBackupException('Invalid recovery database filename: $name');
      }
    }
    if (!unique.contains('noor.db')) {
      throw const NoorBackupException('Recovery snapshot is missing the main database.');
    }
  }

  static Future<void> _rollbackFromSafety({
    required String safetyPath,
    required String databaseDirectory,
    required String filesDirectory,
    required SharedPreferences preferences,
    required String markerPath,
  }) async {
    final normalizedSafetyPath = p.normalize(safetyPath);
    final safetyRoot = p.normalize(p.join(filesDirectory, _safetyFolderName));
    if (!p.isWithin(safetyRoot, normalizedSafetyPath)) {
      throw const NoorBackupException('The recovery snapshot path is unsafe.');
    }
    final safety = Directory(normalizedSafetyPath);
    final manifestFile = File(p.join(normalizedSafetyPath, 'manifest.json'));
    final prefsFile = File(p.join(normalizedSafetyPath, 'preferences.json'));
    final nativePrefsFile = File(p.join(normalizedSafetyPath, 'native_preferences.json'));
    if (!await safety.exists() ||
        !await manifestFile.exists() ||
        !await prefsFile.exists() ||
        !await nativePrefsFile.exists()) {
      throw const NoorBackupException('The recovery snapshot is incomplete.');
    }
    final manifestValue = jsonDecode(await manifestFile.readAsString());
    if (manifestValue is! Map || manifestValue['databaseNames'] is! List) {
      throw const NoorBackupException('Recovery manifest is invalid.');
    }
    final rawNames = manifestValue['databaseNames'] as List;
    if (rawNames.any((name) => name is! String)) {
      throw const NoorBackupException('Recovery database list is invalid.');
    }
    final oldNames = rawNames.cast<String>();
    validateRecoveryDatabaseNames(oldNames);
    final dbDir = Directory(databaseDirectory);
    await dbDir.create(recursive: true);

    final safetyDb = Directory(p.join(normalizedSafetyPath, 'databases'));
    // Validate every recovery database before deleting anything from the live
    // database directory. A damaged snapshot must never destroy the only copy.
    final recoveryDatabases = <String, File>{};
    for (final name in oldNames) {
      final source = File(p.join(safetyDb.path, name));
      if (!await source.exists()) {
        throw NoorBackupException('Recovery database is missing: $name');
      }
      recoveryDatabases[name] = source;
    }

    await for (final entity in dbDir.list(followLinks: false)) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      if (isPrebuiltDbFileName(name)) continue;
      if (name.endsWith('.db') ||
          name.endsWith('.db-wal') ||
          name.endsWith('.db-shm') ||
          name.endsWith('.restore.tmp')) {
        await entity.delete();
      }
    }
    for (final entry in recoveryDatabases.entries) {
      await entry.value.copy(p.join(dbDir.path, entry.key));
    }

    final filesRoot = Directory(filesDirectory);
    final safetyFiles = Directory(p.join(safetyPath, 'app_files'));
    await _clearAppFiles(
      filesRoot,
      preserve: {p.join(filesDirectory, _safetyFolderName), markerPath},
    );
    if (await safetyFiles.exists()) {
      await for (final entity in safetyFiles.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is! File) continue;
        final relative = p.relative(entity.path, from: safetyFiles.path);
        final target = File(p.join(filesRoot.path, relative));
        await target.parent.create(recursive: true);
        await entity.copy(target.path);
      }
    }

    final rawPrefs = jsonDecode(await prefsFile.readAsString());
    if (rawPrefs is! Map<String, dynamic>) {
      throw const NoorBackupException('Recovery settings are invalid.');
    }
    await _writePreferences(preferences, rawPrefs.cast<String, Object?>());
    final rawNativePrefs = jsonDecode(await nativePrefsFile.readAsString());
    if (rawNativePrefs is! Map<String, dynamic>) {
      throw const NoorBackupException('Recovery native settings are invalid.');
    }
    await _backupChannel.invokeMethod<void>('setNativePreferences', {
      'preferences': rawNativePrefs,
    });
    final marker = File(markerPath);
    if (await marker.exists()) await marker.delete();
  }
}
