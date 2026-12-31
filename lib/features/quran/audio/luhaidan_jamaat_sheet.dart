import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';

import '../data/surah_meta_data.dart';
import 'ayah_timeline.dart';
import 'quran_audio_controller.dart';
import 'quran_audio_player.dart';
import 'luhaidan_jamaat_repository.dart';
import 'luhaidan_taraweeh_alignment.dart';
import 'quran_audio_downloads.dart';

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
  final QuranAudioDownloads _downloads = QuranAudioDownloads();
  final Set<String> _downloadingIds = <String>{};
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

  Future<({int surahNumber, int startAyah, int endAyah})?> _selectPassage(
    LuhaidanJamaatEpisode episode,
  ) async {
    var selectedSurah = episode.surahNumber ?? 1;
    final startController = TextEditingController(text: episode.startAyah?.toString() ?? '1');
    final endController = TextEditingController(text: episode.endAyah?.toString() ?? '1');
    String? validationMessage;
    try {
      return await showDialog<({int surahNumber, int startAyah, int endAyah})>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, update) {
            final meta = surahMetaData[selectedSurah - 1];
            return AlertDialog(
              title: const Text('Choose the Quran passage'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'The recording title does not identify its passage. '
                      'Select the correct Surah and Ayah range before playback '
                      'so Noor does not guess or highlight the wrong text.',
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<int>(
                      initialValue: selectedSurah,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Surah',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (final item in surahMetaData)
                          DropdownMenuItem(
                            value: item.number,
                            child: Text(
                              '${item.number}. ${item.transliteration} · ${item.arabic}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        update(() {
                          selectedSurah = value;
                          final maximum = surahMetaData[value - 1].ayahs;
                          final start = (int.tryParse(startController.text) ?? 1).clamp(1, maximum);
                          startController.text = start.toString();
                          final end = (int.tryParse(endController.text) ?? start).clamp(start, maximum);
                          endController.text = end.toString();
                          validationMessage = null;
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: startController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'First Ayah',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: endController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Last Ayah',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text('This Surah contains ${meta.ayahs} Ayahs.',
                      style: Theme.of(dialogContext).textTheme.bodySmall),
                    if (validationMessage != null) ...[
                      const SizedBox(height: 8),
                      Text(validationMessage!,
                        style: TextStyle(color: Theme.of(dialogContext).colorScheme.error)),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    final start = int.tryParse(startController.text.trim());
                    final end = int.tryParse(endController.text.trim());
                    final maximum = surahMetaData[selectedSurah - 1].ayahs;
                    if (start == null || end == null || start < 1 || end < start || end > maximum) {
                      update(() => validationMessage =
                          'Enter a valid range from 1 to $maximum, with the last Ayah not before the first.');
                      return;
                    }
                    Navigator.pop(dialogContext, (
                      surahNumber: selectedSurah,
                      startAyah: start,
                      endAyah: end,
                    ));
                  },
                  child: const Text('Save passage'),
                ),
              ],
            );
          },
        ),
      );
    } finally {
      startController.dispose();
      endController.dispose();
    }
  }

  Future<LuhaidanJamaatEpisode?> _resolvePassage(
    LuhaidanJamaatEpisode episode, {
    bool chooseAgain = false,
  }) async {
    if (episode.hasQuranReference) return episode;
    final saved = await _alignmentStore.loadPassage(episode);
    if (saved != null && !chooseAgain) return saved;
    final selection = await _selectPassage(saved ?? episode);
    if (selection == null) return null;
    await _alignmentStore.saveManualPassage(
      episode,
      surahNumber: selection.surahNumber,
      startAyah: selection.startAyah,
      endAyah: selection.endAyah,
    );
    return episode.withQuranReference(
      surahNumber: selection.surahNumber,
      startAyah: selection.startAyah,
      endAyah: selection.endAyah,
    );
  }

  Future<void> _changePassage(LuhaidanJamaatEpisode episode) async {
    try {
      final updated = await _resolvePassage(episode, chooseAgain: true);
      if (updated != null && mounted) setState(() {});
    } catch (error) {
      if (mounted) _message('Could not save the selected passage: $error');
    }
  }

  String _downloadFileName(LuhaidanJamaatEpisode episode) {
    final digest = sha256.convert(utf8.encode(episode.id)).toString();
    return 'taraweeh_$digest.mp3';
  }

  Future<File?> _localFileFor(LuhaidanJamaatEpisode episode) async {
    final directory = await _downloads.audioDirectory();
    final file = File('${directory.path}/${_downloadFileName(episode)}');
    return await file.exists() ? file : null;
  }

  Future<void> _download(LuhaidanJamaatEpisode episode) async {
    if (_downloadingIds.contains(episode.id)) return;
    setState(() => _downloadingIds.add(episode.id));
    try {
      final existing = await _localFileFor(episode);
      if (existing != null) {
        _message('This recording is already available offline.');
        return;
      }
      await _downloads.download(
        source: episode.audioUrl,
        fileName: _downloadFileName(episode),
        onProgress: null,
      );
      _message('Recording downloaded. It is ready for offline playback.');
    } catch (error) {
      _message('Could not download this recording: $error');
    } finally {
      if (mounted) setState(() => _downloadingIds.remove(episode.id));
    }
  }

  Future<void> _play(LuhaidanJamaatEpisode episode) async {
    try {
      final passage = await _resolvePassage(episode);
      if (passage == null || !mounted) return;
      final timeline = await _alignmentStore.load(passage);
      final localFile = await _localFileFor(passage);
      if (timeline == null) {
        await _audio.playExternal(
          id: passage.id,
          title: passage.title,
          audioUrl: passage.audioUrl.toString(),
          artist: 'Sheikh Muhammad Al-Luhaidan · Jamaat & Taraweeh',
          reciterId: 'mp3quran:luhaidan',
          surah: passage.surahNumber,
          startAyah: passage.startAyah,
          localFilePath: localFile?.path,
        );
        if (!mounted) return;
        unawaited(context.push(
          '/quran/surah/${passage.surahNumber}?ayah=${passage.startAyah}',
        ));
        await _calibrate(passage, playbackAlreadyStarted: true);
        return;
      }
      await _audio.playExternal(
        id: passage.id,
        title: passage.title,
        audioUrl: passage.audioUrl.toString(),
        artist: 'Sheikh Muhammad Al-Luhaidan · Jamaat & Taraweeh',
        reciterId: 'mp3quran:luhaidan',
        surah: passage.surahNumber,
        startAyah: passage.startAyah,
        ayahTimeline: timeline,
        localFilePath: localFile?.path,
      );
      if (!mounted) return;
      await context.push(
        '/quran/surah/${passage.surahNumber}?ayah=${passage.startAyah}',
      );
    } catch (error) {
      if (mounted) _message('Could not play this recording: $error');
    }
  }

  Future<void> _calibrate(
    LuhaidanJamaatEpisode episode, {
    bool playbackAlreadyStarted = false,
  }) async {
    if (_calibratingId != null) return;
    setState(() => _calibratingId = episode.id);
    try {
      final passage = await _resolvePassage(episode);
      if (passage == null || !mounted) return;
      if (!playbackAlreadyStarted) {
        final localFile = await _localFileFor(passage);
        await _audio.playExternal(
          id: passage.id,
          title: passage.title,
          audioUrl: passage.audioUrl.toString(),
          artist: 'Sheikh Muhammad Al-Luhaidan · Jamaat & Taraweeh',
          reciterId: 'mp3quran:luhaidan',
          surah: passage.surahNumber,
          startAyah: passage.startAyah,
          localFilePath: localFile?.path,
        );
        if (mounted) {
          unawaited(context.push(
            '/quran/surah/${passage.surahNumber}?ayah=${passage.startAyah}',
          ));
        }
      }
      final player = QuranAudioPlayer.instance.player;
      if (player.duration == null) {
        try {
          await player.durationStream
              .firstWhere((duration) => duration != null)
              .timeout(const Duration(seconds: 15));
        } catch (_) {}
      }
      if (!mounted) return;
      final marks = <int>[];
      var nextAyah = passage.startAyah!;
      String? calibrationError;
      final saved = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, update) {
            final lastAyah = passage.endAyah!;
            final isFinishing = marks.length == lastAyah - passage.startAyah! + 1;
            return AlertDialog(
              title: Text('Sync ${surahMetaData[passage.surahNumber! - 1].transliteration}'),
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
                      Text('Selected passage: Ayahs ${passage.startAyah}–$lastAyah'),
                      const SizedBox(height: 10),
                      Text(isFinishing
                          ? 'Let the final Ayah finish, then mark the end of the passage.'
                          : 'Listen until Sheikh Al-Luhaidan begins Ayah $nextAyah, then mark its start.'),
                      const SizedBox(height: 10),
                      Text('Audio position: $clock'),
                      if (marks.isNotEmpty)
                        Text('${marks.length} of ${lastAyah - passage.startAyah! + 1} Ayah starts marked.'),
                      if (calibrationError != null) ...[
                        const SizedBox(height: 8),
                        Text(calibrationError!,
                          style: TextStyle(color: Theme.of(context).colorScheme.error)),
                      ],
                      const SizedBox(height: 10),
                      const Text(
                        'These marks are saved for this exact Taraweeh episode. They are not copied from the separate studio recitation.',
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
                      update(() => calibrationError = 'Finish after the last Ayah has ended.');
                      return;
                    }
                    final spans = <AyahSpan>[
                      for (var i = 0; i < marks.length; i++)
                        AyahSpan(
                          passage.startAyah! + i,
                          marks[i],
                          i + 1 < marks.length ? marks[i + 1] : positionMs,
                        ),
                    ];
                    final durationMs = player.duration?.inMilliseconds ??
                        passage.duration?.inMilliseconds ?? positionMs;
                    try {
                      await _alignmentStore.save(passage, spans: spans, durationMs: durationMs);
                      if (dialogContext.mounted) Navigator.pop(dialogContext, true);
                    } catch (error) {
                      update(() => calibrationError = '$error');
                    }
                  },
                  icon: Icon(isFinishing ? Icons.check_rounded : Icons.flag_rounded),
                  label: Text(isFinishing ? 'Finish sync' : 'Mark Ayah $nextAyah'),
                ),
              ],
            );
          },
        ),
      );
      if (saved == true && mounted) {
        final timeline = await _alignmentStore.load(passage);
        if (timeline == null) {
          throw StateError('Saved Ayah timing could not be reloaded.');
        }
        final activated = await _audio.setExternalAyahTimeline(
          id: passage.id,
          timeline: timeline,
        );
        if (!activated) {
          throw StateError(
            'The recording stopped or changed before synchronization was activated. Replay it and calibrate again.',
          );
        }
        _message('Ayah sync timings saved. The Quran reader will now follow this recording.');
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
    if (!episode.hasQuranReference) return 'Select Surah and Ayah range';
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
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 5),
                Text(
                  'Published Jamaat and Taraweeh recordings attributed to Sheikh Muhammad Al-Luhaidan.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 6),
                Text(
                  'When a recording title does not identify its passage, choose its Surah and Ayah range manually. Noor then opens that passage; each recording needs a one-time timing calibration before live Ayah highlighting is enabled. Tap the timer to set up or recalibrate a recording; Play starts setup automatically when needed.',
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 6),
                Text(
                  'Download recordings for offline playback. Noor saves them in its private app storage; no shared-storage permission is needed.',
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
                          const Text('Could not load the Taraweeh recordings.', textAlign: TextAlign.center),
                          const SizedBox(height: 8),
                          Text(snapshot.error.toString(), textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: () => setState(() => _episodes = _repository.fetchEpisodes(refresh: true)),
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
                      return FutureBuilder<LuhaidanJamaatEpisode?>(
                        future: _alignmentStore.loadPassage(episode),
                        builder: (context, passageSnapshot) {
                          final passage = passageSnapshot.data;
                          return FutureBuilder<AyahTimeline?>(
                            future: passage == null
                                ? Future<AyahTimeline?>.value(null)
                                : _alignmentStore.load(passage),
                            builder: (context, alignmentSnapshot) {
                              final isSynced = alignmentSnapshot.data != null;
                              final isCurrent = _audio.isExternalPlayback &&
                                  _audio.playingTitle == episode.title;
                              return ListTile(
                                leading: CircleAvatar(
                                  child: Icon(isCurrent ? Icons.graphic_eq_rounded : Icons.mosque_rounded),
                                ),
                                title: Text(episode.title),
                                subtitle: Text(
                                  '${_passageLabel(passage ?? episode)}\n'
                                  '${_formatDate(episode.publishedAt)} · '
                                  '${_formatDuration(episode.duration)} · '
                                  '${isSynced ? 'Ayah sync ready' : passage != null ? 'Ayah sync needs setup' : 'Passage selection needed'}',
                                ),
                                isThreeLine: true,
                                trailing: Wrap(
                                  spacing: 2,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    if (_downloadingIds.contains(episode.id))
                                      const Padding(
                                        padding: EdgeInsets.all(12),
                                        child: SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(strokeWidth: 2),
                                        ),
                                      )
                                    else
                                      IconButton(
                                        tooltip: 'Download for offline playback',
                                        onPressed: _calibratingId != null
                                            ? null
                                            : () => _download(episode),
                                        icon: const Icon(Icons.download_for_offline_outlined),
                                      ),
                                    if (passage != null && !episode.hasQuranReference)
                                      IconButton(
                                        tooltip: 'Change selected passage',
                                        onPressed: _calibratingId != null
                                            ? null
                                            : () => _changePassage(episode),
                                        icon: const Icon(Icons.edit_outlined),
                                      ),
                                    IconButton(
                                      tooltip: isSynced
                                          ? 'Recalibrate Ayah sync'
                                          : passage == null
                                              ? 'Choose passage and calibrate'
                                              : 'Calibrate Ayah sync',
                                      onPressed: _calibratingId != null
                                          ? null
                                          : () => _calibrate(episode),
                                      icon: Icon(isSynced ? Icons.sync_rounded : Icons.timer_outlined),
                                    ),
                                    StreamBuilder<PlayerState>(
                                      stream: QuranAudioPlayer.instance.player.playerStateStream,
                                      builder: (context, playerSnapshot) {
                                        final isPlaying = isCurrent && (playerSnapshot.data?.playing ?? false);
                                        return IconButton.filledTonal(
                                          tooltip: isCurrent ? (isPlaying ? 'Pause' : 'Resume') : 'Play',
                                          onPressed: _calibratingId != null
                                              ? null
                                              : () {
                                                  if (isCurrent) {
                                                    _audio.togglePlay();
                                                  } else {
                                                    _play(episode);
                                                  }
                                                },
                                          icon: Icon(isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              );
                            },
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
