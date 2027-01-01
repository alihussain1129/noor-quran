import 'dart:io';

import 'package:crypto/crypto.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/quran/audio/word_timing_cache.dart';
import 'package:noor/features/quran/audio/word_timeline.dart';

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

  test('cached timings can be verified against the offline audio file', () async {
    final cache = QuranWordTimingCache();
    final digest = sha256.convert(await audio.readAsBytes()).toString();
    final words = [
      for (var ayah = 1; ayah <= 7; ayah++)
        {
          'ayah': '1:$ayah',
          'position': 1,
          'start': ayah.toDouble(),
          'end': ayah + 0.5,
        },
    ];
    final payload = {
      'surah': 1,
      'audio': {
        'url': 'https://cdn.mp3quran.net/audio/muhammad-luhaidan/r1/001.mp3',
        'sha256': digest,
        'duration': 20,
      },
      'words': words,
    };

    expect(await cache.write(audio, payload), isTrue);
    final timeline = WordTimeline.tryParse(
      await cache.read(audio),
      expectedSurah: 1,
    );
    expect(
      timeline?.matchesRecording(
        expectedAudioSha256: digest,
        expectedDurationMs: 20000,
        expectedAyahCount: 7,
      ),
      isTrue,
    );
  });

  test('falls back to the previous complete cache if the current one is corrupt', () async {
    final cache = QuranWordTimingCache();
    final sidecar = cache.sidecarFor(audio);
    await sidecar.writeAsString('{broken');
    await File('${sidecar.path}.backup').writeAsString('{"surah":2}');

    expect(await cache.read(audio), {'surah': 2});
    expect(await sidecar.exists(), isTrue);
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
