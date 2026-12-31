import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:sqflite/sqflite.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ayah_timeline.dart';
import 'quran_audio_player.dart';
import 'word_timeline.dart';

const _reciterId = 'mp3quran:123';
const _timingReadId = 123;
const _timingEndpoint = 'https://www.mp3quran.net/api/v3/ayat_timing';

/// Owns playback state and ayah synchronisation for Quran recitation. It
/// outlives the audio sheet, so the reader and the player bar keep following
/// the audio after the sheet closes.
class QuranAudioController extends ChangeNotifier {
  QuranAudioController._();
  static final QuranAudioController instance = QuranAudioController._();

  final QuranAudioPlayer _player = QuranAudioPlayer.instance;
  final Dio _dio = Dio();

  int? _playingSurah;
  String? _playingReciterId;
  String? _playingTitle;
  String? _playingExternalId;
  bool _externalPlayback = false;
  int _playbackSession = 0;
  AyahTimeline? _timeline;
  WordTimeline? _wordTimeline;
  WordSpan? _currentWord;
  int? _currentAyah;
  bool _repeatAyah = false;
  bool _repeatSeekPending = false;
  int _generation = 0;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration>? _positionSaveSub;
  StreamSubscription<PlayerState>? _stateSub;
  int _lastPositionSaveSecond = -1;
  bool _savingPosition = false;

  int? get playingSurah => _playingSurah;
  String? get playingReciterId => _playingReciterId;
  String? get playingTitle => _playingTitle;
  String? get playingExternalId => _playingExternalId;
  bool get isExternalPlayback => _externalPlayback;
  int get playbackSession => _playbackSession;
  AyahTimeline? get timeline => _timeline;
  WordTimeline? get wordTimeline => _wordTimeline;
  WordSpan? get currentWord => _currentWord;

  /// Ayah being recited, or null before the first ayah starts and whenever
  /// reliable timing is unavailable.
  int? get currentAyah => _currentAyah;
  bool get repeatAyah => _repeatAyah;
  bool get hasTiming => _timeline != null || _wordTimeline != null;

  /// Starts playback and synchronisation. Returns false when playback runs
  /// without reliable ayah timing (no highlight is shown in that case).
  Future<bool> play({
    required int surah,
    required String path,
    required Database db,
    int startingAyah = 1,
    Duration? initialPosition,
    String? reciterId,
    String? audioUrl,
    String? wordTimingUrl,
    VoidCallback? onPlaybackStarted,
  }) async {
    final generation = ++_generation;
    _playbackSession++;
    await _positionSub?.cancel();
    await _positionSaveSub?.cancel();
    await _stateSub?.cancel();
    _positionSub = null;
    _positionSaveSub = null;
    _stateSub = null;
    _lastPositionSaveSecond = -1;
    _playingSurah = surah;
    _playingReciterId = reciterId;
    _playingTitle = 'Surah $surah';
    _playingExternalId = null;
    _externalPlayback = false;
    _timeline = null;
    _wordTimeline = null;
    _currentWord = null;
    _currentAyah = null;
    _repeatSeekPending = false;
    notifyListeners();

    try {
      final media = {
        'mediaId': '${reciterId ?? 'quran'}:$surah',
        'title': _playingTitle!,
        'artist': reciterId == 'mp3quran:luhaidan'
            ? 'Sheikh Muhammad Al-Luhaidan'
            : reciterId == 'mp3quran:123'
                ? 'Mishary Alafasy'
                : 'Quran recitation',
      };
      if (audioUrl != null) {
        await _player.playUrl(
          Uri.parse(audioUrl),
          mediaId: media['mediaId']!,
          title: media['title']!,
          artist: media['artist']!,
        );
      } else {
        await _player.playFile(
          path,
          mediaId: media['mediaId']!,
          title: media['title']!,
          artist: media['artist']!,
        );
      }
    } catch (_) {
      if (generation == _generation) {
        _reset();
        notifyListeners();
      }
      rethrow;
    }
    if (generation != _generation) return false;

    // Notify the UI as soon as the audio source is ready and playback has
    // started. Timing downloads continue afterwards and must not delay opening
    // the corresponding Surah reader.
    onPlaybackStarted?.call();

    await _savePlaybackIdentity(
      surah: surah,
      path: path,
      audioUrl: audioUrl,
      reciterId: reciterId,
      wordTimingUrl: wordTimingUrl,
    );
    _positionSaveSub = _player.positionStream.listen((position) {
      if (position.inSeconds > 0 && position.inSeconds % 5 == 0) {
        unawaited(_savePlaybackPosition(position));
      }
    });
    _stateSub = _player.playerStateStream.listen((state) {
      if (!state.playing && state.processingState == ProcessingState.ready) {
        unawaited(_savePlaybackPosition(_player.player.position, force: true));
      }
      if (state.processingState == ProcessingState.completed &&
          generation == _generation) {
        unawaited(_finishCompletedPlayback());
      }
    });

    final audioMs = _player.player.duration?.inMilliseconds;
    final wordTimeline = wordTimingUrl == null
        ? null
        : await _loadWordTimeline(
            wordTimingUrl,
            db: db,
            surah: surah,
            audioUrl: audioUrl,
            localPath: audioUrl == null ? path : null,
            audioMs: audioMs,
          );
    // Word timing is more detailed, but it is an optional enhancement. If
    // its payload is missing, unavailable offline, or does not match this
    // audio file, fall back to the verified Ayah-level timing cache.
    final timeline = wordTimeline == null
        ? await _loadTimeline(db, surah, audioMs)
        : null;
    if (generation != _generation) return false;
    if (timeline == null && wordTimeline == null) {
      notifyListeners();
      return false;
    }

    _timeline = timeline;
    _wordTimeline = wordTimeline;
    _positionSub = _player.positionStream.listen(_onPosition);
    if (initialPosition != null && initialPosition > Duration.zero) {
      await _player.seek(initialPosition);
      _onPosition(initialPosition);
      await _savePlaybackPosition(initialPosition, force: true);
    } else if (startingAyah > 1) {
      await seekToAyah(startingAyah);
    } else {
      _onPosition(_player.player.position);
    }
    notifyListeners();
    return true;
  }

  /// Preloads validated timing data while the device is online so a
  /// downloaded recitation can keep highlighting Ayahs without connectivity.
  Future<bool> prepareOfflineTiming({
    required int surah,
    required String localPath,
    required Database db,
    String? wordTimingUrl,
  }) async {
    if (wordTimingUrl != null) {
      final wordTimeline = await _loadWordTimeline(
        wordTimingUrl,
        db: db,
        surah: surah,
        audioUrl: null,
        localPath: localPath,
        audioMs: null,
      );
      if (wordTimeline != null) return true;
      // Preserve Ayah highlighting when word-level data is unavailable or
      // belongs to a different audio file.
    }
    return await _loadTimeline(db, surah, null) != null;
  }

  /// Plays a standalone recording through the shared background-capable
  /// player without applying Quran timings or changing the saved Surah state.
  Future<void> playExternal({
    required String id,
    required String title,
    required String audioUrl,
    required String artist,
    required String reciterId,
    int? surah,
    int? startAyah,
    AyahTimeline? ayahTimeline,
    String? localFilePath,
  }) async {
    final uri = Uri.tryParse(audioUrl);
    if (localFilePath == null && (uri == null || uri.scheme != 'https' || uri.host.isEmpty)) {
      throw ArgumentError('External recitation URL must use HTTPS.');
    }
    if (localFilePath != null && !await File(localFilePath).exists()) {
      throw StateError('The downloaded recording is no longer available.');
    }
    final generation = ++_generation;
    _playbackSession++;
    await _positionSub?.cancel();
    await _positionSaveSub?.cancel();
    await _stateSub?.cancel();
    _positionSub = null;
    _positionSaveSub = null;
    _stateSub = null;
    _playingSurah = surah ?? 0;
    _playingReciterId = reciterId;
    _playingTitle = title;
    _playingExternalId = id;
    _externalPlayback = true;
    _timeline = ayahTimeline;
    _wordTimeline = null;
    _currentWord = null;
    // Opening the reader at [startAyah] is navigation, not proof that an
    // Ayah is currently being recited. Even with a verified timeline, wait
    // until the player's actual position enters its first span.
    _currentAyah = null;
    _repeatAyah = false;
    _repeatSeekPending = false;
    notifyListeners();
    try {
      if (localFilePath != null) {
        await _player.playFile(
          localFilePath,
          mediaId: 'jamaat:$id',
          title: title,
          artist: artist,
        );
      } else {
        await _player.playUrl(
          uri!,
          mediaId: 'jamaat:$id',
          title: title,
          artist: artist,
        );
      }
    } catch (_) {
      if (generation == _generation) {
        _reset();
        notifyListeners();
      }
      rethrow;
    }
    if (generation != _generation) return;
    if (ayahTimeline != null) {
      _positionSub = _player.positionStream.listen(_onPosition);
      _onPosition(_player.player.position);
    }
    _stateSub = _player.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed &&
          generation == _generation) {
        unawaited(_finishCompletedPlayback());
      }
    });
  }
  /// Activates freshly calibrated timings on the recording already playing.
  /// Seek to the first measured Ayah so the user can immediately see the
  /// synchronized reader follow the recording from a known boundary.
  Future<bool> setExternalAyahTimeline({
    required String id,
    required AyahTimeline timeline,
  }) async {
    if (!_externalPlayback || _playingExternalId != id || _playingSurah == null) {
      return false;
    }
    final generation = _generation;
    await _positionSub?.cancel();
    if (generation != _generation ||
        !_externalPlayback ||
        _playingExternalId != id) {
      return false;
    }
    _timeline = timeline;
    _wordTimeline = null;
    _currentWord = null;
    _currentAyah = null;
    await _player.seek(
      Duration(milliseconds: timeline.spans.first.startMs),
    );
    if (generation != _generation ||
        !_externalPlayback ||
        _playingExternalId != id) {
      return false;
    }
    _positionSub = _player.positionStream.listen(_onPosition);
    _onPosition(_player.player.position);
    notifyListeners();
    return true;
  }

  void _onPosition(Duration position) {
    if (_playingSurah == null) return;
    final ms = position.inMilliseconds;
    final previousWord = _currentWord;
    final word = _wordTimeline?.wordAt(ms);
    if (word != null) {
      _currentWord = word;
      if (word.ayah > 0) _currentAyah = word.ayah;
    } else if (_wordTimeline != null) {
      _currentWord = null;
    }
    final timeline = _timeline;
    if (_repeatAyah && _currentAyah != null) {
      final ayahSpan = timeline?.spanFor(_currentAyah!);
      final wordSpans = _wordTimeline?.words
          .where((item) => item.ayah == _currentAyah)
          .toList(growable: false);
      final startMs = ayahSpan?.startMs ??
          (wordSpans == null || wordSpans.isEmpty
              ? null
              : wordSpans.map((item) => item.startMs).reduce(
                  (a, b) => a < b ? a : b,
                ));
      final endMs = ayahSpan?.endMs ??
          (wordSpans == null || wordSpans.isEmpty
              ? null
              : wordSpans.map((item) => item.endMs).reduce(
                  (a, b) => a > b ? a : b,
                ));
      if (startMs != null &&
          endMs != null &&
          ms >= endMs &&
          !_repeatSeekPending) {
        _repeatSeekPending = true;
        unawaited(
          _player
              .seek(Duration(milliseconds: startMs))
              .whenComplete(() => _repeatSeekPending = false),
        );
        return;
      }
    }

    if (timeline != null) {
      // Taraweeh episode timings describe only the published Quran passage.
      // Clear the live highlight outside that exact range instead of leaving
      // the final Ayah highlighted through the rest of the recording.
      final next = _externalPlayback
          ? timeline.ayahAt(ms)
          : timeline.followAt(ms, _currentAyah);
      if (next != _currentAyah) {
        _currentAyah = next;
        notifyListeners();
      }
      return;
    }

    final changed = word?.key != previousWord?.key ||
        word?.occurrence != previousWord?.occurrence;
    // Position updates during pauses do not change the reader's ayah.
    if (changed) notifyListeners();
  }

  Future<bool> seekToAyah(int ayah) async {
    final span = _timeline?.spanFor(ayah);
    final wordStart = _wordTimeline?.words
        .where((word) => word.ayah == ayah)
        .fold<int?>(null, (start, word) =>
            start == null || word.startMs < start ? word.startMs : start);
    final startMs = span?.startMs ?? wordStart;
    if (startMs == null) return false;
    await _player.seek(Duration(milliseconds: startMs));
    _currentAyah = ayah;
    notifyListeners();
    return true;
  }

  /// Previous ayah; on the first ayah (or the intro) restarts the first ayah.
  Future<void> previousAyah() async {
    if (_timeline == null && _wordTimeline == null) return;
    final current = _currentAyah ?? 1;
    await seekToAyah(current > 1 ? current - 1 : 1);
  }

  /// Next ayah; does nothing after the last ayah.
  Future<void> nextAyah() async {
    final next = (_currentAyah ?? 0) + 1;
    final exists = _timeline?.spanFor(next) != null ||
        _wordTimeline?.words.any((word) => word.ayah == next) == true;
    if (exists) await seekToAyah(next);
  }

  /// Moves playback by [delta], clamped to the recording.
  Future<void> skipBy(Duration delta) async {
    if (_playingSurah == null) return;
    var target = _player.player.position + delta;
    if (target < Duration.zero) target = Duration.zero;
    final duration = _player.player.duration;
    if (duration != null && target > duration) target = duration;
    await _player.seek(target);
  }

  Future<void> togglePlay() async {
    if (_playingSurah == null) return;
    if (_player.player.playing) {
      await _player.pause();
    } else {
      unawaited(_player.player.play().catchError((Object _) {}));
    }
  }

  void setRepeatAyah(bool value) {
    _repeatAyah = value;
    _repeatSeekPending = false;
    notifyListeners();
  }

  Future<void> stop() async {
    _generation++;
    if (!_externalPlayback) {
      await _savePlaybackPosition(_player.player.position, force: true);
    }
    await _positionSub?.cancel();
    await _positionSaveSub?.cancel();
    await _stateSub?.cancel();
    _positionSub = null;
    _positionSaveSub = null;
    _stateSub = null;
    await _player.stop();
    _reset();
    notifyListeners();
  }

  /// Keep the last Surah available for replay, but never offer a resume
  /// position at the end of a recording after natural completion.
  Future<void> _finishCompletedPlayback() async {
    final wasExternalPlayback = _externalPlayback;
    await stop();
    if (wasExternalPlayback) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('quran_audio.last_position_ms', 0);
      await prefs.setInt('quran_audio.last_ayah', 1);
    } catch (_) {
      // Completion cleanup must not affect audio playback.
    }
  }

  Future<void> _savePlaybackIdentity({
    required int surah,
    required String path,
    required String? audioUrl,
    required String? reciterId,
    required String? wordTimingUrl,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('quran_audio.last_surah', surah);
      await prefs.setString('quran_audio.last_path', path);
      await prefs.setString('quran_audio.last_url', audioUrl ?? '');
      await prefs.setString('quran_audio.last_reciter', reciterId ?? '');
      await prefs.setString(
        'quran_audio.last_word_timing_url',
        wordTimingUrl ?? '',
      );
      await prefs.setInt('quran_audio.last_position_ms', 0);
      await prefs.setInt('quran_audio.last_ayah', 1);
    } catch (_) {
      // Playback must remain available if preference storage is unavailable.
    }
  }

  Future<void> _savePlaybackPosition(
    Duration position, {
    bool force = false,
  }) async {
    if (_savingPosition || _playingSurah == null || _externalPlayback) return;
    final second = position.inSeconds;
    if (!force &&
        (second <= 0 ||
            second % 5 != 0 ||
            second == _lastPositionSaveSecond)) {
      return;
    }
    _savingPosition = true;
    _lastPositionSaveSecond = second;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(
        'quran_audio.last_position_ms',
        position.inMilliseconds,
      );
      final ayah = _currentAyah;
      if (ayah != null) {
        await prefs.setInt('quran_audio.last_ayah', ayah);
      }
    } catch (_) {
      // A transient storage failure must not interrupt recitation.
    } finally {
      _savingPosition = false;
    }
  }

  void _reset() {
    _playingSurah = null;
    _playingReciterId = null;
    _playingTitle = null;
    _playingExternalId = null;
    _externalPlayback = false;
    _timeline = null;
    _wordTimeline = null;
    _currentWord = null;
    _currentAyah = null;
    _repeatAyah = false;
    _repeatSeekPending = false;
  }

  Future<WordTimeline?> _loadWordTimeline(
    String url, {
    required Database db,
    required int surah,
    required String? audioUrl,
    required String? localPath,
    required int? audioMs,
  }) async {
    Future<WordTimeline?> validate(Object? payload) async {
      final timeline = WordTimeline.tryParse(
        payload,
        expectedSurah: surah,
      );
      if (timeline == null) return null;
      if (audioUrl != null && timeline.audioUrl != audioUrl) return null;
      if (localPath != null) {
        final digest = await sha256.bind(File(localPath).openRead()).first;
        if (digest.toString() != timeline.audioSha256) return null;
      }
      if (audioMs != null &&
          (timeline.durationMs - audioMs).abs() >
              AyahTimeline.durationToleranceMs) {
        return null;
      }
      return timeline;
    }

    final cached = await _readTimingCache(
      db: db, surah: surah, kind: 'word', sourceKey: url,
    );
    final cachedTimeline = await validate(cached);
    if (cachedTimeline != null) return cachedTimeline;

    try {
      final response = await _dio.get<dynamic>(
        url,
        options: Options(
          responseType: ResponseType.json,
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 15),
        ),
      );
      final timeline = await validate(response.data);
      if (timeline == null) return null;
      await _writeTimingCache(
        db: db, surah: surah, kind: 'word',
        sourceKey: url, payload: response.data as Object,
      );
      return timeline;
    } catch (_) {
      return null;
    }
  }

  Future<AyahTimeline?> _loadTimeline(
    Database db,
    int surah,
    int? audioMs,
  ) async {
    final legacy = await _readCache(db, surah, audioMs);
    if (legacy != null) {
      // Older releases could load timings from the legacy table for online
      // playback without copying them into the new download-independent cache.
      // Persist that already-validated timeline now so the same Surah can
      // continue highlighting when its audio is later played offline.
      await _writeTimingCache(
        db: db,
        surah: surah,
        kind: 'ayah',
        sourceKey: '',
        payload: [
          for (final span in legacy.spans)
            {
              'ayah': span.ayah,
              'start_time': span.startMs,
              'end_time': span.endMs,
            },
        ],
      );
      return legacy;
    }

    final cached = await _readTimingCache(
      db: db, surah: surah, kind: 'ayah', sourceKey: '',
    );
    final cachedSpans = AyahTimeline.parseSpans(cached);
    final cachedTimeline = cachedSpans == null
        ? null
        : AyahTimeline.tryCreate(cachedSpans, audioMs: audioMs);
    if (cachedTimeline != null) return cachedTimeline;

    try {
      final response = await _dio.get<dynamic>(
        _timingEndpoint,
        queryParameters: {'surah': surah, 'read': _timingReadId},
        options: Options(
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 20),
        ),
      );
      final data = response.data;
      final raw = data is Map ? data['ayat_timing'] : data;
      final spans = AyahTimeline.parseSpans(raw);
      if (spans == null) return null;
      final timeline = AyahTimeline.tryCreate(spans, audioMs: audioMs);
      if (timeline == null) return null;
      await _writeTimingCache(
        db: db, surah: surah, kind: 'ayah', sourceKey: '',
        payload: [
          for (final span in timeline.spans)
            {'ayah': span.ayah, 'start_time': span.startMs, 'end_time': span.endMs},
        ],
      );
      return timeline;
    } catch (_) {
      return null;
    }
  }

  Future<Object?> _readTimingCache({
    required Database db,
    required int surah,
    required String kind,
    required String sourceKey,
  }) async {
    try {
      final rows = await db.query(
        'quran_audio_timing_cache',
        columns: ['payload_json'],
        where: 'reciter_id = ? AND surah = ? AND kind = ? AND source_key = ?',
        whereArgs: [
          kind == 'word' ? 'mp3quran:luhaidan' : _reciterId,
          surah, kind, sourceKey,
        ],
        limit: 1,
      );
      if (rows.isEmpty) return null;
      return jsonDecode(rows.single['payload_json'] as String);
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeTimingCache({
    required Database db,
    required int surah,
    required String kind,
    required String sourceKey,
    required Object payload,
  }) async {
    try {
      await db.insert(
        'quran_audio_timing_cache',
        {
          'reciter_id': kind == 'word' ? 'mp3quran:luhaidan' : _reciterId,
          'surah': surah,
          'kind': kind,
          'source_key': sourceKey,
          'payload_json': jsonEncode(payload),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (_) {
      // Timing cache is best-effort; it must never interrupt recitation.
    }
  }

  Future<AyahTimeline?> _readCache(Database db, int surah, int? audioMs) async {
    try {
      final rows = await db.query(
        'quran_audio_verse_timing',
        where: 'reciter_id = ? AND surah = ?',
        whereArgs: [_reciterId, surah],
        orderBy: 'start_ms ASC',
      );
      if (rows.isEmpty) return null;
      final spans = [
        for (final row in rows)
          AyahSpan(
            (row['ayah'] as num).toInt(),
            (row['start_ms'] as num).toInt(),
            (row['end_ms'] as num).toInt(),
          ),
      ];
      return AyahTimeline.tryCreate(spans, audioMs: audioMs);
    } catch (_) {
      return null;
    }
  }

}
