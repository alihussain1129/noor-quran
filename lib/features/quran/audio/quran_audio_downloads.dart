import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

import 'word_timing_cache.dart';

/// App-private storage downloader. Callers resolve an HTTPS URL from the
/// selected source and verify offline-storage permission in the content
/// registry before invoking this class.
class QuranAudioDownloads {
  QuranAudioDownloads({Dio? dio, Directory? storageDirectory})
      : _dio = dio ?? Dio(),
        _storageDirectory = storageDirectory;

  final Dio _dio;
  final Directory? _storageDirectory;

  Future<Directory> audioDirectory() async {
    final configured = _storageDirectory;
    final dir = configured ??
        Directory('${(await getApplicationSupportDirectory()).path}/quran_audio');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Removes only abandoned transfer files older than one day. A backup is
  /// restored when the destination is missing; completed audio is never
  /// automatically deleted.
  Future<int> cleanupStaleTemporaryFiles({
    DateTime? now,
    Duration maxAge = const Duration(hours: 24),
  }) async {
    final dir = await audioDirectory();
    final cutoff = (now ?? DateTime.now()).subtract(maxAge);
    var cleaned = 0;
    await for (final entity in dir.list()) {
      if (entity is! File) continue;
      final path = entity.path;
      final isPartial = path.endsWith('.part');
      final isBackup = path.endsWith('.backup');
      if (!isPartial && !isBackup) continue;
      DateTime modified;
      try {
        modified = await entity.lastModified();
      } catch (_) {
        continue;
      }
      if (modified.isAfter(cutoff)) continue;
      try {
        if (isBackup) {
          final destination = File(path.substring(0, path.length - '.backup'.length));
          if (!await destination.exists()) {
            await entity.rename(destination.path);
          } else {
            await entity.delete();
          }
        } else {
          await entity.delete();
        }
        cleaned++;
      } catch (_) {
        // Keep files that cannot be safely recovered or removed.
      }
    }
    return cleaned;
  }

  Future<File> download({
    required Uri source,
    required String fileName,
    required void Function(int received, int total)? onProgress,
    CancelToken? cancelToken,
  }) async {
    if (source.scheme != 'https') {
      throw ArgumentError('Audio download source must use HTTPS.');
    }
    if (fileName.trim().isEmpty ||
        fileName != fileName.trim() ||
        fileName == '.' ||
        fileName == '..' ||
        fileName.startsWith('.') ||
        fileName.contains('/') ||
        fileName.contains('\\') ||
        fileName.contains('..')) {
      throw ArgumentError('Invalid audio file name.');
    }

    final dir = await audioDirectory();
    await cleanupStaleTemporaryFiles();
    final destination = File('${dir.path}/$fileName');
    final partial = File('${destination.path}.part');
    final backup = File('${destination.path}.backup');

    // Recover a previous file if the app was interrupted between the two
    // same-directory renames used for replacement.
    if (await backup.exists()) {
      if (await destination.exists()) {
        // A stale backup must not make an otherwise valid offline recording
        // appear unavailable. Cleanup is best-effort when the destination is
        // already safely in place.
        try {
          await backup.delete();
        } catch (_) {
          // The next download attempt can retry this cleanup.
        }
      } else {
        await backup.rename(destination.path);
      }
    }

    try {
      await _dio.download(
        source.toString(),
        partial.path,
        cancelToken: cancelToken,
        onReceiveProgress: onProgress,
        options: Options(
          followRedirects: true,
          receiveTimeout: const Duration(minutes: 10),
        ),
      );
      if (!await partial.exists() || await partial.length() == 0) {
        throw StateError('Downloaded audio file is empty.');
      }
      if (!hasSupportedAudioHeader(await partial.openRead(0, 12).fold<List<int>>(
        <int>[],
        (bytes, chunk) => bytes..addAll(chunk),
      ))) {
        throw StateError(
          'The download is not a supported audio file. The previous recording was kept.',
        );
      }

      var preservedExistingFile = false;
      if (await destination.exists()) {
        await destination.rename(backup.path);
        preservedExistingFile = true;
      }
      try {
        await partial.rename(destination.path);
      } catch (_) {
        if (preservedExistingFile && await backup.exists()) {
          await backup.rename(destination.path);
        }
        rethrow;
      }
      // A replacement recording must not inherit timings from the old file.
      await QuranWordTimingCache().remove(destination);
      if (await backup.exists()) {
        // The new recording has already been committed at [destination].
        // Failure to remove the old backup must not report the download as
        // failed when the playable file is safely available.
        try {
          await backup.delete();
        } catch (_) {
          // Leave the backup for a later recovery/cleanup attempt.
        }
      }
      return destination;
    } catch (_) {
      // Cleanup and recovery are best-effort: a secondary filesystem error
      // must not replace the original download error or delete a valid file.
      try {
        if (await partial.exists()) await partial.delete();
      } catch (_) {
        // A later download can replace the stale partial file.
      }
      try {
        if (await backup.exists() && !await destination.exists()) {
          await backup.rename(destination.path);
        }
      } catch (_) {
        // Preserve the original exception for the caller.
      }
      rethrow;
    }
  }

  /// Rejects HTML error pages and other non-audio responses saved with an
  /// audio extension. MP3 streams normally begin with an ID3 tag or an MPEG
  /// audio frame sync word.
  static bool hasMpegAudioHeader(List<int> bytes) {
    if (bytes.length < 3) return false;
    final hasId3 = bytes[0] == 0x49 &&
        bytes[1] == 0x44 &&
        bytes[2] == 0x33;
    final hasMpegFrame = bytes[0] == 0xFF && (bytes[1] & 0xE0) == 0xE0;
    return hasId3 || hasMpegFrame;
  }

  /// Apple podcast enclosures commonly use M4A. Its ISO-BMFF container
  /// advertises an M4A/M4B major brand in the file-type box.
  static bool hasM4aAudioHeader(List<int> bytes) {
    if (bytes.length < 12 ||
        bytes[4] != 0x66 ||
        bytes[5] != 0x74 ||
        bytes[6] != 0x79 ||
        bytes[7] != 0x70) {
      return false;
    }
    final brand = String.fromCharCodes(bytes.sublist(8, 12));
    return brand == 'M4A ' || brand == 'M4B ';
  }

  static bool hasSupportedAudioHeader(List<int> bytes) =>
      hasMpegAudioHeader(bytes) || hasM4aAudioHeader(bytes);

  Future<List<File>> listDownloaded() async {
    await cleanupStaleTemporaryFiles();
    final dir = await audioDirectory();
    final files = <File>[];
    await for (final entity in dir.list()) {
      if (entity is File && (entity.path.toLowerCase().endsWith('.mp3') ||
          entity.path.toLowerCase().endsWith('.m4a'))) {
        files.add(entity);
      }
    }
    files.sort((a, b) => a.path.compareTo(b.path));
    return files;
  }

  Future<void> remove(File file) async {
    final dir = await audioDirectory();
    if (!file.path.startsWith('${dir.path}/')) {
      throw ArgumentError(
        'Refusing to remove a file outside Noor audio storage.',
      );
    }
    await QuranWordTimingCache().remove(file);
    if (await file.exists()) await file.delete();
  }
}
