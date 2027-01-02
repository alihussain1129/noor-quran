import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/content/content_providers.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../../../core/content/content_registry_repository.dart';
import '../../../core/storage/prefs.dart';
import '../data/surah_meta_data.dart';
import '../data/surah_meta_model.dart';
import 'ayah_timeline.dart';
import 'quran_audio_controller.dart';
import 'quran_audio_downloads.dart';
import 'quran_audio_player.dart';
import 'quran_audio_timing_urls.dart';
import 'luhaidan_jamaat_sheet.dart';

const _mp3QuranAudioSourceId = 'mp3quran_audio';
const _selectedReciterPreference = 'quran_audio.reciter_id';
const _luhaidanReciterId = 'mp3quran:luhaidan';
const _misharyReciterId = 'mp3quran:123';
const _misharyTimingCode = 'mishary-alafasy/r1';
const _luhaidanAudioServer =
    'https://cdn.mp3quran.net/audio/muhammad-luhaidan/r1/';
const _misharyAudioServer =
    'https://cdn.mp3quran.net/audio/mishary-alafasy/r1/';

Future<void> showQuranAudioSheet(
  BuildContext context, {
  required int surah,
  required int ayah,
  ValueChanged<int>? onAyahChanged,
  void Function(int surah, int ayah)? onPlaybackStarted,
  void Function(int surah, int startAyah, int endAyah, String episodeId)?
      onTaraweehPlaybackStarted,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _QuranAudioSheet(
      surah: surah,
      ayah: ayah,
      onAyahChanged: onAyahChanged,
      onPlaybackStarted: onPlaybackStarted,
      onTaraweehPlaybackStarted: onTaraweehPlaybackStarted,
    ),
  );
}

class _QuranAudioSheet extends ConsumerStatefulWidget {
  const _QuranAudioSheet({
    required this.surah,
    required this.ayah,
    this.onAyahChanged,
    this.onPlaybackStarted,
    this.onTaraweehPlaybackStarted,
  });

  final int surah;
  final int ayah;
  final ValueChanged<int>? onAyahChanged;
  final void Function(int surah, int ayah)? onPlaybackStarted;
  final void Function(int surah, int startAyah, int endAyah, String episodeId)?
      onTaraweehPlaybackStarted;

  @override
  ConsumerState<_QuranAudioSheet> createState() => _QuranAudioSheetState();
}

class _QuranAudioSheetState extends ConsumerState<_QuranAudioSheet> {
  final QuranAudioDownloads _downloads = QuranAudioDownloads();
  final Dio _dio = Dio();
  final Map<int, File> _files = {};
  final Map<int, CancelToken> _cancellations = {};
  final Map<int, double> _progress = {};
  final Map<int, String> _errors = {};
  final Map<int, int> _expectedBytes = {};

  bool _loading = true;
  bool _useLuhaidan = false;
  bool _downloadingAll = false;
  int? _savedPlaybackSurah;
  int _savedPlaybackPositionMs = 0;
  int _savedPlaybackAyah = 1;
  String _savedPlaybackReciter = '';
  String _savedPlaybackPath = '';
  String _savedPlaybackUrl = '';
  double _playbackSpeed = 1.0;

  String get _reciterId => _useLuhaidan
      ? _luhaidanReciterId
      : _misharyReciterId;
  String get _reciterName =>
      _useLuhaidan ? 'Sheikh Muhammad Al-Luhaidan' : 'Mishary Rashid Alafasy';
  String get _recordingName => 'Hafs an Asim · Murattal';
  Uri _audioUri(int surah) {
    final server = _useLuhaidan ? _luhaidanAudioServer : _misharyAudioServer;
    return Uri.parse('$server${surah.toString().padLeft(3, '0')}.mp3');
  }
  String _audioFileName(int surah) =>
      '${_useLuhaidan ? 'luhaidan' : 'mishary'}_hafs_surah_${surah.toString().padLeft(3, '0')}.mp3';
  String? _wordTimingUrl(int surah) => _wordTimingUrlFor(surah, _useLuhaidan);

  final QuranAudioController _audio = QuranAudioController.instance;
  int? get _playingSurah => _audio.playingSurah;
  int? get _timingSurah => _audio.hasTiming ? _audio.playingSurah : null;
  int get _currentAyah => _audio.currentAyah ?? widget.ayah;
  bool get _repeatAyah => _audio.repeatAyah;
  List<AyahSpan> get _timings => _audio.timeline?.spans ?? const <AyahSpan>[];
  String get _ayahLabel =>
      _audio.currentAyah == null ? 'intro' : 'Ayah ${_audio.currentAyah}';

  Database get _db => ref.read(databaseProvider);
  QuranAudioPlayer get _player => QuranAudioPlayer.instance;

  String _audioErrorMessage(Object error, {required String action}) {
    if (error is DioException) {
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
        case DioExceptionType.transformTimeout:
          return 'The audio request timed out. Check your connection and try again.';
        case DioExceptionType.connectionError:
          return 'No internet connection is available. Try a downloaded recording or reconnect.';
        case DioExceptionType.badResponse:
          return 'The audio service is temporarily unavailable. Please try again later.';
        case DioExceptionType.cancel:
          return 'The audio $action was cancelled.';
        case DioExceptionType.badCertificate:
        case DioExceptionType.unknown:
          return 'The audio could not be $action. Please try again.';
      }
    }
    if (error is FileSystemException) {
      return 'No access to downloaded audio storage. Check device storage and try again.';
    }
    if (error is StateError) {
      return 'The audio file could not be verified. Download it again or try another recording.';
    }
    return 'The audio could not be $action. Please try again.';
  }

  @override
  void initState() {
    super.initState();
    final activeReciter = _audio.playingReciterId;
    final savedReciter = ref
        .read(sharedPrefsProvider)
        .getString(_selectedReciterPreference);
    _useLuhaidan = activeReciter != null
        ? activeReciter == _luhaidanReciterId
        : savedReciter == _luhaidanReciterId;
    _audio.addListener(_onAudioChanged);
    _loadFiles();
    _loadSavedPlayback();
  }

  @override
  void dispose() {
    for (final token in _cancellations.values) {
      token.cancel('Audio sheet closed');
    }
    _audio.removeListener(_onAudioChanged);
    _dio.close();
    super.dispose();
  }

  void _onAudioChanged() {
    if (!mounted) return;
    final playbackError = _audio.playbackError;
    if (playbackError != null && !_audio.isExternalPlayback) {
      _audio.clearPlaybackError();
      _message(_audioErrorMessage(playbackError, action: 'played'));
    }
    final currentAyah = _audio.currentAyah;
    if (_audio.playingSurah == widget.surah && currentAyah != null) {
      widget.onAyahChanged?.call(currentAyah);
    }
    setState(() {});
  }

  Future<void> _loadSavedPlayback() async {
    final prefs = ref.read(sharedPrefsProvider);
    final surah = prefs.getInt('quran_audio.last_surah');
    if (surah == null || surah < 1 || surah > 114 || !mounted) return;
    setState(() {
      _savedPlaybackSurah = surah;
      _savedPlaybackPositionMs =
          prefs.getInt('quran_audio.last_position_ms') ?? 0;
      _savedPlaybackAyah = (prefs.getInt('quran_audio.last_ayah') ?? 1)
          .clamp(1, surahMetaData[surah - 1].ayahs)
          .toInt();
      _savedPlaybackReciter =
          prefs.getString('quran_audio.last_reciter') ?? '';
      _savedPlaybackPath =
          prefs.getString('quran_audio.last_path') ?? '';
      _savedPlaybackUrl =
          prefs.getString('quran_audio.last_url') ?? '';
    });
  }

  Future<void> _resumeLastPlayback() async {
    final surah = _savedPlaybackSurah;
    if (surah == null) return;
    final isLuhaidan = _savedPlaybackReciter == _luhaidanReciterId;
    setState(() => _useLuhaidan = isLuhaidan);
    await _loadFiles();

    final savedFile = _savedPlaybackPath.isEmpty
        ? _files[surah]
        : File(_savedPlaybackPath);
    final existingSavedFile = savedFile != null && await savedFile.exists()
        ? savedFile
        : _files[surah];
    final hasLocalFile = existingSavedFile != null &&
        await existingSavedFile.exists();
    final streamUrl = _savedPlaybackUrl.isNotEmpty
        ? _savedPlaybackUrl
        : _audioUriForReciter(surah, isLuhaidan).toString();

    try {
      await _audio.play(
        surah: surah,
        path: hasLocalFile ? existingSavedFile.path : '',
        db: _db,
        startingAyah: _savedPlaybackAyah,
        initialPosition: Duration(milliseconds: _savedPlaybackPositionMs),
        reciterId: _savedPlaybackReciter.isEmpty
            ? _reciterId
            : _savedPlaybackReciter,
        audioUrl: hasLocalFile ? null : streamUrl,
        wordTimingUrl: _wordTimingUrlFor(surah, isLuhaidan),
        timingSourceId: isLuhaidan
            ? 'luhaidan_word_timings'
            : 'mp3quran_word_timings',
        timingAudioUrl: _audioUriForReciter(surah, isLuhaidan).toString(),
        cacheWordTimings: true,
        allowAyahTiming: true,
        onPlaybackStarted: (actualAyah) =>
            _openReaderAfterPlayback(surah, actualAyah),
      );
    } catch (error) {
      if (mounted) _message(_audioErrorMessage(error, action: 'resumed'));
    }
  }

  Uri _audioUriForReciter(int surah, bool luhaidan) {
    final server = luhaidan ? _luhaidanAudioServer : _misharyAudioServer;
    return Uri.parse(
      '$server${surah.toString().padLeft(3, '0')}.mp3',
    );
  }

  String _wordTimingUrlFor(int surah, bool luhaidan) =>
      quranWordTimingUrlFor(surah, luhaidan: luhaidan);

  Future<void> _loadFiles() async {
    try {
      final files = await _downloads.listDownloaded();
      final found = <int, File>{};
      for (final file in files) {
        final match = RegExp(r'^(?:luhaidan|mishary)_hafs_surah_(\d{3})\.mp3$')
            .firstMatch(file.uri.pathSegments.last);
        if (match != null) {
          final number = int.tryParse(match.group(1)!);
          if (number != null && number >= 1 && number <= 114) {
            found[number] = file;
          }
        }
      }
      final prefix = _useLuhaidan ? 'luhaidan_' : 'mishary_';
      found.removeWhere((_, file) =>
          !file.uri.pathSegments.last.startsWith(prefix));
      if (!mounted) return;
      setState(() {
        _files
          ..clear()
          ..addAll(found);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      _message(_audioErrorMessage(error, action: 'loaded'));
    }
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(0)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _startDownload(
    int surah, {
    bool confirmDownload = true,
  }) async {
    if (_cancellations.containsKey(surah)) return;

    final bool offlineStorageApproved;
    try {
      final matchingSources = (await ContentRegistryRepository(_db).entries())
          .where((entry) => entry.source.id == _mp3QuranAudioSourceId)
          .toList(growable: false);
      final audioLicence = matchingSources.isEmpty
          ? null
          : matchingSources.first.licence;
      offlineStorageApproved =
          audioLicence?.status.dbValue == 'verified' &&
          audioLicence?.offlineStorageAllowed == true;
    } catch (error) {
      if (mounted) {
        _message('Could not check offline audio permission. Please try again later.');
      }
      return;
    }
    if (!mounted) return;
    if (!offlineStorageApproved) {
      _message(
        'Offline downloads are waiting for the MP3Quran audio permission review.',
      );
      return;
    }

    final uri = _audioUri(surah);
    int? bytes;

    // HEAD is only an optional size hint. Some valid audio CDNs reject
    // HEAD while allowing GET, so never block a real download on this probe.
    // The downloader validates that the resulting file is non-empty.
    try {
      final head = await _dio.head<void>(
        uri.toString(),
        options: Options(
          sendTimeout: const Duration(seconds: 25),
          receiveTimeout: const Duration(seconds: 25),
          followRedirects: true,
          validateStatus: (status) =>
              status != null && status >= 200 && status < 500,
        ),
      );
      bytes = head.headers.value(Headers.contentLengthHeader) == null
          ? null
          : int.tryParse(head.headers.value(Headers.contentLengthHeader)!);

      final contentType = head.headers.value(Headers.contentTypeHeader) ?? '';
      if (head.statusCode != null &&
          head.statusCode! >= 200 &&
          head.statusCode! < 300 &&
          contentType.isNotEmpty &&
          !contentType.toLowerCase().contains('audio') &&
          !contentType.toLowerCase().contains('octet-stream')) {
        throw StateError('The provider did not return an audio content type.');
      }
      if (bytes != null && bytes <= 0) {
        bytes = null;
      }
    } on DioException {
      // Proceed to GET; it is the authoritative download request.
      bytes = null;
    } catch (error) {
      if (!mounted) return;
      _message(_audioErrorMessage(error, action: 'verified'));
      return;
    }

    if (!mounted) return;
    var confirmed = true;
    if (confirmDownload) {
      confirmed = await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: Text('Download ${surahMetaData[surah - 1].english}?'),
              content: Text(
                '$_reciterName · Hafs an Asim\n'
                'File size: ${bytes == null ? 'Not supplied by server' : _formatBytes(bytes)}\n\n'
                'The file will be saved in Noor private storage for personal offline listening.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('Download'),
                ),
              ],
            ),
          ) ??
          false;
    }
    if (!confirmed || !mounted) return;

    final token = CancelToken();
    setState(() {
      _cancellations[surah] = token;
      _progress[surah] = 0;
      _errors.remove(surah);
      if (bytes != null) _expectedBytes[surah] = bytes;
    });

    final now = DateTime.now().toUtc().toIso8601String();
    try {
      await _db.insert('quran_audio_download', {
        'reciter_id': _reciterId,
        'surah': surah,
        'reciter_name': _reciterName,
        'source_id': _mp3QuranAudioSourceId,
        'source_record_id': _useLuhaidan
            ? 'muhammad-luhaidan/r1'
            : 'mishary-alafasy/r1',
        'source_url': uri.toString(),
        'status': 'downloading',
        'expected_bytes': bytes,
        'downloaded_bytes': 0,
        'audio_format': 'mp3',
        'created_at': now,
        'updated_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);

      final file = await _downloads.download(
        source: uri,
        fileName: _audioFileName(surah),
        cancelToken: token,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            if (total > 0) {
              _progress[surah] = (received / total).clamp(0.0, 1.0);
              _expectedBytes[surah] = total;
            }
          });
        },
      );

      final length = await file.length();
      await _db.update(
        'quran_audio_download',
        {
          'status': 'downloaded',
          'local_path': file.path,
          'expected_bytes': bytes ?? length,
          'downloaded_bytes': length,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
        where: 'reciter_id = ? AND surah = ?',
        whereArgs: [_reciterId, surah],
      );

      final timingCached = _useLuhaidan
          ? await _audio.cacheWordTimingForDownloadedAudio(
              database: ref.read(databaseProvider),
              audioFile: file,
              surah: surah,
              timingUrl: _wordTimingUrl(surah)!,
              audioUrl: _audioUri(surah).toString(),
            )
          : await _audio.cacheMp3QuranWordTimingForDownloadedAudio(
              database: ref.read(databaseProvider),
              audioFile: file,
              surah: surah,
              recitationCode: _misharyTimingCode,
              audioUrl: _audioUri(surah).toString(),
            );
      var ayahTimingCached = false;
      // Mishary's MP3Quran catalogue may provide Ayah timings without a
      // complete word timeline. Keep the reliable Ayah-level fallback so
      // every downloaded Surah still follows the recitation offline.
      if (!timingCached && !_useLuhaidan) {
        ayahTimingCached = await _audio.prepareOfflineTiming(
          surah: surah,
          localPath: file.path,
          db: ref.read(databaseProvider),
        );
      }
      if (!timingCached && !ayahTimingCached && mounted) {
        _message(AppLocalizations.of(context).quranTimingUnavailable);
      }

      if (!mounted) return;
      setState(() {
        _files[surah] = file;
        _progress.remove(surah);
      });
      _message('Surah downloaded for offline playback.');
    } on DioException catch (error) {
      final cancelled = CancelToken.isCancel(error);
      await _markFailed(surah, cancelled ? 'queued' : 'failed');
      if (!mounted) return;
      setState(() {
        _progress.remove(surah);
        if (!cancelled) _errors[surah] = _audioErrorMessage(error, action: 'downloaded');
      });
      if (!cancelled) _message(_audioErrorMessage(error, action: 'downloaded'));
    } catch (error) {
      await _markFailed(surah, 'failed');
      if (!mounted) return;
      setState(() {
        _progress.remove(surah);
        _errors[surah] = _audioErrorMessage(error, action: 'downloaded');
      });
      _message(_audioErrorMessage(error, action: 'downloaded'));
    } finally {
      _cancellations.remove(surah);
      if (mounted) setState(() {});
    }
  }

  Future<void> _downloadAll() async {
    if (_downloadingAll || _loading || _cancellations.isNotEmpty) return;
    final missing = [
      for (var surah = 1; surah <= 114; surah++)
        if (_files[surah] == null || !_files[surah]!.existsSync()) surah,
    ];
    if (missing.isEmpty) {
      _message('All 114 Surahs are already downloaded.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Download complete recitation?'),
        content: Text(
          'Download ${missing.length} remaining Surahs by $_reciterName '
          'for personal offline listening? Downloads use Wi-Fi or mobile data '
          'and are stored privately on this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Download all'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _downloadingAll = true);
    var completed = 0;
    try {
      for (final surah in missing) {
        if (!mounted) return;
        await _startDownload(surah, confirmDownload: false);
        if (_files[surah] != null) completed++;
      }
    } finally {
      if (mounted) {
        setState(() => _downloadingAll = false);
        _message(
          completed == missing.length
              ? 'Complete recitation downloaded: all 114 Surahs are available offline.'
              : 'Downloaded $completed of ${missing.length} remaining Surahs. '
                  'You can retry the remaining downloads.',
        );
      }
    }
  }

  Future<void> _markFailed(int surah, String status) async {
    try {
      await _db.update(
        'quran_audio_download',
        {
          'status': status,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
        where: 'reciter_id = ? AND surah = ?',
        whereArgs: [_reciterId, surah],
      );
    } catch (_) {
      // Keep the original download error visible if database status cannot update.
    }
  }

  Future<void> _cancelDownload(int surah) async {
    _cancellations[surah]?.cancel('Cancelled by user');
    await _markFailed(surah, 'queued');
    if (!mounted) return;
    setState(() {
      _progress.remove(surah);
    });
  }

  void _openReaderAfterPlayback(
    int surah,
    int ayah, {
    int? requestedAyah,
  }) {
    if (!mounted) return;
    if (requestedAyah != null && (!_audio.hasTiming || requestedAyah != ayah)) {
      _message(AppLocalizations.of(context).quranTimingUnavailable);
    }
    Navigator.of(context).pop();
    widget.onPlaybackStarted?.call(surah, ayah);
  }

  Future<void> _play(int surah) async {
    final file = _files[surah];
    if (file == null || !await file.exists()) {
      _message('Download this Surah before playing it offline.');
      return;
    }

    final startingAyah = surah == widget.surah ? widget.ayah : 1;
    try {
      await _audio.play(
        surah: surah,
        path: file.path,
        db: _db,
        startingAyah: startingAyah,
        reciterId: _reciterId,
        wordTimingUrl: _wordTimingUrl(surah),
        timingSourceId: _useLuhaidan
            ? 'luhaidan_word_timings'
            : 'mp3quran_word_timings',
        timingAudioUrl: _audioUri(surah).toString(),
        cacheWordTimings: true,
        allowAyahTiming: true,
        onPlaybackStarted: (actualAyah) => _openReaderAfterPlayback(
          surah,
          actualAyah,
          requestedAyah: startingAyah,
        ),
      );
    } catch (error) {
      if (mounted) _message(_audioErrorMessage(error, action: 'played'));
    }
  }

  Future<void> _stream(int surah) async {
    // Prefer the downloaded file whenever it exists. This prevents the
    // primary Play action from contacting the CDN while the device is offline.
    final downloaded = _files[surah];
    if (downloaded != null && await downloaded.exists()) {
      await _play(surah);
      return;
    }
    final startingAyah = surah == widget.surah ? widget.ayah : 1;
    try {
      await _audio.play(
        surah: surah,
        path: '',
        db: _db,
        startingAyah: startingAyah,
        reciterId: _reciterId,
        audioUrl: _audioUri(surah).toString(),
        wordTimingUrl: _wordTimingUrl(surah),
        timingSourceId: _useLuhaidan
            ? 'luhaidan_word_timings'
            : 'mp3quran_word_timings',
        timingAudioUrl: _audioUri(surah).toString(),
        cacheWordTimings: true,
        allowAyahTiming: true,
        onPlaybackStarted: (actualAyah) => _openReaderAfterPlayback(
          surah,
          actualAyah,
          requestedAyah: startingAyah,
        ),
      );
    } catch (error) {
      if (mounted) _message(_audioErrorMessage(error, action: 'streamed'));
    }
  }

  Future<void> _seekToAyah(int target) async {
    if (!_audio.hasTiming) {
      _message('Ayah timings are not available yet.');
      return;
    }
    final ok = await _audio.seekToAyah(target);
    if (!ok && mounted) _message('No timing is available for that Ayah.');
  }

  Future<void> _delete(int surah) async {
    final file = _files[surah];
    if (file == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete downloaded audio?'),
        content: Text(
          'Remove ${surahMetaData[surah - 1].english} from this device?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      if (_playingSurah == surah) {
        await _audio.stop();
      }
      await _downloads.remove(file);
      await _db.delete(
        'quran_audio_download',
        where: 'reciter_id = ? AND surah = ?',
        whereArgs: [_reciterId, surah],
      );
      if (!mounted) return;
      setState(() {
        _files.remove(surah);
      });
      _message('Downloaded audio deleted.');
    } catch (error) {
      _message(_audioErrorMessage(error, action: 'deleted'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final totalBytes = _files.values.fold<int>(
      0,
      (sum, file) => sum + (file.existsSync() ? file.lengthSync() : 0),
    );

    return FractionallySizedBox(
      heightFactor: 0.94,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Quran audio',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '$_reciterName · $_recordingName',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 3),
                Text(
                  'Audio source: MP3Quran.net',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 4),
                Text(
                  '${_files.length}/114 Surahs downloaded · ${_formatBytes(totalBytes)} stored',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Stream any Surah or save it for personal offline listening.',
                  style: TextStyle(fontSize: 12),
                ),
                if (_playingSurah == null && _savedPlaybackSurah != null) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: _resumeLastPlayback,
                      icon: const Icon(Icons.play_circle_outline_rounded),
                      label: Text(
                        'Resume ${surahMetaData[_savedPlaybackSurah! - 1].english}'
                        ' · ${Duration(milliseconds: _savedPlaybackPositionMs).inMinutes}:'
                        '${(Duration(milliseconds: _savedPlaybackPositionMs).inSeconds % 60).toString().padLeft(2, '0')}',
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    onPressed: _downloadingAll || _loading
                        ? null
                        : _downloadAll,
                    icon: _downloadingAll
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.download_for_offline_rounded),
                    label: Text(
                      _downloadingAll
                          ? 'Downloading complete recitation…'
                          : 'Download all 114 Surahs',
                    ),
                  ),
                ),
                if (_useLuhaidan) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: () => showLuhaidanJamaatSheet(
                        context,
                        onPlaybackStarted: (surah, startAyah, endAyah, episodeId) {
                          if (!mounted) return;
                          // Dismiss the parent Quran-audio sheet as well.
                          Navigator.of(context).pop();
                          widget.onTaraweehPlaybackStarted?.call(
                            surah, startAyah, endAyah, episodeId,
                          );
                        },
                      ),
                      icon: const Icon(Icons.mosque_rounded),
                      label: Text(AppLocalizations.of(context).quranJamaatTaraweeh),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (_playingSurah != null && _playingSurah! > 0) _playerPanel(theme),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: DropdownButtonFormField<bool>(
              value: _useLuhaidan,
              decoration: const InputDecoration(labelText: 'Reciter'),
              items: const [
                DropdownMenuItem(value: true, child: Text('Sheikh Muhammad Al-Luhaidan')),
                DropdownMenuItem(value: false, child: Text('Mishary Rashid Alafasy')),
              ],
              onChanged: _downloadingAll || _cancellations.isNotEmpty || _playingSurah != null
                  ? null
                  : (value) async {
                      if (value == null || value == _useLuhaidan) return;
                      setState(() {
                        _useLuhaidan = value;
                        _loading = true;
                        _expectedBytes.clear();
                        _errors.clear();
                      });
                      await ref.read(sharedPrefsProvider).setString(
                        _selectedReciterPreference,
                        _reciterId,
                      );
                      await _loadFiles();
                    },
            ),
          ),
          if (!_useLuhaidan)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Text(
                AppLocalizations.of(context).quranTimingSourcePendingReview,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          const Divider(height: 1),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                    itemCount: surahMetaData.length,
                    separatorBuilder: (context, index) =>
                        const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final meta = surahMetaData[index];
                      return _surahRow(meta);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _playerPanel(ThemeData theme) {
    final l = AppLocalizations.of(context);
    final surah = _playingSurah!;
    final timingsReady = _timingSurah == surah &&
        (_timings.isNotEmpty || _audio.wordTimeline != null);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Playing: ${surahMetaData[surah - 1].english}'
            ' · $_ayahLabel',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          StreamBuilder<Duration>(
            stream: _player.positionStream,
            builder: (context, snapshot) {
              final position = snapshot.data ?? Duration.zero;

              return StreamBuilder<Duration?>(
                stream: _player.durationStream,
                builder: (context, durationSnapshot) {
                  final duration = durationSnapshot.data ?? Duration.zero;
                  final max = duration.inMilliseconds.toDouble();
                  final value = position.inMilliseconds.toDouble().clamp(
                    0.0,
                    max > 0 ? max : 1.0,
                  );
                  return Slider(
                    value: value,
                    max: max > 0 ? max : 1,
                    onChanged: max <= 0
                        ? null
                        : (next) => _player.seek(
                            Duration(milliseconds: next.round()),
                          ),
                  );
                },
              );
            },
          ),
          StreamBuilder<PlayerState>(
            stream: _player.playerStateStream,
            builder: (context, snapshot) {
              final playing = snapshot.data?.playing ?? false;

              return Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 2,
                children: [
                  IconButton(
                    tooltip: 'Previous Ayah',
                    onPressed: timingsReady && _currentAyah > 1
                        ? () => _seekToAyah(_currentAyah - 1)
                        : null,
                    icon: const Icon(Icons.skip_previous_rounded),
                  ),
                  IconButton(
                    tooltip: 'Restart Surah',
                    onPressed: () => _player.seek(Duration.zero),
                    icon: const Icon(Icons.replay_rounded),
                  ),
                  IconButton(
                    tooltip: playing ? 'Pause' : 'Resume',
                    onPressed: () =>
                        playing ? _player.pause() : _player.player.play(),
                    icon: Icon(
                      playing
                          ? Icons.pause_circle_filled
                          : Icons.play_circle_fill,
                      size: 38,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Stop',
                    onPressed: () => unawaited(_audio.stop()),
                    icon: const Icon(Icons.stop_circle_outlined),
                  ),
                  IconButton(
                    tooltip: 'Next Ayah',
                    onPressed: timingsReady
                        ? () => _seekToAyah(_currentAyah + 1)
                        : null,
                    icon: const Icon(Icons.skip_next_rounded),
                  ),
                  IconButton(
                    tooltip: _repeatAyah
                        ? 'Turn off Ayah repeat'
                        : 'Repeat current Ayah',
                    onPressed: timingsReady
                        ? () => _audio.setRepeatAyah(!_audio.repeatAyah)
                        : null,
                    color: _repeatAyah ? theme.colorScheme.primary : null,
                    icon: const Icon(Icons.repeat_one_rounded),
                  ),
                  PopupMenuButton<double>(
                    tooltip: 'Playback speed',
                    initialValue: _playbackSpeed,
                    onSelected: (speed) async {
                      await _player.player.setSpeed(speed);
                      if (mounted) {
                        setState(() => _playbackSpeed = speed);
                      }
                    },
                    itemBuilder: (context) => [
                      for (final speed in [0.75, 1.0, 1.25, 1.5, 2.0])
                        PopupMenuItem<double>(
                          value: speed,
                          child: Text('$speed×'),
                        ),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        '$_playbackSpeed×',
                        style: theme.textTheme.labelLarge,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          if (!timingsReady)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                _audio.timingLoading
                    ? l.quranTimingLoading
                    : l.quranTimingUnavailable,
                style: theme.textTheme.bodySmall,
              ),
            ),
          if (_audio.wordTimeline != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                l.quranWordTimingNotice,
                style: theme.textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }

  Widget _surahRow(SurahMeta meta) {
    final surah = meta.number;
    final file = _files[surah];
    final downloading = _cancellations.containsKey(surah);
    final progress = _progress[surah] ?? 0;
    final size = file != null && file.existsSync()
        ? _formatBytes(file.lengthSync())
        : _expectedBytes[surah] == null
        ? null
        : _formatBytes(_expectedBytes[surah]!);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: Text(
              '$surah',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  meta.transliteration,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  '${meta.english} · ${meta.ayahs} Ayahs',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                if (size != null)
                  Text(size, style: const TextStyle(fontSize: 11)),
                if (downloading) ...[
                  const SizedBox(height: 5),
                  LinearProgressIndicator(
                    value: progress > 0 ? progress : null,
                  ),
                  Text(
                    progress > 0
                        ? '${(progress * 100).toStringAsFixed(0)}% downloaded'
                        : 'Starting download…',
                    style: const TextStyle(fontSize: 11),
                  ),
                ],
                if (_errors.containsKey(surah))
                  Text(
                    'Download failed',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 11,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          if (downloading)
            IconButton(
              tooltip: 'Cancel download',
              onPressed: () => _cancelDownload(surah),
              icon: const Icon(Icons.close_rounded),
            )
          else
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Stream Surah',
                  onPressed: () => _stream(surah),
                  icon: const Icon(Icons.play_arrow_rounded),
                ),
                if (file != null) ...[
                  IconButton(
                    tooltip: 'Play downloaded audio',
                    onPressed: () => _play(surah),
                    icon: const Icon(Icons.offline_pin_outlined),
                  ),
                  IconButton(
                    tooltip: 'Delete download',
                    onPressed: () => _delete(surah),
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
                ] else
                  IconButton(
                    tooltip: 'Download for offline playback',
                    onPressed: () => _startDownload(surah),
                    icon: const Icon(Icons.download_rounded),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
