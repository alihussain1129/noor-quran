import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../../core/content/content_registry_repository.dart';
import '../../../core/content/content_providers.dart';
import '../data/quran_providers.dart';
import '../data/surah_meta_data.dart';
import 'ayah_timeline.dart';
import 'quran_audio_controller.dart';
import 'quran_audio_player.dart';
import 'quran_audio_downloads.dart';
import 'luhaidan_jamaat_repository.dart';
import 'luhaidan_taraweeh_alignment.dart';
import 'luhaidan_taraweeh_online_matcher.dart';
import 'word_timeline.dart';

Future<void> showLuhaidanJamaatSheet(
  BuildContext context, {
  required void Function(int surah, int startAyah, int endAyah, String episodeId) onPlaybackStarted,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _LuhaidanJamaatSheet(
      onPlaybackStarted: onPlaybackStarted,
    ),
  );
}

class _LuhaidanJamaatSheet extends ConsumerStatefulWidget {
  const _LuhaidanJamaatSheet({required this.onPlaybackStarted});

  final void Function(int surah, int startAyah, int endAyah, String episodeId) onPlaybackStarted;

  @override
  ConsumerState<_LuhaidanJamaatSheet> createState() => _LuhaidanJamaatSheetState();
}

class _LuhaidanJamaatSheetState extends ConsumerState<_LuhaidanJamaatSheet> {
  final LuhaidanJamaatRepository _repository = LuhaidanJamaatRepository();
  final LuhaidanTaraweehAlignmentStore _alignmentStore =
      LuhaidanTaraweehAlignmentStore();
  final LuhaidanTaraweehOnlineMatcher _onlineMatcher =
      LuhaidanTaraweehOnlineMatcher();
  final QuranAudioController _audio = QuranAudioController.instance;
  final QuranAudioDownloads _downloads = QuranAudioDownloads();
  final Map<String, double> _downloadProgress = {};
  final Set<String> _downloading = {};
  bool _downloadingAll = false;
  late Future<List<LuhaidanJamaatEpisode>> _episodes;
  String? _calibratingId;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _audio.addListener(_onAudioChanged);
    _episodes = _repository.fetchEpisodes();
  }

  @override
  void dispose() {
    _audio.removeListener(_onAudioChanged);
    _onlineMatcher.dispose();
    super.dispose();
  }

  void _onAudioChanged() {
    if (!mounted) return;
    final playbackError = _audio.playbackError;
    if (playbackError != null && _audio.isExternalPlayback) {
      _audio.clearPlaybackError();
      _message('Taraweeh playback failed. Check the recording or download it again.');
    }
  }

  Future<void> _refresh() async {
    final next = _repository.fetchEpisodes(refresh: true);
    setState(() => _episodes = next);
    await next;
  }

  String _fileName(LuhaidanJamaatEpisode episode) =>
      LuhaidanJamaatEpisode.offlineFileNameFor(episode);

  Future<File?> _localFile(LuhaidanJamaatEpisode episode) async {
    final dir = await _downloads.audioDirectory();
    final file = File('${dir.path}/${_fileName(episode)}');
    if (!await file.exists() || await file.length() == 0) return null;
    final header = await file.openRead(0, 12).fold<List<int>>(
      <int>[],
      (bytes, chunk) => bytes..addAll(chunk),
    );
    return QuranAudioDownloads.hasSupportedAudioHeader(header) ? file : null;
  }

  String _downloadErrorMessage(Object error) {
    if (error is DioException) {
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        return 'The download timed out. Check your connection and try again.';
      }
      final status = error.response?.statusCode;
      if (status != null) {
        return 'The recording server returned an error ($status). Please try again later.';
      }
      return 'Could not connect to the recording server. Check your connection and try again.';
    }
    if (error is StateError) {
      return 'The server did not provide a supported audio recording. Please try again later.';
    }
    return 'Could not download this recording. Please try again.';
  }

  Future<bool> _wordTimingStorageApproved() async {
    try {
      final entries = await ContentRegistryRepository(
        ref.read(databaseProvider),
      ).entries();
      final source = entries.where(
        (entry) => entry.source.id == 'luhaidan_word_timings',
      );
      final licence = source.isEmpty ? null : source.first.licence;
      return licence?.status.dbValue == 'verified' &&
          licence?.offlineStorageAllowed == true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _podcastOfflineStorageApproved() async {
    try {
      final entries = await ContentRegistryRepository(
        ref.read(databaseProvider),
      ).entries();
      final source = entries.where(
        (entry) => entry.source.id == 'luhaidan_taraweeh_podcast',
      );
      final licence = source.isEmpty ? null : source.first.licence;
      return licence?.status.dbValue == 'verified' &&
          licence?.offlineStorageAllowed == true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _download(
    LuhaidanJamaatEpisode episode, {
    bool showSuccess = true,
    bool showFailure = true,
  }) async {
    if (_downloading.contains(episode.id)) return false;
    final approved = await _podcastOfflineStorageApproved();
    if (!approved) {
      if (mounted && showFailure) {
        _message(
          "Offline downloads are disabled until the project owner clears this podcast's offline-storage permission. Streaming remains available.",
        );
      }
      return false;
    }
    if (!mounted) return false;
    setState(() {
      _downloading.add(episode.id);
      _downloadProgress[episode.id] = 0;
    });
    try {
      await _downloads.download(
        source: episode.audioUrl,
        fileName: _fileName(episode),
        onProgress: (received, total) {
          if (!mounted || total <= 0) return;
          setState(() => _downloadProgress[episode.id] =
              (received / total).clamp(0.0, 1.0));
        },
      );
      if (mounted && showSuccess) {
        _message('Downloaded for offline listening: ${episode.title}');
      }
      return true;
    } catch (error) {
      // A completed destination remains usable even if post-download backup
      // cleanup failed. Verify the actual audio file before reporting an error.
      File? completedFile;
      try {
        completedFile = await _localFile(episode);
      } catch (_) {
        // Report the original download failure below.
      }
      if (completedFile != null) {
        if (mounted && showSuccess) {
          _message('Downloaded for offline listening: ${episode.title}');
        }
        return true;
      }
      if (mounted && showFailure) {
        _message(_downloadErrorMessage(error));
      }
      return false;
    } finally {
      if (mounted) {
        setState(() {
          _downloading.remove(episode.id);
          _downloadProgress.remove(episode.id);
        });
      }
    }
  }

  Future<void> _deleteDownload(LuhaidanJamaatEpisode episode) async {
    File? file;
    try {
      file = await _localFile(episode);
    } catch (_) {
      _message('Could not inspect this offline recording. Try again.');
      return;
    }
    if (file == null || !mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove offline recording?'),
        content: Text(
          'Remove “${episode.title}” from this device? You can download it again later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      if (_audio.isExternalPlayback &&
          _audio.playingExternalId == episode.id) {
        await _audio.stop();
      }
      await _downloads.remove(file);
      if (mounted) {
        setState(() {});
        _message('Offline recording removed. You can stream or download it again.');
      }
    } catch (_) {
      if (mounted) {
        _message('Could not remove this offline recording. Please try again.');
      }
    }
  }

  Future<void> _downloadAll(List<LuhaidanJamaatEpisode> episodes) async {
    if (_downloadingAll) return;
    if (!await _podcastOfflineStorageApproved()) {
      if (mounted) {
        _message(
          "Offline downloads are disabled until the project owner clears this podcast's offline-storage permission. Streaming remains available.",
        );
      }
      return;
    }
    if (!mounted) return;
    setState(() => _downloadingAll = true);
    var completed = 0;
    var failed = 0;
    try {
      for (final episode in episodes) {
        if (!mounted) return;
        var alreadyDownloaded = false;
        try {
          alreadyDownloaded = await _localFile(episode) != null;
        } catch (_) {
          // A storage inspection failure should not abort the whole batch.
          // Let the normal downloader attempt the recording and report its
          // own actionable error if storage is still unavailable.
        }
        if (alreadyDownloaded) {
          completed++;
          continue;
        }
        if (await _download(
          episode,
          showSuccess: false,
          showFailure: false,
        )) {
          completed++;
        } else {
          failed++;
        }
      }
      if (mounted) {
        _message(
          failed == 0
              ? 'Offline recordings ready: $completed of ${episodes.length}.'
              : 'Offline recordings ready: $completed of ${episodes.length}. $failed could not be downloaded. You can retry those recordings.',
        );
      }
    } finally {
      if (mounted) setState(() => _downloadingAll = false);
    }
  }

  void _message(String message) {
    if (!mounted) return;
    setState(() => _statusMessage = message);
  }

  Future<({int surahNumber, int startAyah, int endAyah})?> _selectPassage(
    LuhaidanJamaatEpisode episode,
  ) async {
    var selectedSurah = episode.surahNumber ?? 1;
    final startController = TextEditingController(
      text: episode.startAyah?.toString() ?? '1',
    );
    final endController = TextEditingController(
      text: episode.endAyah?.toString() ?? '1',
    );
    String? validationMessage;
    try {
      return await showDialog<
        ({int surahNumber, int startAyah, int endAyah})
      >(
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
                      'This recording does not publish a complete Ayah range. '
                      'Choose the exact passage so Noor opens and synchronizes '
                      'the correct Quran text.',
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
                          final start = (int.tryParse(startController.text) ?? 1)
                              .clamp(1, maximum);
                          startController.text = start.toString();
                          final end = (int.tryParse(endController.text) ?? start)
                              .clamp(start, maximum);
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
                    Text(
                      'This Surah contains ${meta.ayahs} Ayahs.',
                      style: Theme.of(dialogContext).textTheme.bodySmall,
                    ),
                    if (validationMessage != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        validationMessage!,
                        style: TextStyle(
                          color: Theme.of(dialogContext).colorScheme.error,
                        ),
                      ),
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
                    if (start == null ||
                        end == null ||
                        start < 1 ||
                        end < start ||
                        end > maximum) {
                      update(() => validationMessage =
                          'Enter a valid range from 1 to $maximum.');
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
    if (episode.hasQuranReference && !chooseAgain) return episode;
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

  Future<int?> _decodedDurationMs() async {
    final player = QuranAudioPlayer.instance.player;
    if (player.duration != null) return player.duration!.inMilliseconds;
    try {
      await player.durationStream
          .firstWhere((duration) => duration != null)
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      // Some streams do not expose a decoded duration. In that case a saved
      // timing map cannot be checked against the current media version.
    }
    return player.duration?.inMilliseconds;
  }

  Future<void> _play(LuhaidanJamaatEpisode episode) async {
    try {
      // Some publisher titles omit a complete Surah/Ayah range. Ask once,
      // save the user's confirmed passage, and reuse it for later playback.
      final passage = await _resolvePassage(episode);
      if (passage == null || !mounted) return;
      final offlineFile = await _localFile(passage);
      var streamedAfterOfflineFailure = false;
      try {
        await _audio.playExternal(
          id: passage.id,
          title: passage.title,
          audioUrl: passage.audioUrl.toString(),
          localFilePath: offlineFile?.path,
          artist: 'Sheikh Muhammad Al-Luhaidan · Jamaat & Taraweeh',
          reciterId: 'mp3quran:luhaidan',
          surah: passage.surahNumber,
          startAyah: passage.startAyah,
        );
      } catch (_) {
        // A file can pass its header check but still be unreadable by the
        // platform decoder. If an offline copy exists, recover by streaming
        // the publisher source rather than leaving Play permanently broken.
        if (offlineFile == null) rethrow;
        streamedAfterOfflineFailure = true;
        await _audio.playExternal(
          id: passage.id,
          title: passage.title,
          audioUrl: passage.audioUrl.toString(),
          artist: 'Sheikh Muhammad Al-Luhaidan · Jamaat & Taraweeh',
          reciterId: 'mp3quran:luhaidan',
          surah: passage.surahNumber,
          startAyah: passage.startAyah,
        );
      }
      if (!mounted) return;
      if (streamedAfterOfflineFailure) {
        _message('The saved copy could not be opened. Streaming this recording instead.');
      }

      // Validate saved timing against the decoded recording before applying
      // it. The same episode must never inherit timings from another MP3.
      var timeline = await _alignmentStore.loadForPlayback(
        passage,
        actualDuration: _decodedDurationMs,
      );

      // Try public Al-Luhaidan timing data before asking the user to mark
      // every Ayah. It is accepted only when the podcast audio is proven to
      // be the exact timed file (SHA-256 for a local copy, or canonical
      // redirect URL plus matching decoded duration for a stream).
      WordTimeline? matchedWordTimeline;
      if (await _wordTimingStorageApproved()) {
        final durationMs = await _decodedDurationMs();
        if (durationMs != null) {
          matchedWordTimeline = await _onlineMatcher.matchWords(
            episode: passage,
            actualDurationMs: durationMs,
            localFile: streamedAfterOfflineFailure ? null : offlineFile,
          );
          if (matchedWordTimeline != null) {
            timeline = LuhaidanTaraweehOnlineMatcher.toAyahTimeline(
              wordTimeline: matchedWordTimeline,
              episode: passage,
              actualDurationMs: durationMs,
            );
            if (timeline != null) {
              await _alignmentStore.save(
                passage,
                spans: timeline.spans,
                durationMs: durationMs,
              );
            } else {
              matchedWordTimeline = null;
            }
          }
        }
      }

      if (timeline == null) {
        // Give first-time recordings a chance to be calibrated immediately,
        // but do not trap the user in the sheet if they cancel or defer it.
        // The reader still opens at the confirmed passage; live tracking
        // becomes active once this exact recording has saved timing marks.
        final synced = await _calibrate(
          passage,
          playbackAlreadyStarted: true,
        );
        if (!synced || !mounted) {
          // Do not open a reader that looks like a live-synchronised session
          // while this recording has no verified timing map. Playback remains
          // active in this sheet, where the user can retry the one-time sync.
          if (mounted) {
            _message(
              'Live Ayah highlighting is not active yet. Complete this recording’s one-time sync, then open the Quran reader.',
            );
          }
          return;
        }
        _openReader(passage);
        return;
      }

      final attached = matchedWordTimeline == null
          ? await _audio.setExternalAyahTimeline(
              id: passage.id,
              timeline: timeline,
            )
          : await _audio.setExternalWordTimeline(
              id: passage.id,
              wordTimeline: matchedWordTimeline,
              ayahTimeline: timeline,
            );
      if (!attached) {
        throw StateError('The calibrated Taraweeh recording is no longer playing.');
      }
      _openReader(passage);
    } catch (error) {
      if (mounted) {
        _message(
          'This recording could not start. If it is saved offline, try downloading it again.',
        );
      }
    }
  }

  void _openReader(LuhaidanJamaatEpisode episode) {
    final surah = episode.surahNumber;
    // The reader's live decoration is driven by the controller's current
    // position. Refuse navigation unless the exact episode has an attached
    // and validated timing map; otherwise the reader would silently show no
    // highlight while the audio continues.
    if (!mounted ||
        surah == null ||
        !_audio.isExternalPlayback ||
        _audio.playingExternalId != episode.id ||
        !_audio.hasTiming) {
      return;
    }
    // Close this episode sheet first. The parent Quran-audio sheet is closed
    // by its callback before the reader route is pushed.
    Navigator.of(context).pop();
    widget.onPlaybackStarted(
      surah,
      episode.startAyah ?? 1,
      episode.endAyah ?? episode.startAyah ?? 1,
      episode.id,
    );
  }

  Future<bool> _calibrate(
    LuhaidanJamaatEpisode episode, {
    bool playbackAlreadyStarted = false,
  }) async {
    if (!episode.hasQuranReference) {
      _message('This episode has no unambiguous publisher-supplied Ayah range.');
      return false;
    }
    if (_calibratingId != null) return false;
    setState(() => _calibratingId = episode.id);
    try {
      if (!playbackAlreadyStarted) {
        await _audio.playExternal(
          id: episode.id,
          title: episode.title,
          audioUrl: episode.audioUrl.toString(),
          localFilePath: (await _localFile(episode))?.path,
          artist: 'Sheikh Muhammad Al-Luhaidan · Jamaat & Taraweeh',
          reciterId: 'mp3quran:luhaidan',
          surah: episode.surahNumber,
          startAyah: episode.startAyah,
        );
      }
      // Bind every calibration mark to the playback session that was
      // deliberately started for this episode. Android media controls or a
      // second playback action can replace the source while the sync dialog
      // is open; timestamps from that other recording must never be saved.
      final calibrationSession = _audio.playbackSession;
      if (!_audio.isExternalPlayback ||
          _audio.playingExternalId != episode.id) {
        _message('This recording is no longer playing. Start it again before syncing.');
        return false;
      }

      final player = QuranAudioPlayer.instance.player;
      if (player.duration == null) {
        try {
          await player.durationStream
              .firstWhere((duration) => duration != null)
              .timeout(const Duration(seconds: 5));
        } catch (_) {
          // The feed duration remains a fallback for validating the marks.
        }
      }

      if (!mounted) return false;
      final marks = <int>[];
      var nextAyah = episode.startAyah!;
      String? calibrationError;
      final saved = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, update) {
            final lastAyah = episode.endAyah!;
            final isFinishing =
                marks.length == lastAyah - episode.startAyah! + 1;
            return AlertDialog(
              title: Text(
                'Sync ${surahMetaData[episode.surahNumber! - 1].transliteration}',
              ),
              content: StreamBuilder<Duration>(
                stream: player.positionStream,
                builder: (context, snapshot) {
                  final position = snapshot.data ?? player.position;
                  final seconds = position.inSeconds;
                  final clock =
                      '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Publisher passage: Ayahs ${episode.startAyah}–$lastAyah'),
                      const SizedBox(height: 10),
                      Text(
                        isFinishing
                            ? 'Let the final Ayah finish, then mark the end of the passage.'
                            : 'Listen until Sheikh Al-Luhaidan begins Ayah $nextAyah, then mark its start.',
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
                    if (!_audio.isExternalPlayback ||
                        _audio.playingExternalId != episode.id ||
                        _audio.playbackSession != calibrationSession) {
                      update(() => calibrationError =
                          'Playback changed while syncing. Restart this recording and try again.');
                      return;
                    }
                    if (!player.playing) {
                      update(() => calibrationError =
                          'Resume the recording before marking this Ayah.');
                      return;
                    }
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
                    if (!_audio.isExternalPlayback ||
                        _audio.playingExternalId != episode.id ||
                        _audio.playbackSession != calibrationSession) {
                      update(() => calibrationError =
                          'Playback changed before the sync could be saved. Start again to avoid incorrect highlighting.');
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
                    // Only a decoded media duration can validate that the
                    // publisher has not replaced the recording. When it is
                    // unavailable, keep the measured Ayah boundaries without
                    // pretending the final mark is the complete file length.
                    final decodedDurationMs = player.duration?.inMilliseconds;
                    final durationMs = decodedDurationMs != null &&
                            decodedDurationMs > 0
                        ? decodedDurationMs
                        : null;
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
                      update(() => calibrationError = 'Could not save these Ayah timings. Check that the marks are in order and try again.');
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

      if (saved != true || !mounted) return false;
      final timeline = await _alignmentStore.load(episode);
      if (timeline == null) {
        throw StateError('Saved Ayah timing could not be reloaded.');
      }
      final attached = await _audio.setExternalAyahTimeline(
        id: episode.id,
        timeline: timeline,
      );
      if (!attached) {
        throw StateError('The calibrated Taraweeh recording is no longer playing.');
      }
      _message('Ayah sync saved. Playback has moved to the first marked Ayah and live Quran tracking is active.');
      return true;
    } catch (_) {
      if (mounted) {
        _message(
          'Ayah sync could not be saved. Please check the recording and try again.',
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => _calibratingId = null);
    }
  }

  Future<AyahTimeline?> _loadEpisodeTimeline(
    LuhaidanJamaatEpisode episode,
  ) async {
    final passage = episode.hasQuranReference
        ? episode
        : await _alignmentStore.loadPassage(episode);
    if (passage == null) return null;
    return _alignmentStore.load(passage);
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
    if (!episode.hasSurahReference) return 'Surah reference not supplied';
    final meta = surahMetaData[episode.surahNumber! - 1];
    if (!episode.hasQuranReference) {
      return '${meta.transliteration} · Ayah range not supplied';
    }
    final range = episode.startAyah == episode.endAyah
        ? 'Ayah ${episode.startAyah}'
        : 'Ayahs ${episode.startAyah}–${episode.endAyah}';
    return '${meta.transliteration} · $range';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return FractionallySizedBox(
      heightFactor: 0.94,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 2, 18, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final title = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Jamaat & Taraweeh',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -.35,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Sheikh Muhammad Al-Luhaidan',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    );
                    final downloadAction = OutlinedButton.icon(
                      onPressed: _downloadingAll || _downloading.isNotEmpty
                          ? null
                          : () async {
                              final episodes = await _episodes;
                              if (mounted) await _downloadAll(episodes);
                            },
                      icon: _downloadingAll
                          ? const SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.download_rounded, size: 17),
                      label: Text(_downloadingAll ? 'Preparing…' : 'Download all'),
                    );
                    if (constraints.maxWidth < 390) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          title,
                          const SizedBox(height: 8),
                          downloadAction,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: title),
                        downloadAction,
                      ],
                    );
                  },
                ),
                const SizedBox(height: 8),
                Text(
                  'Listen to the published recordings, set their Quran passage and sync Ayah timings for live highlighting.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          if (_statusMessage != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
              child: Material(
                color: colors.tertiaryContainer.withValues(alpha: .72),
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 19,
                        color: colors.onTertiaryContainer,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          _statusMessage!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onTertiaryContainer,
                            height: 1.4,
                          ),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: 'Dismiss message',
                        onPressed: () => setState(() => _statusMessage = null),
                        icon: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: colors.onTertiaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Row(
              children: [
                Text(
                  'Recordings',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Icon(
                  Icons.library_music_outlined,
                  size: 15,
                  color: colors.onSurfaceVariant,
                ),
                const SizedBox(width: 5),
                Text(
                  'Published collection',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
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
                          Icon(Icons.cloud_off_rounded, size: 42, color: colors.onSurfaceVariant),
                          const SizedBox(height: 12),
                          Text('Could not load the Taraweeh recordings.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 7),
                          Text(
                            'Check your connection and try again. If a recording is unavailable, you can retry later.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                          ),
                          const SizedBox(height: 14),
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
                if (episodes.isEmpty) {
                  return RefreshIndicator(
                    onRefresh: _refresh,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(28),
                      children: [
                        const SizedBox(height: 36),
                        Icon(
                          Icons.library_music_outlined,
                          size: 48,
                          color: colors.onSurfaceVariant,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'No recordings available',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Pull down to refresh the published recording feed.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(14, 2, 14, 26),
                    itemCount: episodes.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 9),
                    itemBuilder: (context, index) {
                      final episode = episodes[index];
                      return FutureBuilder<AyahTimeline?>(
                        future: _loadEpisodeTimeline(episode),
                        builder: (context, alignmentSnapshot) {
                          final isSynced = alignmentSnapshot.data != null;
                          return ListenableBuilder(
                            listenable: _audio,
                            builder: (context, _) {
                              final isCurrent = _audio.isExternalPlayback &&
                                  _audio.playingExternalId == episode.id;
                              final liveAyah = isCurrent ? _audio.currentAyah : null;
                              return Container(
                                decoration: BoxDecoration(
                                  color: colors.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(15),
                                  border: isCurrent
                                      ? Border.all(
                                          color: colors.primary.withValues(alpha: .8),
                                          width: 1.4,
                                        )
                                      : null,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(12, 11, 8, 8),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            width: 40,
                                            height: 40,
                                            decoration: BoxDecoration(
                                              color: colors.primaryContainer.withValues(alpha: .7),
                                              borderRadius: BorderRadius.circular(13),
                                            ),
                                            child: Icon(
                                              isCurrent ? Icons.graphic_eq_rounded : Icons.mosque_rounded,
                                              color: colors.primary,
                                            ),
                                          ),
                                          const SizedBox(width: 11),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(episode.title,
                                                  style: theme.textTheme.titleSmall?.copyWith(
                                                    fontWeight: FontWeight.w800,
                                                    color: isCurrent ? colors.primary : colors.onSurface),
                                                ),
                                                const SizedBox(height: 4),
                                                FutureBuilder<LuhaidanJamaatEpisode?>(
                                                  future: _alignmentStore.loadPassage(episode),
                                                  builder: (context, passageSnapshot) {
                                                    return Text(
                                                      _passageLabel(passageSnapshot.data ?? episode),
                                                      style: theme.textTheme.bodySmall?.copyWith(
                                                        color: colors.onSurfaceVariant,
                                                      ),
                                                    );
                                                  },
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Wrap(
                                        spacing: 7,
                                        runSpacing: 6,
                                        children: [
                                          _TaraweehInfoPill(
                                            icon: Icons.calendar_today_rounded,
                                            label: _formatDate(episode.publishedAt),
                                          ),
                                          _TaraweehInfoPill(
                                            icon: Icons.schedule_rounded,
                                            label: _formatDuration(episode.duration),
                                          ),
                                          _TaraweehInfoPill(
                                            icon: isSynced ? Icons.check_circle_rounded : Icons.sync_problem_rounded,
                                            label: isSynced
                                                ? 'Ayah sync ready'
                                                : episode.hasQuranReference
                                                    ? 'Sync setup needed'
                                                    : episode.hasSurahReference
                                                        ? 'Ayah range not supplied'
                                                        : 'No verified Surah reference',
                                            positive: isSynced,
                                          ),
                                        ],
                                      ),
                                      if (liveAyah != null) ...[
                                        const SizedBox(height: 9),
                                        Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                                          decoration: BoxDecoration(
                                            color: colors.primaryContainer.withValues(alpha: .65),
                                            borderRadius: BorderRadius.circular(11),
                                          ),
                                          child: Text('NOW RECITING · AYAH $liveAyah',
                                            style: theme.textTheme.labelMedium?.copyWith(
                                              color: colors.primary, fontWeight: FontWeight.w800)),
                                        ),
                                      ],
                                      const SizedBox(height: 8),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.end,
                                        children: [
                                          FutureBuilder<File?>(
                                            future: _localFile(episode),
                                            builder: (context, fileSnapshot) {
                                              final downloaded = fileSnapshot.data != null;
                                              final downloading = _downloading.contains(episode.id);
                                              if (downloading) {
                                                return Padding(
                                                  padding: const EdgeInsets.all(10),
                                                  child: SizedBox(
                                                    width: 20,
                                                    height: 20,
                                                    child: CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      value: _downloadProgress[episode.id],
                                                    ),
                                                  ),
                                                );
                                              }
                                              if (downloaded) {
                                                return Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    IconButton(
                                                      visualDensity: VisualDensity.compact,
                                                      tooltip: 'Saved for offline listening',
                                                      onPressed: null,
                                                      icon: const Icon(Icons.download_done_rounded),
                                                    ),
                                                    IconButton(
                                                      visualDensity: VisualDensity.compact,
                                                      tooltip: 'Remove offline recording',
                                                      onPressed: _downloadingAll
                                                          ? null
                                                          : () => _deleteDownload(episode),
                                                      icon: const Icon(Icons.delete_outline_rounded),
                                                    ),
                                                  ],
                                                );
                                              }
                                              return IconButton(
                                                visualDensity: VisualDensity.compact,
                                                tooltip: fileSnapshot.connectionState == ConnectionState.waiting
                                                    ? 'Checking offline recording'
                                                    : 'Download recording',
                                                onPressed: _downloadingAll ||
                                                        fileSnapshot.connectionState == ConnectionState.waiting
                                                    ? null
                                                    : () => _download(episode),
                                                icon: fileSnapshot.connectionState == ConnectionState.waiting
                                                    ? const SizedBox(
                                                        width: 18,
                                                        height: 18,
                                                        child: CircularProgressIndicator(strokeWidth: 2),
                                                      )
                                                    : const Icon(Icons.download_rounded),
                                              );
                                            },
                                          ),
                                          IconButton(
                                            visualDensity: VisualDensity.compact,
                                            tooltip: isSynced
                                                ? 'Recalibrate Ayah sync'
                                                : 'Set passage and calibrate Ayah sync',
                                            onPressed: _calibratingId != null
                                                ? null
                                                : () async {
                                                    final passage = await _resolvePassage(episode);
                                                    if (passage == null || !mounted) return;
                                                    final synced = await _calibrate(passage);
                                                    if (mounted && synced) _openReader(passage);
                                                  },
                                            icon: Icon(isSynced ? Icons.sync_rounded : Icons.timer_outlined),
                                          ),
                                          StreamBuilder<PlayerState>(
                                            stream: QuranAudioPlayer.instance.player.playerStateStream,
                                            builder: (context, playerSnapshot) {
                                              final isPlaying = isCurrent && (playerSnapshot.data?.playing ?? false);
                                              return IconButton.filledTonal(
                                                visualDensity: VisualDensity.compact,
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
                                    ],
                                  ),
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

class _TaraweehInfoPill extends StatelessWidget {
  const _TaraweehInfoPill({
    required this.icon,
    required this.label,
    this.positive = false,
  });

  final IconData icon;
  final String label;
  final bool positive;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: positive
            ? colors.primaryContainer.withValues(alpha: .7)
            : colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: positive ? colors.primary : colors.onSurfaceVariant),
          const SizedBox(width: 5),
          Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: positive ? colors.primary : colors.onSurfaceVariant,
            fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
