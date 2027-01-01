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
    if (!await sidecar.exists()) return null;
    try {
      return jsonDecode(await sidecar.readAsString());
    } on FormatException {
      await _deleteIfPresent(sidecar);
      return null;
    } on FileSystemException {
      return null;
    }
  }

  Future<void> write(File audio, Object? payload) async {
    final sidecar = sidecarFor(audio);
    final partial = File('${sidecar.path}.part');
    try {
      await sidecar.parent.create(recursive: true);
      await partial.writeAsString(jsonEncode(payload), flush: true);
      if (await sidecar.exists()) await sidecar.delete();
      await partial.rename(sidecar.path);
    } catch (_) {
      await _deleteIfPresent(partial);
      // A timing cache is optional; never fail an otherwise valid playback.
    }
  }

  Future<void> remove(File audio) async {
    final sidecar = sidecarFor(audio);
    await _deleteIfPresent(sidecar);
    await _deleteIfPresent(File('${sidecar.path}.part'));
  }

  Future<void> _deleteIfPresent(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } on FileSystemException {
      // Best-effort cleanup; playback and audio deletion remain authoritative.
    }
  }
}
