import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/quran/audio/word_timing_cache.dart';

void main() {
  late Directory directory;
  late File audio;
  late QuranWordTimingCache cache;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('noor-word-cache-');
    audio = File('${directory.path}/episode.mp3');
    await audio.writeAsBytes([1, 2, 3, 4]);
    cache = QuranWordTimingCache();
  });

  tearDown(() async {
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  });

  test('persists and reads timing JSON beside its exact audio file', () async {
    final payload = {
      'surah': 1,
      'audio': {'sha256': List.filled(64, 'a').join()},
      'words': [
        {'ayah': '1:1', 'position': 1, 'start': 0, 'end': 1},
      ],
    };

    expect(await cache.write(audio, payload), isTrue);
    expect(await cache.read(audio), equals(payload));
    expect(await cache.sidecarFor(audio).exists(), isTrue);
  });

  test('returns null and removes a malformed sidecar', () async {
    final sidecar = cache.sidecarFor(audio);
    await sidecar.writeAsString('{not valid json');

    expect(await cache.read(audio), isNull);
    expect(await sidecar.exists(), isFalse);
  });

  test('restores a valid backup when the primary sidecar is missing', () async {
    final backup = File('${cache.sidecarFor(audio).path}.backup');
    final payload = {'surah': 1, 'words': <Object>[]};
    await backup.writeAsString('{"surah":1,"words":[]}');

    expect(await cache.read(audio), equals(payload));
    expect(await cache.sidecarFor(audio).exists(), isTrue);
    expect(await backup.exists(), isFalse);
  });

  test('remove deletes primary, partial, and backup sidecars', () async {
    final sidecar = cache.sidecarFor(audio);
    await sidecar.writeAsString('{}');
    await File('${sidecar.path}.part').writeAsString('{}');
    await File('${sidecar.path}.backup').writeAsString('{}');

    await cache.remove(audio);

    expect(await sidecar.exists(), isFalse);
    expect(await File('${sidecar.path}.part').exists(), isFalse);
    expect(await File('${sidecar.path}.backup').exists(), isFalse);
  });
}
