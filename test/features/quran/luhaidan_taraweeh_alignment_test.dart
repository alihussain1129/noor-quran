import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:noor/features/quran/audio/ayah_timeline.dart';
import 'package:noor/features/quran/audio/luhaidan_jamaat_repository.dart';
import 'package:noor/features/quran/audio/luhaidan_taraweeh_alignment.dart';

LuhaidanJamaatEpisode _episode({
  String audioUrl = 'https://example.com/taraweeh.mp3',
}) {
  return LuhaidanJamaatEpisode(
    id: 'episode-1',
    title: 'Al-Baqarah (1-3)',
    audioUrl: Uri.parse(audioUrl),
    duration: const Duration(minutes: 2),
    surahNumber: 2,
    startAyah: 1,
    endAyah: 3,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences preferences;
  late LuhaidanTaraweehAlignmentStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    store = LuhaidanTaraweehAlignmentStore(preferences: preferences);
  });

  test('saves and reloads a complete episode-specific Ayah alignment', () async {
    final episode = _episode();
    await store.save(
      episode,
      durationMs: 120000,
      spans: const [
        AyahSpan(1, 5000, 35000),
        AyahSpan(2, 35000, 76000),
        AyahSpan(3, 76000, 110000),
      ],
    );

    final timeline = await store.load(episode, actualDurationMs: 120000);

    expect(timeline, isNotNull);
    expect(timeline!.ayahAt(4000), isNull);
    expect(timeline.ayahAt(5000), 1);
    expect(timeline.ayahAt(35000), 2);
    expect(timeline.ayahAt(76000), 3);
    expect(timeline.ayahAt(110000), isNull);
  });

  test('does not reuse timings for a different audio URL', () async {
    await store.save(
      _episode(),
      durationMs: 120000,
      spans: const [
        AyahSpan(1, 5000, 35000),
        AyahSpan(2, 35000, 76000),
        AyahSpan(3, 76000, 110000),
      ],
    );

    expect(
      await store.load(
        _episode(audioUrl: 'https://example.com/replaced-recording.mp3'),
        actualDurationMs: 120000,
      ),
      isNull,
    );
  });

  test('rejects timings when the actual recording duration changed', () async {
    await store.save(
      _episode(),
      durationMs: 120000,
      spans: const [
        AyahSpan(1, 5000, 35000),
        AyahSpan(2, 35000, 76000),
        AyahSpan(3, 76000, 110000),
      ],
    );

    expect(
      await store.load(_episode(), actualDurationMs: 130000),
      isNull,
    );
  });

  test('does not save incomplete or out-of-order Ayah marks', () async {
    await expectLater(
      store.save(
        _episode(),
        durationMs: 120000,
        spans: const [
          AyahSpan(1, 5000, 35000),
          AyahSpan(3, 35000, 76000),
        ],
      ),
      throwsFormatException,
    );
    expect(preferences.getString('quran_audio.luhaidan_taraweeh_alignments.v1'), isNull);
  });
}
