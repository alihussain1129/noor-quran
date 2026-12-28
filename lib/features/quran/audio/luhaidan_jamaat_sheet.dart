import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';

import '../data/surah_meta_data.dart';
import 'ayah_timeline.dart';
import 'quran_audio_controller.dart';
import 'quran_audio_player.dart';
import 'luhaidan_jamaat_repository.dart';
import 'luhaidan_taraweeh_alignment.dart';

Future<void> showLuhaidanJamaatSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => const _LuhaidanJamaatSheet(),
  );
}

class _LuhaidanJamaatSheet extends StatefulWidget {
  const _LuhaidanJamaatSheet();

  @override
  State<_LuhaidanJamaatSheet> createState() => _LuhaidanJamaatSheetState();
}

class _LuhaidanJamaatSheetState extends State<_LuhaidanJamaatSheet> {
  final LuhaidanJamaatRepository _repository = LuhaidanJamaatRepository();
  final LuhaidanTaraweehAlignmentStore _alignmentStore =
      LuhaidanTaraweehAlignmentStore();
  final QuranAudioController _audio = QuranAudioController.instance;
  late Future<List<LuhaidanJamaatEpisode>> _episodes;
  String? _calibratingId;

  @override
  void initState() {
    super.initState();
    _episodes = _repository.fetchEpisodes();
  }

  Future<void> _refresh() async {
    final next = _repository.fetchEpisodes(refresh: true);
    setState(() => _episodes = next);
    await next;
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _play(LuhaidanJamaatEpisode episode) async {
    try {
      final durationMs = QuranAudioPlayer.instance.player.duration?.inMilliseconds;
      final timeline = await _alignmentStore.load(
        episode,
        actualDurationMs: durationMs,
      );
      await _audio.playExternal(
        id: episode.id,
        title: episode.title,
        audioUrl: episode.audioUrl.toString(),
        artist: 'Sheikh Muhammad Al-Luhaidan · Jamaat & Taraweeh',
        reciterId: 'mp3quran:luhaidan',
        surah: episode.surahNumber,
        startAyah: episode.startAyah,
        ayahTimeline: timeline,
      );
      if (!mounted) return;
      if (episode.hasQuranReference) {
        if (timeline == null) {
          _message(
            'The publisher identifies the Quran passage, but this exact recording needs one-time Ayah timing calibration before automatic highlighting.',
          );
        }
        await context.push(
          '/quran/surah/${episode.surahNumber}?ayah=${episode.startAyah}',
        );
      } else {
        _message(
          'This recording is playing. The publisher did not supply a clear Surah and Ayah range, so Quran highlighting is disabled rather than guessed.',
        );
      }
    } catch (error) {
      if (mounted) _message('Could not play this recording: $error');
    }
  }

  Future<void> _calibrate(LuhaidanJamaatEpisode episode) async {
    if (!episode.hasQuranReference) {
      _message('This episode has no unambiguous publisher-supplied Ayah range.');
      return;
    }
    if (_calibratingId != null) return;
    setState(() => _calibratingId = episode.id);
    try {
      await _audio.playExternal(
        id: episode.id,
        title: episode.title,
        audioUrl: episode.audioUrl.toString(),
        artist: 'Sheikh Muhammad Al-Luhaidan · Jamaat & Taraweeh',
        reciterId: 'mp3quran:luhaidan',
        surah: episode.surahNumber,
        startAyah: episode.startAyah,
      );
      final player = QuranAudioPlayer.instance.player;
      if (player.duration == null) {
        try {
          await player.durationStream
              .firstWhere((duration) => duration != null)
              .timeout(const Duration(seconds: 15));
        } catch (_) {
          // The episode's published duration remains a fallback.
        }
      }

      final marks = <int>[];
      var nextAyah = episode.startAyah!;
      String? calibrationError;
      final saved = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, update) {
            final lastAyah = episode.endAyah!;
            final isFinishing = marks.length == lastAyah - episode.startAyah! + 1;
            return AlertDialog(
              title: Text('Sync ${surahMetaData[episode.surahNumber! - 1].transliteration}'),
              content: StreamBuilder<Duration>(
                stream: player.positionStream,
                builder: (context, snapshot) {
                  final position = snapshot.data ?? player.position;
                  final seconds = position.inSeconds;
                  final clock = '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Publisher passage: Ayahs ${episode.startAyah}–$lastAyah'),
                      const SizedBox(height: 10),
                      Text(
                        isFinishing
                            ? 'Let the final Ayah finish, then mark the end of the passage.'
                            : marks.isEmpty
                                ? 'Listen until Sheikh Al-Luhaidan begins Ayah $nextAyah, then mark its start.'
                                : 'Listen until Ayah $nextAyah begins, then mark its start.',
                      ),
                      const SizedBox(height: 10),
                      Text('Audio position: $clock'),
                      if (marks.isNotEmpty)
                        Text('${marks.length} of ${lastAyah - episode.startAyah! + 1} Ayah starts marked.'),
                      if (calibrationError != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          calibrationError!,
                          style: TextStyle(color: Theme.of(context).colorScheme.error),
                        ),
                      ],
                      const SizedBox(height: 10),
                      const Text(
                        'These marks are saved for this exact Taraweeh episode. They are not copied from Al-Luhaidan’s separate studio Surah recordings.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                  );
                },
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancel'),
                ),
                FilledButton.icon(
                  onPressed: () async {
                    final positionMs = player.position.inMilliseconds;
                    if (!isFinishing) {
                      if (marks.isNotEmpty && positionMs <= marks.last) {
                        update(() => calibrationError =
                            'The next mark must be later than the previous mark.');
                        return;
                      }
                      marks.add(positionMs);
                      if (nextAyah <= lastAyah) nextAyah++;
                      update(() => calibrationError = null);
                      return;
                    }

                    if (positionMs <= marks.last) {
                      update(() => calibrationError =
                          'Finish after the last Ayah has ended.');
                      return;
                    }
                    final spans = <AyahSpan>[
                      for (var i = 0; i < marks.length; i++)
                        AyahSpan(
                          episode.startAyah! + i,
                          marks[i],
                          i + 1 < marks.length ? marks[i + 1] : positionMs,
                        ),
                    ];
                    final durationMs =
                        player.duration?.inMilliseconds ??
                        episode.duration?.inMilliseconds ??
                        positionMs;
                    try {
                      await _alignmentStore.save(
                        episode,
                        spans: spans,
                        durationMs: durationMs,
                      );
                      if (dialogContext.mounted) {
                        Navigator.pop(dialogContext, true);
                      }
                    } catch (error) {
                      update(() => calibrationError = '$error');
                    }
                  },
                  icon: Icon(isFinishing ? Icons.check_rounded : Icons.flag_rounded),
                  label: Text(
                    isFinishing
                        ? 'Finish sync'
                        : marks.isEmpty
                            ? 'Mark Ayah $nextAyah'
                            : 'Mark Ayah $nextAyah',
                  ),
                ),
              ],
            );
          },
        ),
      );

      if (saved == true && mounted) {
        _message('Exact Ayah timings saved for this Taraweeh recording.');
        await _play(episode);
      }
    } catch (error) {
      if (mounted) _message('Could not calibrate this recording: $error');
    } finally {
      if (mounted) setState(() => _calibratingId = null);
    }
  }

  String _formatDuration(Duration? duration) {
    if (duration == null) return 'Duration not supplied';
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'Date not supplied';
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  String _passageLabel(LuhaidanJamaatEpisode episode) {
    if (!episode.hasQuranReference) {
      return 'Surah/Ayah range not supplied';
    }
    final meta = surahMetaData[episode.surahNumber! - 1];
    final range = episode.startAyah == episode.endAyah
        ? 'Ayah ${episode.startAyah}'
        : 'Ayahs ${episode.startAyah}–${episode.endAyah}';
    return '${meta.transliteration} · $range';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FractionallySizedBox(
      heightFactor: 0.92,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Al-Luhaidan · Jamaat & Taraweeh',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Authentic published Taraweeh recitations from Sheikh Muhammad Al-Luhaidan.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 6),
                Text(
                  'Where the publisher names the Surah and Ayah range, Noor opens that Quran passage. Each recording needs its own exact timing marks before automatic Ayah highlighting is enabled.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Streaming from the public podcast feed. Offline downloads are not enabled because separate storage permission has not been confirmed.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<LuhaidanJamaatEpisode>>(
              future: _episodes,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.cloud_off_rounded, size: 36),
                          const SizedBox(height: 12),
                          const Text(
                            'Could not load the Taraweeh recordings.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            snapshot.error.toString(),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: () => setState(
                              () => _episodes = _repository.fetchEpisodes(
                                refresh: true,
                              ),
                            ),
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('Try again'),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                final episodes = snapshot.data ?? const [];
                return RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                    itemCount: episodes.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final episode = episodes[index];
                      return FutureBuilder<AyahTimeline?>(
                        future: _alignmentStore.load(episode),
                        builder: (context, alignmentSnapshot) {
                          final isSynced = alignmentSnapshot.data != null;
                          final isCurrent = _audio.isExternalPlayback &&
                              _audio.playingTitle == episode.title;
                          final passage = _passageLabel(episode);
                          return ListTile(
                            leading: CircleAvatar(
                              child: Icon(
                                isCurrent
                                    ? Icons.graphic_eq_rounded
                                    : Icons.mosque_rounded,
                              ),
                            ),
                            title: Text(episode.title),
                            subtitle: Text(
                              '$passage\n${_formatDate(episode.publishedAt)} · '
                              '${_formatDuration(episode.duration)} · '
                              '${isSynced ? 'Ayah sync ready' : episode.hasQuranReference ? 'Ayah sync needs setup' : 'No verified passage range'}',
                            ),
                            isThreeLine: true,
                            trailing: Wrap(
                              spacing: 2,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                if (episode.hasQuranReference)
                                  IconButton(
                                    tooltip: isSynced
                                        ? 'Recalibrate Ayah sync'
                                        : 'Calibrate Ayah sync',
                                    onPressed: _calibratingId != null
                                        ? null
                                        : () => _calibrate(episode),
                                    icon: Icon(
                                      isSynced
                                          ? Icons.sync_rounded
                                          : Icons.timer_outlined,
                                    ),
                                  ),
                                StreamBuilder<PlayerState>(
                                  stream: QuranAudioPlayer
                                      .instance.player.playerStateStream,
                                  builder: (context, playerSnapshot) {
                                    final isPlaying = isCurrent &&
                                        (playerSnapshot.data?.playing ?? false);
                                    return IconButton.filledTonal(
                                      tooltip: isCurrent
                                          ? (isPlaying ? 'Pause' : 'Resume')
                                          : 'Play',
                                      onPressed: _calibratingId != null
                                          ? null
                                          : () {
                                              if (isCurrent) {
                                                _audio.togglePlay();
                                              } else {
                                                _play(episode);
                                              }
                                            },
                                      icon: Icon(
                                        isPlaying
                                            ? Icons.pause_rounded
                                            : Icons.play_arrow_rounded,
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          );
                        },
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
