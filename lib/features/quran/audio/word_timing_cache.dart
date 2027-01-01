import 'dart:convert';
import 'dart:io';

/// Stores timing metadata beside an app-private downloaded recording.
///
/// Timing files never leave Noor's private audio directory. A partial sidecar
/// uses the same stale-transfer cleanup convention as audio downloads.
class QuranWordTimingCache {
  File sidecarFor(File audio) =>
      File('${audio.path}.word-timings.json');

  Future<Object?> read(File audio) async {
    final sidecar = sidecarFor(audio);
    final backup = File('${sidecar.path}.backup');
    if (!await sidecar.exists() && await backup.exists()) {
      try {
        await backup.rename(sidecar.path);
      } on FileSystemException {
        return null;
      }
    }
    if (!await sidecar.exists()) return null;
    try {
      final payload = jsonDecode(await sidecar.readAsString());
      await _deleteIfPresent(backup);
      return payload;
    } on FormatException {
      await _deleteIfPresent(sidecar);
      if (await backup.exists()) {
        try {
          await backup.rename(sidecar.path);
          return jsonDecode(await sidecar.readAsString());
        } on FormatException {
          await _deleteIfPresent(sidecar);
        } on FileSystemException {
          return null;
        }
      }
      return null;
    } on FileSystemException {
      return null;
    }
  }

  Future<bool> write(File audio, Object? payload) async {
    final sidecar = sidecarFor(audio);
    final partial = File('${sidecar.path}.part');
    final backup = File('${sidecar.path}.backup');
    try {
      await sidecar.parent.create(recursive: true);
      await partial.writeAsString(jsonEncode(payload), flush: true);
      if (await backup.exists()) await backup.delete();
      if (await sidecar.exists()) await sidecar.rename(backup.path);
      try {
        await partial.rename(sidecar.path);
      } catch (_) {
        if (!await sidecar.exists() && await backup.exists()) {
          await backup.rename(sidecar.path);
        }
        rethrow;
      }
      await _deleteIfPresent(backup);
      return await sidecar.exists();
    } catch (_) {
      await _deleteIfPresent(partial);
      if (!await sidecar.exists() && await backup.exists()) {
        try {
          await backup.rename(sidecar.path);
        } catch (_) {}
      }
      // A timing cache is optional; never fail an otherwise valid playback.
      return false;
    }
  }

  Future<void> remove(File audio) async {
    final sidecar = sidecarFor(audio);
    await _deleteIfPresent(sidecar);
    await _deleteIfPresent(File('${sidecar.path}.part'));
    await _deleteIfPresent(File('${sidecar.path}.backup'));
  }

  Future<void> _deleteIfPresent(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } on FileSystemException {
      // Best-effort cleanup; playback and audio deletion remain authoritative.
    }
  }
}
