import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'ayah_timeline.dart';
import 'luhaidan_jamaat_repository.dart';

const _alignmentPreferenceKey = 'quran_audio.luhaidan_taraweeh_alignments.v1';

/// Stores measured verse boundaries for the exact Taraweeh episode.
/// Publisher titles identify the passage; timestamps are calibrated against
/// that exact recording and never borrowed from studio audio.
class LuhaidanTaraweehAlignmentStore {
  LuhaidanTaraweehAlignmentStore({SharedPreferences? preferences})
      : _providedPreferences = preferences;

  final SharedPreferences? _providedPreferences;

  Future<SharedPreferences> get _preferences async {
    final provided = _providedPreferences;
    return provided ?? await SharedPreferences.getInstance();
  }

  Future<AyahTimeline?> load(
    LuhaidanJamaatEpisode episode, {
    int? actualDurationMs,
  }) async {
    if (!episode.hasQuranReference) return null;
    try {
      final raw = (await _preferences).getString(_alignmentPreferenceKey);
      if (raw == null) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final item = decoded[episode.id];
      if (item is! Map ||
          item['audioUrl'] != episode.audioUrl.toString() ||
          item['surah'] != episode.surahNumber ||
          item['startAyah'] != episode.startAyah ||
          item['endAyah'] != episode.endAyah) {
        return null;
      }
      final rawDuration = item['durationMs'];
      final duration = rawDuration is int && rawDuration > 0
          ? rawDuration
          : null;
      final rawSpans = item['spans'];
      if (rawSpans is! List) return null;
      final spans = <AyahSpan>[];
      for (final rawSpan in rawSpans) {
        if (rawSpan is! Map ||
            rawSpan['ayah'] is! int ||
            rawSpan['startMs'] is! int ||
            rawSpan['endMs'] is! int) {
          return null;
        }
        spans.add(AyahSpan(
          rawSpan['ayah'] as int,
          rawSpan['startMs'] as int,
          rawSpan['endMs'] as int,
        ));
      }
      if (spans.isEmpty) return null;
      // New entries explicitly record whether the decoded media duration was
      // available. Older entries without this flag used the final marked
      // boundary as a fallback; treat that as unknown rather than rejecting
      // a valid calibration when the full recording is longer.
      final durationKnown = item['durationKnown'] == true ||
          (item['durationKnown'] == null &&
              duration != null &&
              duration > spans.last.endMs + AyahTimeline.durationToleranceMs);
      if (durationKnown && duration == null) return null;
      if (actualDurationMs != null &&
          durationKnown &&
          (duration! - actualDurationMs).abs() >
              AyahTimeline.durationToleranceMs) {
        return null;
      }
      return AyahTimeline.tryCreateRange(
        spans,
        firstAyah: episode.startAyah!,
        lastAyah: episode.endAyah!,
        audioMs: actualDurationMs ?? (durationKnown ? duration : null),
      );
    } catch (_) {
      return null;
    }
  }

  /// Reuses a saved calibration when the player cannot expose a decoded
  /// duration. When a duration is available, it must still match the exact
  /// recording before the Ayah boundaries are attached.
  Future<AyahTimeline?> loadForPlayback(
    LuhaidanJamaatEpisode episode, {
    required Future<int?> Function() actualDuration,
  }) async {
    final saved = await load(episode);
    if (saved == null) return null;
    final duration = await actualDuration();
    if (duration == null || duration <= 0) return saved;
    return load(episode, actualDurationMs: duration);
  }

  Future<void> save(
    LuhaidanJamaatEpisode episode, {
    required List<AyahSpan> spans,
    required int? durationMs,
  }) async {
    if (!episode.hasQuranReference ||
        (durationMs != null && durationMs <= 0)) {
      throw ArgumentError('This episode has no verified Quran passage.');
    }
    final timeline = AyahTimeline.tryCreateRange(
      spans,
      firstAyah: episode.startAyah!,
      lastAyah: episode.endAyah!,
      audioMs: durationMs,
    );
    if (timeline == null) {
      throw FormatException('The verse timing marks are incomplete or invalid.');
    }
    final prefs = await _preferences;
    final raw = prefs.getString(_alignmentPreferenceKey);
    var all = <String, dynamic>{};
    try {
      final decoded = raw == null ? null : jsonDecode(raw);
      all = decoded is Map
          ? Map<String, dynamic>.from(decoded)
          : <String, dynamic>{};
    } catch (_) {
      all = <String, dynamic>{};
    }
    all[episode.id] = {
      'audioUrl': episode.audioUrl.toString(),
      'surah': episode.surahNumber,
      'startAyah': episode.startAyah,
      'endAyah': episode.endAyah,
      'durationMs': durationMs,
      'durationKnown': durationMs != null,
      'spans': [
        for (final span in timeline.spans)
          {
            'ayah': span.ayah,
            'startMs': span.startMs,
            'endMs': span.endMs,
          },
      ],
    };
    final saved = await prefs.setString(_alignmentPreferenceKey, jsonEncode(all));
    if (!saved) throw StateError('Could not save the Taraweeh sync timings.');
  }
}
