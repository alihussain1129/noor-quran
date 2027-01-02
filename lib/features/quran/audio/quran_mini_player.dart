import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import '../data/surah_meta_data.dart';
import '../../../core/localization/generated/app_localizations.dart';
import 'quran_audio_controller.dart';
import 'quran_audio_player.dart';

String formatClock(Duration value) {
  final total = value.inSeconds < 0 ? 0 : value.inSeconds;
  final hours = total ~/ 3600;
  final minutes = (total % 3600) ~/ 60;
  final seconds = total % 60;
  String two(int v) => v.toString().padLeft(2, '0');
  return hours > 0
      ? '$hours:${two(minutes)}:${two(seconds)}'
      : '${two(minutes)}:${two(seconds)}';
}

/// Persistent recitation player shown at the bottom of the reader while a
/// Surah is playing. Hidden when nothing is playing.
class QuranMiniPlayer extends StatelessWidget {
  const QuranMiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final audio = QuranAudioController.instance;
    return ListenableBuilder(
      listenable: audio,
      builder: (context, _) {
        if (audio.playingSurah == null) return const SizedBox.shrink();
        return _MiniPlayerPanel(audio: audio);
      },
    );
  }
}

class _MiniPlayerPanel extends StatefulWidget {
  const _MiniPlayerPanel({required this.audio});

  final QuranAudioController audio;

  @override
  State<_MiniPlayerPanel> createState() => _MiniPlayerPanelState();
}

class _MiniPlayerPanelState extends State<_MiniPlayerPanel> {
  double? _dragMs;

  QuranAudioPlayer get _player => QuranAudioPlayer.instance;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final audio = widget.audio;
    final color = theme.colorScheme.primary;
    final surah = audio.playingSurah!;
    final ayah = audio.currentAyah;
    final title = audio.isExternalPlayback
        ? '${audio.playingTitle ?? 'Jamaat recitation'}'
            '${ayah == null ? '' : ' · Ayah $ayah'}'
        : '${surahMetaData[surah - 1].english}'
            '${ayah == null ? '' : ' · Ayah $ayah'}';

    return Material(
      color: theme.colorScheme.surface,
      elevation: 10,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: theme.textTheme.labelLarge,
              ),
              if (audio.playbackError != null)
                Text(
                  'Playback failed. Check your connection or try the downloaded recording again.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              if (!audio.isExternalPlayback && audio.timingLoading)
                Text(
                  AppLocalizations.of(context).quranTimingLoading,
                  style: theme.textTheme.labelSmall,
                )
              else if (!audio.isExternalPlayback && !audio.hasTiming)
                Text(
                  AppLocalizations.of(context).quranTimingUnavailable,
                  style: theme.textTheme.labelSmall,
                ),
              if (audio.wordTimeline != null)
                Text(
                  AppLocalizations.of(context).quranWordTimingNotice,
                  style: theme.textTheme.labelSmall,
                ),
              if (audio.currentWord?.isTimingUncertain == true)
                Text(
                  'This word timing needs review',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: const Color(0xFF9A6500),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              StreamBuilder<Duration?>(
                stream: _player.durationStream,
                builder: (context, durationSnap) {
                  final duration = durationSnap.data ?? Duration.zero;
                  final max = duration.inMilliseconds.toDouble();
                  return StreamBuilder<Duration>(
                    stream: _player.positionStream,
                    builder: (context, positionSnap) {
                      final position = positionSnap.data ?? Duration.zero;
                      final shown =
                          (_dragMs ?? position.inMilliseconds.toDouble()).clamp(
                            0.0,
                            max > 0 ? max : 1.0,
                          );
                      return Row(
                        children: [
                          Text(
                            formatClock(Duration(milliseconds: shown.round())),
                            style: theme.textTheme.bodySmall,
                          ),
                          Expanded(
                            child: Slider(
                              value: shown,
                              max: max > 0 ? max : 1,
                              onChanged: max <= 0
                                  ? null
                                  : (v) => setState(() => _dragMs = v),
                              onChangeEnd: (v) async {
                                await _player.seek(
                                  Duration(milliseconds: v.round()),
                                );
                                if (mounted) setState(() => _dragMs = null);
                              },
                            ),
                          ),
                          Text(
                            formatClock(duration),
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
              StreamBuilder<PlayerState>(
                stream: _player.playerStateStream,
                builder: (context, snap) {
                  final playing = snap.data?.playing ?? false;
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _SkipButton(
                        forward: false,
                        onPressed: () =>
                            audio.skipBy(const Duration(seconds: -15)),
                      ),
                      IconButton(
                        tooltip: 'Previous Ayah',
                        iconSize: 32,
                        onPressed: audio.hasTiming ? audio.previousAyah : null,
                        icon: const Icon(Icons.skip_previous_rounded),
                      ),
                      IconButton.filled(
                        tooltip: playing ? 'Pause' : 'Resume',
                        iconSize: 36,
                        style: IconButton.styleFrom(
                          backgroundColor: color,
                          foregroundColor: theme.colorScheme.onPrimary,
                          padding: const EdgeInsets.all(14),
                        ),
                        onPressed: audio.togglePlay,
                        icon: Icon(
                          playing
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Next Ayah',
                        iconSize: 32,
                        onPressed: audio.hasTiming ? audio.nextAyah : null,
                        icon: const Icon(Icons.skip_next_rounded),
                      ),
                      _SkipButton(
                        forward: true,
                        onPressed: () =>
                            audio.skipBy(const Duration(seconds: 15)),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SkipButton extends StatelessWidget {
  const _SkipButton({required this.forward, required this.onPressed});

  final bool forward;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: forward ? 'Forward 15 seconds' : 'Back 15 seconds',
      onPressed: onPressed,
      icon: Stack(
        alignment: Alignment.center,
        children: [
          Icon(
            forward ? Icons.rotate_right_rounded : Icons.rotate_left_rounded,
            size: 34,
          ),
          const Padding(
            padding: EdgeInsets.only(top: 3),
            child: Text(
              '15',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}
