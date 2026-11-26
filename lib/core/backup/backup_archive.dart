import 'dart:convert';
import 'dart:typed_data';
import 'dart:io';

import 'package:crypto/crypto.dart';

const noorBackupFormat = 'noor-backup';
const noorBackupVersion = 1;
const noorBackupAppId = 'com.noor.noor';

class NoorBackupException implements Exception {
  const NoorBackupException(this.message);
  final String message;

  @override
  String toString() => message;
}

class NoorBackupPayload {
  const NoorBackupPayload({
    required this.createdAt,
    required this.databases,
    required this.preferences,
    required this.nativePreferences,
    required this.files,
  });

  final DateTime createdAt;
  final Map<String, Uint8List> databases;
  final Map<String, Object?> preferences;
  final Map<String, Object?> nativePreferences;
  final Map<String, Uint8List> files;

  int get databaseCount => databases.length;
  int get fileCount => files.length;
  int get preferenceCount => preferences.length;
}

abstract final class NoorBackupArchive {
  static const int maxEntryBytes = 64 * 1024 * 1024;
  static const int maxTotalBytes = 128 * 1024 * 1024;
  static const int maxExpandedBytes = 256 * 1024 * 1024;
  static const int maxCompressedBytes = 192 * 1024 * 1024;
  static final RegExp _databaseName = RegExp(r'^[A-Za-z0-9_.-]+\.db$');

  static Uint8List encode({
    required Map<String, Uint8List> databases,
    required Map<String, Object?> preferences,
    Map<String, Object?> nativePreferences = const {},
    required Map<String, Uint8List> files,
    DateTime? createdAt,
  }) {
    if (!databases.containsKey('noor.db')) {
      throw const NoorBackupException('The main Noor database is missing.');
    }
    var total = 0;
    Map<String, Object?> encodeEntries(
      Map<String, Uint8List> entries, {
      required bool database,
    }) {
      final out = <String, Object?>{};
      for (final entry in entries.entries) {
        final name = entry.key;
        if (database) {
          if (!_databaseName.hasMatch(name)) {
            throw NoorBackupException('Invalid database filename: $name');
          }
        } else {
          _validateRelativePath(name);
        }
        final bytes = entry.value;
        if (bytes.length > maxEntryBytes) {
          throw NoorBackupException('Backup entry is too large: $name');
        }
        total += bytes.length;
        if (total > maxTotalBytes) {
          throw const NoorBackupException(
            'Backup data exceeds the size limit.',
          );
        }
        out[name] = {
          'bytes': bytes.length,
          'sha256': sha256.convert(bytes).toString(),
          'data': base64Encode(bytes),
        };
      }
      return out;
    }

    final dbEntries = encodeEntries(databases, database: true);
    final fileEntries = encodeEntries(files, database: false);
    final safePreferences = <String, Object?>{};
    for (final entry in preferences.entries) {
      final value = entry.value;
      if (value is String ||
          value is bool ||
          value is int ||
          value is double ||
          (value is List && value.every((v) => v is String))) {
        safePreferences[entry.key] = value is List
            ? List<String>.from(value)
            : value;
      }
    }

    final document = <String, Object?>{
      'format': noorBackupFormat,
      'version': noorBackupVersion,
      'appId': noorBackupAppId,
      'createdAt': (createdAt ?? DateTime.now().toUtc())
          .toUtc()
          .toIso8601String(),
      'databases': dbEntries,
      'preferences': safePreferences,
      'nativePreferences': nativePreferences,
      'files': fileEntries,
    };
    final jsonBytes = utf8.encode(jsonEncode(document));
    final compressed = Uint8List.fromList(gzip.encode(jsonBytes));
    if (compressed.length > maxCompressedBytes) {
      throw const NoorBackupException(
        'Compressed backup exceeds the size limit.',
      );
    }
    return compressed;
  }

  static NoorBackupPayload decode(Uint8List compressed) {
    if (compressed.length > maxCompressedBytes) {
      throw const NoorBackupException('Backup archive exceeds the size limit.');
    }
    final bounded = _BoundedBytesSink(maxExpandedBytes);
    try {
      final decoder = gzip.decoder.startChunkedConversion(bounded);
      decoder.add(compressed);
      decoder.close();
    } catch (_) {
      throw const NoorBackupException(
        'The backup archive is damaged or invalid.',
      );
    }
    final raw = bounded.takeBytes();

    final Map<String, dynamic> doc;
    try {
      final value = jsonDecode(utf8.decode(raw));
      if (value is! Map<String, dynamic>) {
        throw const FormatException();
      }
      doc = value;
    } catch (_) {
      throw const NoorBackupException('The backup manifest is invalid.');
    }

    if (doc['format'] != noorBackupFormat ||
        doc['version'] != noorBackupVersion ||
        doc['appId'] != noorBackupAppId) {
      throw const NoorBackupException('This is not a supported Noor backup.');
    }

    final createdAt = DateTime.tryParse(doc['createdAt']?.toString() ?? '');
    if (createdAt == null) {
      throw const NoorBackupException('The backup date is invalid.');
    }

    var total = 0;
    Map<String, Uint8List> decodeEntries(
      Object? rawEntries, {
      required bool database,
    }) {
      if (rawEntries is! Map<String, dynamic>) {
        throw const NoorBackupException('A backup section is missing.');
      }
      final result = <String, Uint8List>{};
      for (final entry in rawEntries.entries) {
        final name = entry.key;
        if (database) {
          if (!_databaseName.hasMatch(name)) {
            throw NoorBackupException('Invalid database filename: $name');
          }
        } else {
          _validateRelativePath(name);
        }
        final item = entry.value;
        if (item is! Map<String, dynamic> ||
            item['data'] is! String ||
            item['sha256'] is! String ||
            item['bytes'] is! int) {
          throw NoorBackupException('Invalid backup entry: $name');
        }
        final Uint8List bytes;
        try {
          bytes = Uint8List.fromList(base64Decode(item['data'] as String));
        } catch (_) {
          throw NoorBackupException('Invalid encoded data: $name');
        }
        if (bytes.length != item['bytes'] ||
            bytes.length > maxEntryBytes ||
            sha256.convert(bytes).toString() != item['sha256']) {
          throw NoorBackupException('Backup verification failed: $name');
        }
        total += bytes.length;
        if (total > maxTotalBytes) {
          throw const NoorBackupException(
            'Backup data exceeds the size limit.',
          );
        }
        result[name] = bytes;
      }
      return result;
    }

    final databases = decodeEntries(doc['databases'], database: true);
    if (!databases.containsKey('noor.db')) {
      throw const NoorBackupException('The main Noor database is missing.');
    }
    const sqliteHeader = [0x53, 0x51, 0x4c, 0x69, 0x74, 0x65, 0x20, 0x66];
    final mainDb = databases['noor.db']!;
    if (mainDb.length < 16) {
      throw const NoorBackupException('The main Noor database is incomplete.');
    }
    for (var i = 0; i < sqliteHeader.length; i++) {
      if (mainDb[i] != sqliteHeader[i]) {
        throw const NoorBackupException(
          'The main Noor database is not SQLite.',
        );
      }
    }

    final preferencesRaw = doc['preferences'];
    if (preferencesRaw is! Map<String, dynamic>) {
      throw const NoorBackupException('Backup settings are invalid.');
    }
    final preferences = <String, Object?>{};
    for (final entry in preferencesRaw.entries) {
      final v = entry.value;
      if (v is String ||
          v is bool ||
          v is int ||
          v is double ||
          (v is List && v.every((x) => x is String))) {
        preferences[entry.key] = v is List ? List<String>.from(v) : v;
      } else {
        throw NoorBackupException('Unsupported setting value: ${entry.key}');
      }
    }

    final nativeRaw = doc['nativePreferences'];
    if (nativeRaw is! Map<String, dynamic>) {
      throw const NoorBackupException('Native app settings are invalid.');
    }
    final nativePreferences = nativeRaw.cast<String, Object?>();

    final files = decodeEntries(doc['files'], database: false);
    return NoorBackupPayload(
      createdAt: createdAt,
      databases: databases,
      preferences: preferences,
      nativePreferences: nativePreferences,
      files: files,
    );
  }

  static void _validateRelativePath(String value) {
    final parts = value.split('/');
    if (value.isEmpty ||
        value.startsWith('/') ||
        value.contains(r'\') ||
        value.contains(':') ||
        parts.any((part) => part.isEmpty || part == '.' || part == '..') ||
        parts.first == 'noor_restore_safety' ||
        parts.first == 'noor_restore_in_progress.json' ||
        value.contains('\u0000')) {
      throw NoorBackupException('Unsafe backup file path: $value');
    }
  }
}

class _BoundedBytesSink implements Sink<List<int>> {
  _BoundedBytesSink(this.limit);

  final int limit;
  final BytesBuilder _builder = BytesBuilder(copy: false);
  int _length = 0;

  @override
  void add(List<int> chunk) {
    _length += chunk.length;
    if (_length > limit) {
      throw const NoorBackupException(
        'Uncompressed backup exceeds the size limit.',
      );
    }
    _builder.add(chunk);
  }

  Uint8List takeBytes() => _builder.takeBytes();

  @override
  void close() {}
}
