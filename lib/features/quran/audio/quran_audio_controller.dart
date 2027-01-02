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
import 'word_timing_cache.dart';
import '../data/surah_meta_data.dart';

const _reciterId = 'mp3quran:123';
const _timingReadId = 123;
const _timingEndpoint = 'https://www.mp3quran.net/api/v3/ayat_timing';
const _mp3QuranV4Base = 'https://api.mp3quran.net/v4/recitations';

/// Owns playback state and ayah synchronisation for Quran recitation. It
/// outlives the audio sheet, so the reader and the player bar keep following
/// the audio after the sheet closes.
class QuranAudioController extends ChangeNotifier {
  QuranAudioController._() {
    _errorSub = _player.player.errorStream.listen(_onPlaybackError);
  }
  static final QuranAudioController instance = QuranAudioController._();

  final QuranAudioPlayer _player = QuranAudioPlayer.instance;
  final Dio _dio = Dio();
  final QuranWordTimingCache _wordTimingCache = QuranWordTimingCache();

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
  StreamSubscription<PlayerException>? _errorSub;
  PlayerException? _playbackError;
  int _lastPositionSaveSecond = -1;
  bool _savingPosition = false;
  bool _timingLoading = false;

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
  bool get timingLoading => _timingLoading;
  PlayerException? get playbackError => _playbackError;

  void clearPlaybackError() {
    if (_playbackError == null) return;
    _playbackError = null;
    notifyListeners();
  }

  @override
  void dispose() {
    if (_errorSub != null) unawaited(_errorSub!.cancel());
    if (_positionSub != null) unawaited(_positionSub!.cancel());
    if (_positionSaveSub != null) unawaited(_positionSaveSub!.cancel());
    if (_stateSub != null) unawaited(_stateSub!.cancel());
    _dio.close(force: true);
    super.dispose();
  }

  void _onPlaybackError(PlayerException error) {
    _playbackError = error;
    _timingLoading = false;
    _timeline = null;
    _wordTimeline = null;
    _currentWord = null;
    _currentAyah = null;
    notifyListeners();
  }

  /// Prepares CC0 word timings when a matching Al-Luhaidan audio file is
  /// downloaded. This makes the first offline playback highlight-ready.
  Future<bool> cacheWordTimingForDownloadedAudio({
    required Database database,
    required File audioFile,
    required int surah,
    required String timingUrl,
    required String audioUrl,
  }) async {
    try {
      if (!await audioFile.exists() || await audioFile.length() == 0) {
        return false;
      }
      if (!await _timingSourceCleared(
        database,
        'luhaidan_word_timings',
        requireOfflineStorage: true,
      )) {
        return false;
      }
      final response = await _dio.get<dynamic>(
        timingUrl,
        options: Options(
          responseType: ResponseType.json,
          connectTimeout: const Duration(seconds: 4),
          receiveTimeout: const Duration(seconds: 6),
        ),
      );
      final timeline = WordTimeline.tryParse(
        response.data,
        expectedSurah: surah,
      );
      if (timeline == null) return false;
      final digest = (await sha256.bind(audioFile.openRead()).first).toString();
      if (!timeline.matchesRecording(
        expectedAudioUrl: audioUrl,
        expectedAudioSha256: digest,
        expectedAyahCount: surahMetaData[surah - 1].ayahs,
      )) {
        return false;
      }
      return await _wordTimingCache.write(audioFile, response.data);
    } catch (_) {
      // Timing preparation is optional; never fail a valid audio download.
      return false;
    }
  }

  /// Downloads MP3Quran v4 word timings and stores them beside the exact
  /// downloaded recording. The sidecar is private to Noor and is read before
  /// any network request during offline playback.
  Future<bool> cacheMp3QuranWordTimingForDownloadedAudio({
    required Database database,
    required File audioFile,
    required int surah,
    required String recitationCode,
    required String audioUrl,
  }) async {
    if (surah < 1 || surah > surahMetaData.length) return false;
    try {
      if (!await audioFile.exists() || await audioFile.length() == 0) {
        return false;
      }
      if (!await _timingSourceCleared(
        database,
        'mp3quran_word_timings',
        requireOfflineStorage: true,
      )) {
        return false;
      }

      final probe = AudioPlayer();
      int? durationMs;
      try {
        await probe.setFilePath(audioFile.path);
        durationMs = probe.duration?.inMilliseconds;
      } finally {
        await probe.dispose();
      }
      if (durationMs == null || durationMs <= 0) return false;

      final response = await _dio.get<dynamic>(
        '$_mp3QuranV4Base/$recitationCode/surahs/$surah/word-timings',
        queryParameters: const {'all': 'true'},
        options: Options(
          responseType: ResponseType.json,
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 25),
        ),
      );
      final digest = (await sha256.bind(audioFile.openRead()).first).toString();
      final timeline = WordTimeline.tryParseMp3QuranV4(
        response.data,
        expectedSurah: surah,
        audioUrl: audioUrl,
        durationMs: durationMs,
        expectedAyahCount: surahMetaData[surah - 1].ayahs,
        audioSha256: digest,
      );
      if (timeline == null) return false;
      return await _wordTimingCache.write(audioFile, response.data);
    } catch (_) {
      // Timing preparation is optional; never fail a valid audio download.
      return false;
    }
  }

  Future<bool> _timingSourceCleared(
    Database database,
    String sourceId, {
    required bool requireOfflineStorage,
  }) async {
    try {
      final rows = await database.query(
        'content_licence',
        columns: ['verification_status', 'offline_storage_allowed', 'notes'],
        where: 'source_id = ?',
        whereArgs: [sourceId],
        limit: 1,
      );
      if (rows.isEmpty) return false;
      final isOwnerApprovedLocalTimingCache =
          sourceId == 'mp3quran_word_timings' &&
          rows.first['offline_storage_allowed'] == 1 &&
          (rows.first['notes'] as String? ?? '').toLowerCase().contains(
            'owner-approved personal local cache',
          );
      if (rows.first['verification_status'] != 'verified' &&
          !isOwnerApprovedLocalTimingCache) {
        return false;
      }
      return !requireOfflineStorage ||
          rows.first['offline_storage_allowed'] == 1;
    } catch (_) {
      return false;
    }
  }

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
    String? timingSourceId,
    String? timingAudioUrl,
    bool cacheWordTimings = true,
    bool allowAyahTiming = false,
    ValueChanged<int>? onPlaybackStarted,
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
    _timingLoading = true;
    _playbackError = null;
    notifyListeners();

    try {
      final media = {
        'mediaId': '${reciterId ?? 'quran'}:$surah',
        'title': _playingTitle!,
        'artist': reciterId == 'mp3quran:luhaidan'
            ? 'Sheikh Muhammad Al-Luhaidan'
            : reciterId == 'mp3quran:123'
                ? 'Mishary Rashid Alafasy'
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

    // Resume immediately after the audio source is ready. Timing metadata may
    // be unavailable offline, but it must never hold the recording at 0:00.
    // A saved position beyond a replaced/shorter recording restarts safely.
    var resumePosition = initialPosition;
    final duration = _player.player.duration;
    if (resumePosition != null &&
        duration != null &&
        resumePosition >= duration) {
      resumePosition = Duration.zero;
    }
    if (resumePosition != null && resumePosition > Duration.zero) {
      await _player.seek(resumePosition);
    }

    await _savePlaybackIdentity(
      surah: surah,
      path: path,
      audioUrl: audioUrl,
      reciterId: reciterId,
      wordTimingUrl: wordTimingUrl,
      initialPosition: resumePosition,
      startingAyah: resumePosition != null && resumePosition > Duration.zero
          ? startingAyah
          : 1,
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
    final wordTimingAllowed = wordTimingUrl != null &&
        timingSourceId != null &&
        await _timingSourceCleared(
          db,
          timingSourceId,
          requireOfflineStorage: cacheWordTimings,
        );
    final wordTimeline = wordTimingAllowed
        ? await _loadWordTimeline(
            wordTimingUrl,
            surah: surah,
            audioUrl: audioUrl,
            timingAudioUrl: timingAudioUrl ?? audioUrl,
            localPath: audioUrl == null ? path : null,
            audioMs: audioMs,
            cacheLocally: cacheWordTimings,
          )
        : null;
    // The legacy Ayah timing cache is keyed to Mishary's MP3Quran
    // recording only. Never apply it to Al-Luhaidan when his word dataset
    // is missing or unavailable.
    final ayahTimingAllowed = allowAyahTiming &&
        reciterId == _reciterId &&
        await _timingSourceCleared(
          db,
          'mp3quran_word_timings',
          requireOfflineStorage: true,
        );
    final timeline = wordTimeline == null && ayahTimingAllowed
        ? await _loadTimeline(db, surah, audioMs)
        : null;
    if (generation != _generation) return false;
    if (!_player.player.playing) {
      _timingLoading = false;
      notifyListeners();
      return false;
    }
    _timingLoading = false;
    if (timeline == null && wordTimeline == null) {
      final actualStartAyah =
          resumePosition != null && resumePosition > Duration.zero
              ? startingAyah
              : 1;
      notifyListeners();
      onPlaybackStarted?.call(actualStartAyah);
      return false;
    }

    _timeline = timeline;
    _wordTimeline = wordTimeline;
    _positionSub = _player.positionStream.listen(_onPosition);
    var actualStartAyah = 1;
    if (resumePosition != null && resumePosition > Duration.zero) {
      actualStartAyah = startingAyah;
      _onPosition(_player.player.position);
      await _savePlaybackPosition(_player.player.position, force: true);
    } else if (startingAyah > 1) {
      final sought = await seekToAyah(startingAyah);
      actualStartAyah = sought ? startingAyah : 1;
      await _savePlaybackPosition(_player.player.position, force: true);
    } else {
      _onPosition(_player.player.position);
    }
    notifyListeners();
    onPlaybackStarted?.call(actualStartAyah);
    return true;
  }

  /// Ensures validated Ayah-level timing is available locally for a
  /// downloaded Surah. Existing legacy rows are migrated into the new cache;
  /// otherwise timing is fetched once and persisted for later offline use.
  Future<bool> prepareOfflineTiming({
    required int surah,
    required String localPath,
    required Database db,
    String? wordTimingUrl,
  }) async {
    if (surah < 1 || surah > surahMetaData.length) return false;
    if (localPath.isNotEmpty) {
      final file = File(localPath);
      if (!await file.exists() || await file.length() <= 0) return false;
    }
    // The word-level recording cache is handled by
    // cacheWordTimingForDownloadedAudio; this cache is the reliable fallback.
    // Existing verified legacy rows may be migrated without a network call.
    final legacy = await _readCache(db, surah, null);
    if (legacy != null) {
      await _loadTimeline(db, surah, null);
      return true;
    }
    final cachedPayload = await _readTimingCache(
      db: db,
      surah: surah,
      kind: 'ayah',
      sourceKey: '',
    );
    final cachedSpans = AyahTimeline.parseSpans(cachedPayload);
    if (cachedSpans != null &&
        AyahTimeline.isReliable(
          cachedSpans,
          expectedAyahCount: surahMetaData[surah - 1].ayahs,
        )) {
      return true;
    }
    if (!await _timingSourceCleared(
      db,
      'mp3quran_word_timings',
      requireOfflineStorage: true,
    )) {
      return false;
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
    _timingLoading = false;
    _playbackError = null;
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
  /// Pure guard used before mutating live player state. Keeping this
  /// recording-identity check separate makes stale episode, Surah and
  /// duration rejection directly testable without a platform audio engine.
  @visibleForTesting
  static bool canAttachExternalWordTimeline({
    required bool isExternalPlayback,
    required String? playingExternalId,
    required int? playingSurah,
    required int? durationMs,
    required String requestedId,
    required WordTimeline wordTimeline,
  }) {
    if (!isExternalPlayback ||
        playingExternalId != requestedId ||
        playingSurah != wordTimeline.surah ||
        durationMs == null ||
        wordTimeline.surah < 1 ||
        wordTimeline.surah > surahMetaData.length) {
      return false;
    }
    return wordTimeline.matchesRecording(
      expectedDurationMs: durationMs,
      expectedAyahCount: surahMetaData[wordTimeline.surah - 1].ayahs,
    );
  }

  /// Attaches exact-recording word timings to the currently playing
  /// Taraweeh episode. The caller must have verified the audio URL or SHA-256.
  Future<bool> setExternalWordTimeline({
    required String id,
    required WordTimeline wordTimeline,
    required AyahTimeline ayahTimeline,
  }) async {
    if (!canAttachExternalWordTimeline(
      isExternalPlayback: _externalPlayback,
      playingExternalId: _playingExternalId,
      playingSurah: _playingSurah,
      durationMs: _player.player.duration?.inMilliseconds,
      requestedId: id,
      wordTimeline: wordTimeline,
    )) {
      return false;
    }
    final generation = _generation;
    await _positionSub?.cancel();
    if (generation != _generation ||
        !_externalPlayback ||
        _playingExternalId != id) {
      return false;
    }
    _timeline = ayahTimeline;
    _wordTimeline = wordTimeline;
    _currentWord = null;
    _currentAyah = null;
    await _player.seek(
      Duration(milliseconds: ayahTimeline.spans.first.startMs),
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

  /// Word timing is the most precise source while a word is active. An
  /// Ayah timeline can contain small boundary gaps (or be rounded differently)
  /// and must not erase the Ayah already identified by that exact word.
  @visibleForTesting
  static int? resolveSynchronizedAyah({
    required int? activeWordAyah,
    required int? timelineAyah,
  }) => activeWordAyah ?? timelineAyah;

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
      final timelineAyah = _externalPlayback
          ? timeline.ayahAt(ms)
          : timeline.followAt(ms, _currentAyah);
      final next = resolveSynchronizedAyah(
        activeWordAyah: word?.ayah,
        timelineAyah: timelineAyah,
      );
      final previousAyah = _currentAyah;
      if (next != _currentAyah) _currentAyah = next;
      final wordChanged = word?.key != previousWord?.key ||
          word?.occurrence != previousWord?.occurrence;
      if (next != previousAyah || wordChanged) notifyListeners();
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
    required Duration? initialPosition,
    required int startingAyah,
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
      await prefs.setInt(
        'quran_audio.last_position_ms',
        initialPosition?.inMilliseconds ?? 0,
      );
      await prefs.setInt('quran_audio.last_ayah', startingAyah);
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
    _timingLoading = false;
    _repeatAyah = false;
    _repeatSeekPending = false;
  }

  Future<WordTimeline?> _loadWordTimeline(
    String url, {
    required int surah,
    required String? audioUrl,
    required String? timingAudioUrl,
    required String? localPath,
    required int? audioMs,
    required bool cacheLocally,
  }) async {
    final localFile = localPath == null ? null : File(localPath);

    Future<WordTimeline?> parseAndVerify(Object? raw) async {
      final isMp3QuranV4 = url.contains('/word-timings');
      if (isMp3QuranV4) {
        final boundUrl = timingAudioUrl ?? audioUrl;
        if (boundUrl == null || audioMs == null) return null;
        final digest = localFile == null
            ? ''
            : (await sha256.bind(localFile.openRead()).first).toString();
        return WordTimeline.tryParseMp3QuranV4(
          raw,
          expectedSurah: surah,
          audioUrl: boundUrl,
          durationMs: audioMs,
          expectedAyahCount: surahMetaData[surah - 1].ayahs,
          audioSha256: digest,
        );
      }

      final timeline = WordTimeline.tryParse(raw, expectedSurah: surah);
      if (timeline == null) return null;
      final digest = localFile == null
          ? null
          : (await sha256.bind(localFile.openRead()).first).toString();
      return timeline.matchesRecording(
        expectedAudioUrl: audioUrl,
        expectedAudioSha256: digest,
        expectedDurationMs: audioMs,
        expectedAyahCount: surahMetaData[surah - 1].ayahs,
      )
          ? timeline
          : null;
    }

    // A downloaded recording keeps its approved word-timing payload beside
    // the audio. This is checked first so playback remains synchronized
    // without a network connection.
    if (cacheLocally && localFile != null) {
      final cached = await _wordTimingCache.read(localFile);
      if (cached != null) {
        final timeline = await parseAndVerify(cached);
        if (timeline != null) return timeline;
        await _wordTimingCache.remove(localFile);
      }
    }

    try {
      final response = await _dio.get<dynamic>(
        url,
        options: Options(
          responseType: ResponseType.json,
          connectTimeout: const Duration(seconds: 4),
          receiveTimeout: const Duration(seconds: 6),
        ),
      );
      final timeline = await parseAndVerify(response.data);
      if (timeline == null) return null;
      if (cacheLocally && localFile != null) {
        await _wordTimingCache.write(localFile, response.data);
      }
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
    // Migrate already-verified legacy timing rows into the durable cache so
    // they remain available even if the legacy table is later unavailable.
    final legacy = await _readCache(db, surah, audioMs);
    if (legacy != null) {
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
      db: db,
      surah: surah,
      kind: 'ayah',
      sourceKey: '',
    );
    final cachedSpans = AyahTimeline.parseSpans(cached);
    final cachedTimeline = cachedSpans == null
        ? null
        : AyahTimeline.tryCreate(
            cachedSpans,
            audioMs: audioMs,
            expectedAyahCount: surahMetaData[surah - 1].ayahs,
          );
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
      final timeline = AyahTimeline.tryCreate(
        spans,
        audioMs: audioMs,
        expectedAyahCount: surahMetaData[surah - 1].ayahs,
      );
      if (timeline == null) return null;
      await _writeTimingCache(
        db: db,
        surah: surah,
        kind: 'ayah',
        sourceKey: '',
        payload: [
          for (final span in timeline.spans)
            {
              'ayah': span.ayah,
              'start_time': span.startMs,
              'end_time': span.endMs,
            },
        ],
      );
      await _writeCache(db, surah, timeline.spans);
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
          surah,
          kind,
          sourceKey,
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
      // Cache writes must never interrupt recitation.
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
      return AyahTimeline.tryCreate(
        spans,
        audioMs: audioMs,
        expectedAyahCount: surahMetaData[surah - 1].ayahs,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeCache(Database db, int surah, List<AyahSpan> spans) async {
    await db.transaction((txn) async {
      await txn.delete(
        'quran_audio_verse_timing',
        where: 'reciter_id = ? AND surah = ?',
        whereArgs: [_reciterId, surah],
      );
      final batch = txn.batch();
      for (final span in spans) {
        batch.insert('quran_audio_verse_timing', {
          'reciter_id': _reciterId,
          'surah': surah,
          'ayah': span.ayah,
          'start_ms': span.startMs,
          'end_ms': span.endMs,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    });
  }
}
