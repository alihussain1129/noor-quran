import 'dart:async';

import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

/// Shared playback engine for Quran recitation.
/// No recitation source is configured until a verified catalog is selected.
class QuranAudioPlayer {
  QuranAudioPlayer._();
  static final QuranAudioPlayer instance = QuranAudioPlayer._();

  final AudioPlayer _player = AudioPlayer();

  late final Stream<Duration> _positionStream = _player
      .createPositionStream(
        steps: 800,
        minPeriod: const Duration(milliseconds: 50),
        maxPeriod: const Duration(milliseconds: 200),
      )
      .asBroadcastStream();

  AudioPlayer get player => _player;
  Stream<PlayerState> get playerStateStream => _player.playerStateStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<Duration> get positionStream => _positionStream;

  /// Loads the file and starts playback. AudioPlayer.play() only completes
  /// when playback is paused, stopped or finished, so it must not be awaited
  /// here; callers need to continue as soon as playback has started.
  Future<void> playFile(
    String path, {
    required String mediaId,
    required String title,
    required String artist,
  }) async {
    await _player.setAudioSource(
      AudioSource.uri(
        Uri.file(path),
        tag: MediaItem(
          id: mediaId,
          album: 'Noor Quran',
          title: title,
          artist: artist,
        ),
      ),
    );
    _startPlayback();
  }

  Future<void> playUrl(
    Uri uri, {
    required String mediaId,
    required String title,
    required String artist,
  }) async {
    await _player.setAudioSource(
      AudioSource.uri(
        uri,
        tag: MediaItem(
          id: mediaId,
          album: 'Noor Quran',
          title: title,
          artist: artist,
        ),
      ),
    );
    _startPlayback();
  }

  void _startPlayback() {
    unawaited(_player.play().catchError((Object _) {}));
  }

  Future<void> pause() => _player.pause();
  Future<void> seek(Duration position) => _player.seek(position);
  Future<void> stop() => _player.stop();

  Future<void> dispose() => _player.dispose();
}
