import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../data/surah_meta_data.dart';
import 'ayah_timeline.dart';
import 'luhaidan_jamaat_repository.dart';

const _alignmentPreferenceKey = 'quran_audio.luhaidan_taraweeh_alignments.v1';
const _manualReferencePreferenceKey =
    'quran_audio.luhaidan_taraweeh_manual_references.v1';

/// Stores manually or publisher-identified passages and measured verse
/// boundaries for each exact Taraweeh episode. Timings are calibrated against
/// that recording and are never borrowed from studio audio.
class LuhaidanTaraweehAlignmentStore {
  LuhaidanTaraweehAlignmentStore({SharedPreferences? preferences})
      : _providedPreferences = preferences;

  final SharedPreferences? _providedPreferences;

  Future<SharedPreferences> get _preferences async {
    final provided = _providedPreferences;
    return provided ?? await SharedPreferences.getInstance();
  }

  /// Returns a publisher-identified passage or a previously user-confirmed
  /// passage for this exact episode and audio URL.
  Future<LuhaidanJamaatEpisode?> loadPassage(
    LuhaidanJamaatEpisode episode,
  ) async {
    if (episode.hasQuranReference) return episode;
    try {
      final raw = (await _preferences).getString(_manualReferencePreferenceKey);
      if (raw == null) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final item = decoded[episode.id];
      if (item is! Map ||
          item['audioUrl'] != episode.audioUrl.toString() ||
          item['surah'] is! int ||
          item['startAyah'] is! int ||
          item['endAyah'] is! int) {
        return null;
      }
      final surah = item['surah'] as int;
      final start = item['startAyah'] as int;
      final end = item['endAyah'] as int;
      if (surah < 1 || surah > surahMetaData.length) return null;
      final maximum = surahMetaData[surah - 1].ayahs;
      if (start < 1 || end < start || end > maximum) return null;
      return episode.withQuranReference(
        surahNumber: surah,
        startAyah: start,
        endAyah: end,
      );
    } catch (_) {
      return null;
    }
  }

  /// Persists a passage only after the user explicitly selects it.
  /// The audio URL is part of the identity so changed publisher media cannot
  /// silently inherit a previous passage selection.
  Future<void> saveManualPassage(
    LuhaidanJamaatEpisode episode, {
    required int surahNumber,
    required int startAyah,
    required int endAyah,
  }) async {
    if (surahNumber < 1 || surahNumber > surahMetaData.length) {
      throw ArgumentError.value(surahNumber, 'surahNumber');
    }
    final maximum = surahMetaData[surahNumber - 1].ayahs;
    if (startAyah < 1 || endAyah < startAyah || endAyah > maximum) {
      throw ArgumentError('The selected Ayah range is outside this Surah.');
    }
    final prefs = await _preferences;
    final raw = prefs.getString(_manualReferencePreferenceKey);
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
      'surah': surahNumber,
      'startAyah': startAyah,
      'endAyah': endAyah,
    };
    final saved = await prefs.setString(
      _manualReferencePreferenceKey,
      jsonEncode(all),
    );
    if (!saved) throw StateError('Could not save the selected Quran passage.');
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
      final duration = item['durationMs'];
      if (duration is! int || duration <= 0) return null;
      if (actualDurationMs != null &&
          (duration - actualDurationMs).abs() >
              AyahTimeline.durationToleranceMs) {
        return null;
      }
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
        spans.add(const AyahSpan(
          rawSpan['ayah'] as int,
          rawSpan['startMs'] as int,
          rawSpan['endMs'] as int,
        ));
      }
      return AyahTimeline.tryCreateRange(
        spans,
        firstAyah: episode.startAyah!,
        lastAyah: episode.endAyah!,
        audioMs: actualDurationMs ?? duration,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> save(
    LuhaidanJamaatEpisode episode, {
    required List<AyahSpan> spans,
    required int durationMs,
  }) async {
    if (!episode.hasQuranReference || durationMs <= 0) {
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
