import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:noor/features/quran/audio/ayah_timeline.dart';
import 'package:noor/features/quran/audio/luhaidan_jamaat_repository.dart';
import 'package:noor/features/quran/audio/luhaidan_taraweeh_alignment.dart';

LuhaidanJamaatEpisode _episode() => LuhaidanJamaatEpisode(
  id: 'episode-isra-19-23',
  title: 'Surah Al-Isra (19-23)',
  audioUrl: Uri.parse('https://media.example.org/isra.mp3'),
  surahNumber: 17,
  startAyah: 19,
  endAyah: 23,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('saves and reloads exact per-episode Ayah boundaries', () async {
    final prefs = await SharedPreferences.getInstance();
    final store = LuhaidanTaraweehAlignmentStore(preferences: prefs);
    final spans = [
      for (var ayah = 19; ayah <= 23; ayah++)
        AyahSpan(ayah, (ayah - 19) * 1800, (ayah - 18) * 1800),
    ];
    await store.save(_episode(), spans: spans, durationMs: 10000);
    final loaded = await store.load(_episode(), actualDurationMs: 10000);
    expect(loaded, isNotNull);
    expect(loaded!.spans.map((span) => span.ayah), [19, 20, 21, 22, 23]);
    expect(loaded.ayahAt(3600), 21);
    // A missing/rounded RSS duration must not invalidate the exact episode URL.
    expect(await store.load(_episode()), isNotNull);
  });

  test('reuses an exact saved calibration when decoded duration is unavailable', () async {
    final prefs = await SharedPreferences.getInstance();
    final store = LuhaidanTaraweehAlignmentStore(preferences: prefs);
    final spans = [
      for (var ayah = 19; ayah <= 23; ayah++)
        AyahSpan(ayah, (ayah - 19) * 1800, (ayah - 18) * 1800),
    ];
    await store.save(_episode(), spans: spans, durationMs: 10000);

    final loaded = await store.loadForPlayback(
      _episode(),
      actualDuration: () async => null,
    );

    expect(loaded, isNotNull);
    expect(loaded!.ayahAt(3600), 21);
  });

  test('ignores a zero decoded duration and reuses the exact saved calibration', () async {
    final prefs = await SharedPreferences.getInstance();
    final store = LuhaidanTaraweehAlignmentStore(preferences: prefs);
    final spans = [
      for (var ayah = 19; ayah <= 23; ayah++)
        AyahSpan(ayah, (ayah - 19) * 1800, (ayah - 18) * 1800),
    ];
    await store.save(_episode(), spans: spans, durationMs: 10000);

    final loaded = await store.loadForPlayback(
      _episode(),
      actualDuration: () async => 0,
    );

    expect(loaded, isNotNull);
    expect(loaded!.ayahAt(3600), 21);
  });

  test('keeps a calibration with unknown duration when a later duration appears', () async {
    final prefs = await SharedPreferences.getInstance();
    final store = LuhaidanTaraweehAlignmentStore(preferences: prefs);
    final spans = [
      for (var ayah = 19; ayah <= 23; ayah++)
        AyahSpan(ayah, (ayah - 19) * 1800, (ayah - 18) * 1800),
    ];
    await store.save(_episode(), spans: spans, durationMs: null);

    final loaded = await store.loadForPlayback(
      _episode(),
      actualDuration: () async => 16000,
    );

    expect(loaded, isNotNull);
    expect(loaded!.ayahAt(3600), 21);
  });

  test('rejects a saved calibration when the decoded duration changes', () async {
    final prefs = await SharedPreferences.getInstance();
    final store = LuhaidanTaraweehAlignmentStore(preferences: prefs);
    final spans = [
      for (var ayah = 19; ayah <= 23; ayah++)
        AyahSpan(ayah, (ayah - 19) * 1800, (ayah - 18) * 1800),
    ];
    await store.save(_episode(), spans: spans, durationMs: 10000);

    final loaded = await store.loadForPlayback(
      _episode(),
      actualDuration: () async => 16000,
    );

    expect(loaded, isNull);
  });

  test('does not reuse timing if the publisher changes the episode audio URL', () async {
    final prefs = await SharedPreferences.getInstance();
    final store = LuhaidanTaraweehAlignmentStore(preferences: prefs);
    final spans = [
      for (var ayah = 19; ayah <= 23; ayah++)
        AyahSpan(ayah, (ayah - 19) * 1800, (ayah - 18) * 1800),
    ];
    await store.save(_episode(), spans: spans, durationMs: 10000);
    final changedAudio = LuhaidanJamaatEpisode(
      id: 'episode-isra-19-23',
      title: 'Surah Al-Isra (19-23)',
      audioUrl: Uri.parse('https://media.example.org/replaced-isra.mp3'),
      surahNumber: 17,
      startAyah: 19,
      endAyah: 23,
    );
    expect(await store.load(changedAudio), isNull);
  });

  test('does not reuse timing for a different audio duration', () async {
    final prefs = await SharedPreferences.getInstance();
    final store = LuhaidanTaraweehAlignmentStore(preferences: prefs);
    final spans = [
      for (var ayah = 19; ayah <= 23; ayah++)
        AyahSpan(ayah, (ayah - 19) * 1800, (ayah - 18) * 1800),
    ];
    await store.save(_episode(), spans: spans, durationMs: 10000);
    expect(await store.load(_episode(), actualDurationMs: 16000), isNull);
  });

  test('rejects incomplete timing marks', () async {
    final prefs = await SharedPreferences.getInstance();
    final store = LuhaidanTaraweehAlignmentStore(preferences: prefs);
    await expectLater(
      store.save(
        _episode(),
        spans: const [AyahSpan(19, 0, 1000)],
        durationMs: 10000,
      ),
      throwsFormatException,
    );
  });
}
