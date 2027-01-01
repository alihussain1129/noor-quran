import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/quran/audio/word_timing_cache.dart';

void main() {
  late Directory root;
  late File audio;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('noor-word-timing-cache-');
    audio = File('${root.path}/surah.mp3');
    await audio.writeAsBytes([0x49, 0x44, 0x33, 1, 2, 3]);
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  test('persists timing JSON beside the private audio file', () async {
    final cache = QuranWordTimingCache();
    final payload = {
      'surah': 1,
      'words': [
        [1, 1, 120, 450, 1],
      ],
    };

    expect(await cache.write(audio, payload), isTrue);

    expect(await cache.read(audio), payload);
    expect(await cache.sidecarFor(audio).exists(), isTrue);
  });

  test('recovers the last complete cache after an interrupted replacement', () async {
    final cache = QuranWordTimingCache();
    final backup = File('${cache.sidecarFor(audio).path}.backup');
    await backup.writeAsString('{"surah":1,"words":[]}');

    expect(await cache.read(audio), {'surah': 1, 'words': []});
    expect(await cache.sidecarFor(audio).exists(), isTrue);
    expect(await backup.exists(), isFalse);
  });

  test('removes malformed cached JSON and reports a cache miss', () async {
    final cache = QuranWordTimingCache();
    await cache.sidecarFor(audio).writeAsString('{broken');

    expect(await cache.read(audio), isNull);
    expect(await cache.sidecarFor(audio).exists(), isFalse);
  });

  test('removes cached timing and interrupted sidecar transfer with audio', () async {
    final cache = QuranWordTimingCache();
    await cache.write(audio, {'surah': 1});
    final partial = File('${cache.sidecarFor(audio).path}.part');
    await partial.writeAsString('partial');

    await cache.remove(audio);

    expect(await cache.sidecarFor(audio).exists(), isFalse);
    expect(await partial.exists(), isFalse);
  });
}
