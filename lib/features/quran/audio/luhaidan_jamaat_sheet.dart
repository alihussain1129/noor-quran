import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import 'quran_audio_controller.dart';
import 'quran_audio_player.dart';
import 'luhaidan_jamaat_repository.dart';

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
  final QuranAudioController _audio = QuranAudioController.instance;
  late Future<List<LuhaidanJamaatEpisode>> _episodes;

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

  Future<void> _play(LuhaidanJamaatEpisode episode) async {
    try {
      await _audio.playExternal(
        id: episode.id,
        title: episode.title,
        audioUrl: episode.audioUrl.toString(),
        artist: 'Sheikh Muhammad Al-Luhaidan · Jamaat & Taraweeh',
        reciterId: 'mp3quran:luhaidan',
      );
      if (mounted) setState(() {});
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not play this recording: $error')),
      );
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
                  'Published Ramadan 1447 AH recordings from Sheikh Muhammad Al-Luhaidan.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 6),
                Text(
                  'Streaming from the creator’s public podcast feed. Offline downloads are not enabled because separate storage permission has not been confirmed.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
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
                      final isCurrent = _audio.isExternalPlayback &&
                          _audio.playingTitle == episode.title;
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
                          '${_formatDate(episode.publishedAt)} · '
                          '${_formatDuration(episode.duration)}',
                        ),
                        trailing: StreamBuilder<PlayerState>(
                          stream: QuranAudioPlayer
                              .instance.player.playerStateStream,
                          builder: (context, playerSnapshot) {
                            final isPlaying =
                                isCurrent && (playerSnapshot.data?.playing ?? false);
                            return IconButton.filledTonal(
                              tooltip: isCurrent
                                  ? (isPlaying ? 'Pause' : 'Resume')
                                  : 'Play',
                              onPressed: () {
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
