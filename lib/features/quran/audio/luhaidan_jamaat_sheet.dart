import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../data/surah_meta_data.dart';
import '../../../core/content/content_models.dart';
import '../../../core/content/content_providers.dart';
import '../../../core/localization/generated/app_localizations.dart';
import 'ayah_timeline.dart';
import 'quran_audio_controller.dart';
import 'quran_audio_player.dart';
import 'quran_audio_downloads.dart';
import 'luhaidan_jamaat_repository.dart';
import 'luhaidan_taraweeh_alignment.dart';

Future<void> showLuhaidanJamaatSheet(
  BuildContext context, {
  required void Function(int surah, int ayah) onPlaybackStarted,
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

  final void Function(int surah, int ayah) onPlaybackStarted;

  @override
  ConsumerState<_LuhaidanJamaatSheet> createState() => _LuhaidanJamaatSheetState();
}

class _LuhaidanJamaatSheetState extends ConsumerState<_LuhaidanJamaatSheet> {
  final LuhaidanJamaatRepository _repository = LuhaidanJamaatRepository();
  final LuhaidanTaraweehAlignmentStore _alignmentStore =
      LuhaidanTaraweehAlignmentStore();
  final QuranAudioController _audio = QuranAudioController.instance;
  final QuranAudioDownloads _downloads = QuranAudioDownloads();
  final Map<String, double> _downloadProgress = {};
  final Set<String> _downloading = {};
  bool _downloadingAll = false;
  bool _offlineStorageAllowed = false;
  bool _checkingOfflineStoragePermission = true;
  late Future<List<LuhaidanJamaatEpisode>> _episodes;
  String? _calibratingId;

  @override
  void initState() {
    super.initState();
    _episodes = _repository.fetchEpisodes();
    unawaited(_loadOfflineStoragePermission());
  }

  Future<void> _loadOfflineStoragePermission() async {
    var allowed = false;
    try {
      final entries = await ref
          .read(contentRegistryRepositoryProvider)
          .entries();
      for (final entry in entries) {
        if (entry.source.id != 'luhaidan_taraweeh_podcast') continue;
        allowed = entry.licence?.status == VerificationStatus.verified &&
            entry.licence?.offlineStorageAllowed == true;
        break;
      }
    } catch (_) {
      allowed = false;
    }
    if (!mounted) return;
    setState(() {
      _offlineStorageAllowed = allowed;
      _checkingOfflineStoragePermission = false;
    });
  }

  Future<void> _refresh() async {
    final next = _repository.fetchEpisodes(refresh: true);
    setState(() => _episodes = next);
    await next;
  }

  String _fileName(LuhaidanJamaatEpisode episode) {
    final id = episode.id.codeUnits
        .map((unit) => unit.toRadixString(16).padLeft(2, '0'))
        .join();
    return 'jamaat_$id.mp3';
  }

  Future<File?> _localFile(LuhaidanJamaatEpisode episode) async {
    final dir = await _downloads.audioDirectory();
    final file = File('${dir.path}/${_fileName(episode)}');
    if (!await file.exists() || await file.length() == 0) return null;
    final header = await file.openRead(0, 3).fold<List<int>>(
      <int>[],
      (bytes, chunk) => bytes..addAll(chunk),
    );
    return QuranAudioDownloads.hasMpegAudioHeader(header) ? file : null;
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
      return 'The server did not provide a valid MP3 recording. Please try again later.';
    }
    return 'Could not download this recording. Please try again.';
  }

  Future<bool> _download(
    LuhaidanJamaatEpisode episode, {
    bool showSuccess = true,
    bool showFailure = true,
  }) async {
    if (!_offlineStorageAllowed) {
      if (mounted) {
        _message(AppLocalizations.of(context).taraweehOfflineUnavailable);
      }
      return false;
    }
    if (_downloading.contains(episode.id)) return false;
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
      // cleanup failed. Verify the actual MP3 before reporting an error.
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

  Future<void> _downloadAll(List<LuhaidanJamaatEpisode> episodes) async {
    if (!_offlineStorageAllowed) {
      _message(AppLocalizations.of(context).taraweehOfflineUnavailable);
      return;
    }
    if (_downloadingAll) return;
    setState(() => _downloadingAll = true);
    var completed = 0;
    var failed = 0;
    try {
      for (final episode in episodes) {
        if (!mounted) return;
        if (await _localFile(episode) != null) {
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
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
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
      await _audio.playExternal(
        id: passage.id,
        title: passage.title,
        audioUrl: passage.audioUrl.toString(),
        localFilePath: _offlineStorageAllowed
            ? (await _localFile(passage))?.path
            : null,
        artist: 'Sheikh Muhammad Al-Luhaidan · Jamaat & Taraweeh',
        reciterId: 'mp3quran:luhaidan',
        surah: passage.surahNumber,
        startAyah: passage.startAyah,
      );
      if (!mounted) return;

      // Validate saved timing against the decoded recording before applying
      // it. The same episode must never inherit timings from another MP3.
      final timeline = await _alignmentStore.loadForPlayback(
        passage,
        actualDuration: _decodedDurationMs,
      );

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

      final attached = await _audio.setExternalAyahTimeline(
        id: passage.id,
        timeline: timeline,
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
    widget.onPlaybackStarted(surah, episode.startAyah ?? 1);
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
          localFilePath: _offlineStorageAllowed
              ? (await _localFile(episode))?.path
              : null,
          artist: 'Sheikh Muhammad Al-Luhaidan · Jamaat & Taraweeh',
          reciterId: 'mp3quran:luhaidan',
          surah: episode.surahNumber,
          startAyah: episode.startAyah,
        );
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
    final l = AppLocalizations.of(context);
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
                  'Where the publisher names the Surah and Ayah range, Noor opens that Quran passage. Each recording needs its own one-time timing calibration before live Ayah highlighting is enabled.',
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 10),
                FilledButton.tonalIcon(
                  onPressed: _downloadingAll ||
                          _downloading.isNotEmpty ||
                          _checkingOfflineStoragePermission ||
                          !_offlineStorageAllowed
                      ? null
                      : () async {
                          final episodes = await _episodes;
                          if (mounted) await _downloadAll(episodes);
                        },
                  icon: const Icon(Icons.download_for_offline_rounded),
                  label: const Text('Download Taraweeh & Jamaat for offline'),
                ),
                if (!_checkingOfflineStoragePermission && !_offlineStorageAllowed)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      l.taraweehOfflineUnavailable,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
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
                          const Text('Could not load the Taraweeh recordings.', textAlign: TextAlign.center),
                          const SizedBox(height: 8),
                          Text('Check your connection and try again. If the recording is unavailable, you can retry later.', textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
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
                      return FutureBuilder<AyahTimeline?>(
                        // RSS episode durations are rounded publisher
                        // metadata. They are not reliable enough to validate
                        // calibrated Ayah timings; playback validates the
                        // actual decoded recording when it is available.
                        future: _loadEpisodeTimeline(episode),
                        builder: (context, alignmentSnapshot) {
                          final isSynced = alignmentSnapshot.data != null;
                          return ListenableBuilder(
                            listenable: _audio,
                            builder: (context, _) {
                              final isCurrent = _audio.isExternalPlayback &&
                                  _audio.playingExternalId == episode.id;
                              final liveAyah = isCurrent ? _audio.currentAyah : null;
                              return ListTile(
                                selected: isCurrent,
                                selectedTileColor: const Color(0xFF1E8E4E).withValues(alpha: 0.12),
                                tileColor: isCurrent
                                    ? const Color(0xFF1E8E4E).withValues(alpha: 0.08)
                                    : null,
                                leading: CircleAvatar(
                                  backgroundColor: isCurrent
                                      ? const Color(0xFF1E8E4E).withValues(alpha: 0.18)
                                      : null,
                                  child: Icon(
                                    isCurrent ? Icons.graphic_eq_rounded : Icons.mosque_rounded,
                                    color: isCurrent ? const Color(0xFF1E8E4E) : null,
                                  ),
                                ),
                                title: Text(
                                  episode.title,
                                  style: TextStyle(
                                    fontWeight: isCurrent ? FontWeight.w800 : null,
                                    color: isCurrent ? const Color(0xFF1E8E4E) : null,
                                  ),
                                ),
                                subtitle: Text(
                                  '${_passageLabel(episode)}\n'
                                  '${_formatDate(episode.publishedAt)} · '
                                  '${_formatDuration(episode.duration)} · '
                                  '${isSynced ? 'Ayah sync ready' : episode.hasQuranReference ? 'Ayah sync needs setup' : episode.hasSurahReference ? 'Ayah range not supplied' : 'No verified Surah reference'}'
                                  '${liveAyah == null ? '' : '\nNOW RECITING · AYAH $liveAyah'}',
                                ),
                                isThreeLine: true,
                                trailing: Wrap(
                                  spacing: 2,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    FutureBuilder<File?>(
                                      future: _localFile(episode),
                                      builder: (context, fileSnapshot) {
                                        final hasLocalFile = fileSnapshot.data != null;
                                        final downloaded = hasLocalFile && _offlineStorageAllowed;
                                        final storedButBlocked = hasLocalFile && !_offlineStorageAllowed;
                                        final downloading = _downloading.contains(episode.id);
                                        return IconButton(
                                          tooltip: downloaded
                                              ? 'Downloaded for offline'
                                              : storedButBlocked
                                                  ? l.taraweehOfflineUnavailable
                                                  : _offlineStorageAllowed
                                                      ? 'Download recording'
                                                      : l.taraweehOfflineUnavailable,
                                          onPressed: _downloadingAll ||
                                                  downloading ||
                                                  downloaded ||
                                                  _checkingOfflineStoragePermission ||
                                                  !_offlineStorageAllowed
                                              ? null
                                              : () => _download(episode),
                                          icon: downloading
                                              ? SizedBox(
                                                  width: 22,
                                                  height: 22,
                                                  child: CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                    value: _downloadProgress[episode.id],
                                                  ),
                                                )
                                              : Icon(
                                                  downloaded
                                                      ? Icons.download_done_rounded
                                                      : storedButBlocked
                                                          ? Icons.lock_outline_rounded
                                                          : Icons.download_rounded,
                                                ),
                                        );
                                      },
                                    ),
                                    IconButton(
                                      tooltip: isSynced
                                          ? 'Recalibrate Ayah sync'
                                          : 'Set passage and calibrate Ayah sync',
                                      onPressed: _calibratingId != null
                                          ? null
                                          : () async {
                                              final passage = await _resolvePassage(episode);
                                              if (passage == null || !mounted) return;
                                              final synced = await _calibrate(passage);
                                              if (mounted && synced) {
                                                _openReader(passage);
                                              }
                                            },
                                      icon: Icon(
                                        isSynced
                                            ? Icons.sync_rounded
                                            : Icons.timer_outlined,
                                      ),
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
