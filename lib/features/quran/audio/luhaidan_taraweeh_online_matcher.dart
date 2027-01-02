import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';

import '../data/surah_meta_data.dart';
import 'ayah_timeline.dart';
import 'luhaidan_jamaat_repository.dart';
import 'quran_audio_timing_urls.dart';
import 'word_timeline.dart';

/// Looks up public Al-Luhaidan timing data, but accepts it only when the
/// podcast episode is provably the same audio file as the timed recording.
/// A matching reciter or Surah title alone is never enough.
class LuhaidanTaraweehOnlineMatcher {
  LuhaidanTaraweehOnlineMatcher({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;

  Future<AyahTimeline?> match({
    required LuhaidanJamaatEpisode episode,
    required int actualDurationMs,
    File? localFile,
  }) async {
    final surah = episode.surahNumber;
    final firstAyah = episode.startAyah;
    final lastAyah = episode.endAyah;
    if (!episode.hasQuranReference ||
        surah == null ||
        firstAyah == null ||
        lastAyah == null ||
        actualDurationMs <= 0 ||
        surah < 1 ||
        surah > surahMetaData.length) {
      return null;
    }

    try {
      final response = await _dio.get<dynamic>(
        quranWordTimingUrlFor(surah, luhaidan: true),
        options: Options(
          responseType: ResponseType.json,
          connectTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 10),
        ),
      );
      final wordTimeline = WordTimeline.tryParse(
        response.data,
        expectedSurah: surah,
      );
      if (wordTimeline == null) return null;

      final exactAudioMatch = await _matchesExactAudio(
        episode: episode,
        timeline: wordTimeline,
        actualDurationMs: actualDurationMs,
        localFile: localFile,
      );
      if (!exactAudioMatch) return null;

      return toAyahTimeline(
        wordTimeline: wordTimeline,
        episode: episode,
        actualDurationMs: actualDurationMs,
      );
    } catch (_) {
      // Online matching is opportunistic. A missing source, network failure,
      // or non-identical recording falls back to the explicit sync workflow.
      return null;
    }
  }

  Future<bool> _matchesExactAudio({
    required LuhaidanJamaatEpisode episode,
    required WordTimeline timeline,
    required int actualDurationMs,
    required File? localFile,
  }) async {
    if ((timeline.durationMs - actualDurationMs).abs() > 3000) {
      return false;
    }

    if (localFile != null) {
      if (!await localFile.exists() || await localFile.length() <= 0) {
        return false;
      }
      final digest = (await sha256.bind(localFile.openRead()).first).toString();
      return digest == timeline.audioSha256;
    }

    // Streaming is accepted only when the podcast URL resolves to the exact
    // canonical audio URL named by the timing dataset. Duration alone is not
    // a recording identity check.
    if (episode.audioUrl.toString() == timeline.audioUrl) return true;
    final response = await _dio.head<void>(
      episode.audioUrl.toString(),
      options: Options(
        followRedirects: true,
        connectTimeout: const Duration(seconds: 5),
        receiveTimeout: const Duration(seconds: 10),
        validateStatus: (status) =>
            status != null && status >= 200 && status < 400,
      ),
    );
    return response.realUri.toString() == timeline.audioUrl;
  }

  /// Converts complete word timings into one Ayah span per requested verse.
  /// Repeated words remain covered by the full start/end extent of that Ayah.
  /// Overlapping or out-of-order Ayah spans are rejected by AyahTimeline.
  static AyahTimeline? toAyahTimeline({
    required WordTimeline wordTimeline,
    required LuhaidanJamaatEpisode episode,
    required int actualDurationMs,
  }) {
    final surah = episode.surahNumber;
    final firstAyah = episode.startAyah;
    final lastAyah = episode.endAyah;
    if (!episode.hasQuranReference ||
        surah == null ||
        firstAyah == null ||
        lastAyah == null ||
        surah < 1 ||
        surah > surahMetaData.length ||
        firstAyah < 1 ||
        lastAyah < firstAyah ||
        lastAyah > surahMetaData[surah - 1].ayahs ||
        actualDurationMs <= 0 ||
        !wordTimeline.matchesRecording(
          expectedAudioUrl: wordTimeline.audioUrl,
          expectedDurationMs: actualDurationMs,
          expectedAyahCount: surahMetaData[surah - 1].ayahs,
        )) {
      return null;
    }

    final spans = <AyahSpan>[];
    for (var ayah = firstAyah; ayah <= lastAyah; ayah++) {
      final words = wordTimeline.words
          .where((word) => word.ayah == ayah)
          .toList(growable: false);
      if (words.isEmpty) return null;
      var startMs = words.first.startMs;
      var endMs = words.first.endMs;
      for (final word in words.skip(1)) {
        if (word.startMs < startMs) startMs = word.startMs;
        if (word.endMs > endMs) endMs = word.endMs;
      }
      spans.add(AyahSpan(ayah, startMs, endMs));
    }

    return AyahTimeline.tryCreateRange(
      spans,
      firstAyah: firstAyah,
      lastAyah: lastAyah,
      audioMs: actualDurationMs,
    );
  }

  void dispose() => _dio.close(force: true);
}
