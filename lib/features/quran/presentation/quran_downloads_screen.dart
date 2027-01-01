import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/design_system/noor_tokens.dart';
import '../../../core/content/content_providers.dart';
import '../audio/quran_audio_downloads.dart';
import '../audio/quran_audio_controller.dart';
import '../data/surah_meta_data.dart';

class QuranDownloadsScreen extends ConsumerStatefulWidget {
  const QuranDownloadsScreen({super.key});

  @override
  ConsumerState<QuranDownloadsScreen> createState() => _QuranDownloadsScreenState();
}

class _QuranDownloadsScreenState extends ConsumerState<QuranDownloadsScreen> {
  final _downloads = QuranAudioDownloads();
  late Future<List<File>> _files;
  late Future<List<Map<String, Object?>>> _transfers;
  TabController? _tabController;
  bool _wasDownloadsTab = false;

  @override
  void initState() {
    super.initState();
    _files = _downloads.listDownloaded();
    _transfers = _loadTransfers();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = DefaultTabController.maybeOf(context);
    if (controller == _tabController) return;
    _tabController?.removeListener(_onTabChanged);
    _tabController = controller;
    _wasDownloadsTab = controller?.index == 2;
    controller?.addListener(_onTabChanged);
  }

  void _onTabChanged() {
    final controller = _tabController;
    if (controller == null) return;
    final selected = controller.index == 2 && !controller.indexIsChanging;
    if (selected && !_wasDownloadsTab) _refresh();
    _wasDownloadsTab = selected;
  }

  @override
  void dispose() {
    _tabController?.removeListener(_onTabChanged);
    super.dispose();
  }

  Future<List<Map<String, Object?>>> _loadTransfers() async {
    try {
      return await ref.read(databaseProvider).query(
        'quran_audio_download',
        columns: ['reciter_id', 'surah', 'reciter_name', 'status',
          'downloaded_bytes', 'expected_bytes', 'updated_at'],
        where: "status != ?",
        whereArgs: ['downloaded'],
        orderBy: 'updated_at DESC',
      );
    } catch (_) {
      return const [];
    }
  }

  void _refresh() => setState(() {
    _files = _downloads.listDownloaded();
    _transfers = _loadTransfers();
  });

  Future<int> _totalBytes(List<File> files) async {
    var total = 0;
    for (final file in files) {
      try {
        if (await file.exists()) total += await file.length();
      } on FileSystemException {
        // A file may be removed while this screen is refreshing.
      }
    }
    return total;
  }

  Future<int> _fileSize(File file) async {
    try {
      return await file.exists() ? await file.length() : 0;
    } on FileSystemException {
      return 0;
    }
  }

  int? _surahNumber(File file) {
    final match = RegExp(r'surah_(\d{3})\.mp3$', caseSensitive: false)
        .firstMatch(file.uri.pathSegments.last);
    final value = int.tryParse(match?.group(1) ?? '');
    return value != null && value >= 1 && value <= 114 ? value : null;
  }

  String _reciter(File file) => file.uri.pathSegments.last.startsWith('luhaidan_')
      ? 'Sheikh Muhammad Al-Luhaidan'
      : 'Mishary Rashid Alafasy';

  String _size(int bytes) {
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _remove(File file, String title) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove download?'),
        content: Text('Remove $title from this device? You can download it again later.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Remove')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final name = file.uri.pathSegments.last;
      final reciterId = name.startsWith('luhaidan_')
          ? 'mp3quran:luhaidan'
          : 'mp3quran:123';
      final surah = _surahNumber(file);
      final audio = QuranAudioController.instance;
      if (surah != null &&
          audio.playingSurah == surah &&
          audio.playingReciterId == reciterId) {
        await audio.stop();
      }
      await _downloads.remove(file);
      if (surah != null) {
        try {
          await ref.read(databaseProvider).delete(
            'quran_audio_download',
            where: 'reciter_id = ? AND surah = ?',
            whereArgs: [reciterId, surah],
          );
        } catch (_) {
          // The audio file is already removed; the next download will repair
          // its catalogue record.
        }
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Download removed.')));
        _refresh();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not remove this download.')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FutureBuilder<List<File>>(
      future: _files,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.cloud_off_outlined, size: 36),
              const SizedBox(height: 10),
              const Text('Could not load your audio downloads.'),
              TextButton(onPressed: _refresh, child: const Text('Try again')),
            ]),
          );
        }
        final files = snapshot.data ?? const <File>[];
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer.withValues(alpha: .55),
                  borderRadius: BorderRadius.circular(NoorRadius.card),
                ),
                child: Row(children: [
                  Icon(Icons.offline_pin_rounded, color: theme.colorScheme.primary, size: 30),
                  const SizedBox(width: 14),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${files.length} recitations saved', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 3),
                    FutureBuilder<int>(
                      future: _totalBytes(files),
                      builder: (context, sizeSnapshot) => Text(
                        '${sizeSnapshot.hasData ? _size(sizeSnapshot.data!) : 'Calculating storage…'} stored on this device',
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ),
                  ])),
                  IconButton(onPressed: _refresh, tooltip: 'Refresh downloads', icon: const Icon(Icons.refresh_rounded)),
                  const SizedBox(width: 4),
                  FilledButton.tonalIcon(
                    onPressed: () => DefaultTabController.of(context).animateTo(1),
                    icon: const Icon(Icons.headphones_rounded, size: 18),
                    label: const Text('Browse'),
                  ),
                ]),
              ),
            ),
            FutureBuilder<List<Map<String, Object?>>>(
              future: _transfers,
              builder: (context, transferSnapshot) {
                final transfers = transferSnapshot.data ?? const [];
                if (transfers.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Download activity', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 8),
                          for (final transfer in transfers.take(4))
                            Builder(builder: (context) {
                              final downloaded = (transfer['downloaded_bytes'] as num?)?.toInt() ?? 0;
                              final expected = (transfer['expected_bytes'] as num?)?.toInt() ?? 0;
                              final progress = expected > 0
                                  ? (downloaded / expected).clamp(0.0, 1.0).toDouble()
                                  : null;
                              final status = transfer['status']?.toString() ?? 'pending';
                              final surah = (transfer['surah'] as num?)?.toInt();
                              final name = transfer['reciter_name']?.toString() ?? 'Recitation';
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(children: [
                                      Expanded(child: Text(
                                        surah != null && surah >= 1 && surah <= 114
                                            ? '${surahMetaData[surah - 1].transliteration} · $name'
                                            : name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      )),
                                      Text(status == 'failed' ? 'Failed' : status == 'downloading' ? 'Downloading' : status),
                                    ]),
                                    const SizedBox(height: 5),
                                    if (status == 'downloading')
                                      LinearProgressIndicator(value: progress)
                                    else if (status == 'failed')
                                      Text('Open Listen to retry this download.', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                                  ],
                                ),
                              );
                            }),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            Expanded(
              child: files.isEmpty
                  ? Center(child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.headphones_outlined, size: 42, color: theme.colorScheme.onSurfaceVariant),
                        const SizedBox(height: 12),
                        Text('No audio downloaded yet', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        Text('Your saved Surah recitations will appear here for offline listening.', textAlign: TextAlign.center, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                      ]),
                    ))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: files.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final file = files[index];
                        final number = _surahNumber(file);
                        final meta = number == null ? null : surahMetaData[number - 1];
                        final title = meta?.transliteration ?? file.uri.pathSegments.last;
                        return Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: theme.colorScheme.primaryContainer,
                              child: Icon(Icons.music_note_rounded, color: theme.colorScheme.primary),
                            ),
                            title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: FutureBuilder<int>(
                              future: _fileSize(file),
                              builder: (context, sizeSnapshot) => Text(
                                '${_reciter(file)} · ${sizeSnapshot.hasData ? _size(sizeSnapshot.data!) : 'Checking file…'}',
                              ),
                            ),
                            trailing: IconButton(
                              tooltip: 'Remove download',
                              onPressed: () => _remove(file, title),
                              icon: const Icon(Icons.delete_outline_rounded),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}
