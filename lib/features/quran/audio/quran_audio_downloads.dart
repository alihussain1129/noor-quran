import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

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
    final destination = File('${dir.path}/$fileName');
    final partial = File('${destination.path}.part');
    final backup = File('${destination.path}.backup');

    // Recover a previous file if the app was interrupted between the two
    // same-directory renames used for replacement.
    if (await backup.exists()) {
      if (await destination.exists()) {
        await backup.delete();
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
      if (await backup.exists()) await backup.delete();
      return destination;
    } catch (_) {
      if (await partial.exists()) await partial.delete();
      if (await backup.exists() && !await destination.exists()) {
        await backup.rename(destination.path);
      }
      rethrow;
    }
  }

  Future<List<File>> listDownloaded() async {
    final dir = await audioDirectory();
    final files = <File>[];
    await for (final entity in dir.list()) {
      if (entity is File &&
          !entity.path.endsWith('.part') &&
          !entity.path.endsWith('.backup')) {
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
    if (await file.exists()) await file.delete();
  }
}
