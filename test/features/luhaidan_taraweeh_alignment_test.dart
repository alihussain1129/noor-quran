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

  test('persists a manually selected passage for an unidentified episode', () async {
    final prefs = await SharedPreferences.getInstance();
    final store = LuhaidanTaraweehAlignmentStore(preferences: prefs);
    final episode = LuhaidanJamaatEpisode(
      id: 'episode-without-passage',
      title: 'Beautiful recitation by Sheikh Muhammad Al-Luhaidan',
      audioUrl: Uri.parse('https://media.example.org/unidentified.mp3'),
    );

    expect(await store.loadPassage(episode), isNull);
    await store.saveManualPassage(
      episode,
      surahNumber: 36,
      startAyah: 1,
      endAyah: 12,
    );

    final resolved = await store.loadPassage(episode);
    expect(resolved, isNotNull);
    expect(resolved!.surahNumber, 36);
    expect(resolved.startAyah, 1);
    expect(resolved.endAyah, 12);
    expect(resolved.hasQuranReference, isTrue);
  });

  test('calibrates and reloads timings for a manually selected passage', () async {
    final prefs = await SharedPreferences.getInstance();
    final store = LuhaidanTaraweehAlignmentStore(preferences: prefs);
    final episode = LuhaidanJamaatEpisode(
      id: 'manual-sync-episode',
      title: 'Unidentified recitation',
      audioUrl: Uri.parse('https://media.example.org/manual-sync.mp3'),
    );
    await store.saveManualPassage(
      episode,
      surahNumber: 108,
      startAyah: 1,
      endAyah: 3,
    );
    final passage = await store.loadPassage(episode);
    expect(passage, isNotNull);
    await store.save(
      passage!,
      spans: const [
        AyahSpan(1, 0, 1800),
        AyahSpan(2, 1800, 3600),
        AyahSpan(3, 3600, 5400),
      ],
      durationMs: 6000,
    );
    final timeline = await store.load(passage, actualDurationMs: 6000);
    expect(timeline, isNotNull);
    expect(timeline!.ayahAt(4200), 3);
  });

  test('does not reuse a manual passage when the episode audio URL changes', () async {
    final prefs = await SharedPreferences.getInstance();
    final store = LuhaidanTaraweehAlignmentStore(preferences: prefs);
    final episode = LuhaidanJamaatEpisode(
      id: 'episode-without-passage',
      title: 'Unidentified recitation',
      audioUrl: Uri.parse('https://media.example.org/original.mp3'),
    );
    await store.saveManualPassage(
      episode,
      surahNumber: 36,
      startAyah: 1,
      endAyah: 12,
    );
    final replaced = LuhaidanJamaatEpisode(
      id: episode.id,
      title: episode.title,
      audioUrl: Uri.parse('https://media.example.org/replaced.mp3'),
    );
    expect(await store.loadPassage(replaced), isNull);
  });

  test('rejects a manual Ayah range outside the selected Surah', () async {
    final prefs = await SharedPreferences.getInstance();
    final store = LuhaidanTaraweehAlignmentStore(preferences: prefs);
    final episode = LuhaidanJamaatEpisode(
      id: 'short-surah',
      title: 'Unidentified recitation',
      audioUrl: Uri.parse('https://media.example.org/short.mp3'),
    );
    await expectLater(
      store.saveManualPassage(
        episode,
        surahNumber: 108,
        startAyah: 1,
        endAyah: 4,
      ),
      throwsArgumentError,
    );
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
