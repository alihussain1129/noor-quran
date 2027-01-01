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
    final match = RegExp(r'surah_(\d{3})\.(?:mp3|m4a)$', caseSensitive: false)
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
    final colors = theme.colorScheme;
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
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [colors.primary, colors.primary.withValues(alpha: .82)],
                  ),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: colors.onPrimary.withValues(alpha: .14),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(Icons.offline_pin_rounded, color: colors.onPrimary, size: 24),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Your offline library',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: colors.onPrimary, fontWeight: FontWeight.w800)),
                              const SizedBox(height: 3),
                              Text('Listen to saved recitations anytime.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.onPrimary.withValues(alpha: .82))),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: _refresh,
                          tooltip: 'Refresh downloads',
                          icon: Icon(Icons.refresh_rounded, color: colors.onPrimary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        _DownloadMetric(
                          value: '${files.length}',
                          label: 'RECITATIONS',
                          color: colors.onPrimary,
                        ),
                        const SizedBox(width: 22),
                        FutureBuilder<int>(
                          future: _totalBytes(files),
                          builder: (context, sizeSnapshot) => _DownloadMetric(
                            value: sizeSnapshot.hasData ? _size(sizeSnapshot.data!) : '…',
                            label: 'DEVICE STORAGE',
                            color: colors.onPrimary,
                          ),
                        ),
                        const Spacer(),
                        FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            foregroundColor: colors.primary,
                            backgroundColor: colors.onPrimary,
                          ),
                          onPressed: () => DefaultTabController.of(context).animateTo(1),
                          icon: const Icon(Icons.headphones_rounded, size: 18),
                          label: const Text('Browse'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            FutureBuilder<List<Map<String, Object?>>>(
              future: _transfers,
              builder: (context, transferSnapshot) {
                final transfers = transferSnapshot.data ?? const [];
                if (transfers.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: colors.outlineVariant.withValues(alpha: .55)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Icon(Icons.downloading_rounded, color: colors.primary, size: 19),
                          const SizedBox(width: 8),
                          Text('Download activity',
                            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                        ]),
                        const SizedBox(height: 12),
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
                              padding: const EdgeInsets.only(bottom: 11),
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
                                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                                    )),
                                    const SizedBox(width: 8),
                                    Text(status == 'failed' ? 'Failed' : status == 'downloading' ? 'Downloading' : status,
                                      style: theme.textTheme.labelSmall?.copyWith(
                                        color: status == 'failed' ? colors.error : colors.primary,
                                        fontWeight: FontWeight.w700)),
                                  ]),
                                  const SizedBox(height: 7),
                                  if (status == 'downloading')
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: LinearProgressIndicator(value: progress, minHeight: 5),
                                    )
                                  else if (status == 'failed')
                                    Text('Open Listen to retry this download.',
                                      style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
                                ],
                              ),
                            );
                          }),
                      ],
                    ),
                  ),
                );
              },
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 2, 18, 8),
              child: Row(
                children: [
                  Text('SAVED RECITATIONS',
                    style: theme.textTheme.labelLarge?.copyWith(
                      letterSpacing: 1.05, fontWeight: FontWeight.w800, color: colors.primary)),
                  const Spacer(),
                  Text('${files.length} items',
                    style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant)),
                ],
              ),
            ),
            Expanded(
              child: files.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Container(
                            width: 76,
                            height: 76,
                            decoration: BoxDecoration(
                              color: colors.primaryContainer.withValues(alpha: .65),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(Icons.headphones_outlined, size: 36, color: colors.primary),
                          ),
                          const SizedBox(height: 16),
                          Text('Your library is waiting',
                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                          const SizedBox(height: 6),
                          Text('Browse recitations and download a Surah to listen offline. Your saved audio will appear here.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant)),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: () => DefaultTabController.of(context).animateTo(1),
                            icon: const Icon(Icons.headphones_rounded),
                            label: const Text('Browse recitations'),
                          ),
                        ]),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
                      itemCount: files.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final file = files[index];
                        final number = _surahNumber(file);
                        final meta = number == null ? null : surahMetaData[number - 1];
                        final title = meta?.transliteration ?? file.uri.pathSegments.last;
                        return Container(
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(17),
                            border: Border.all(color: colors.outlineVariant.withValues(alpha: .55)),
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
                            leading: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: colors.primaryContainer.withValues(alpha: .7),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(Icons.music_note_rounded, color: colors.primary),
                            ),
                            title: Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                            subtitle: FutureBuilder<int>(
                              future: _fileSize(file),
                              builder: (context, sizeSnapshot) => Text(
                                '${_reciter(file)} · ${sizeSnapshot.hasData ? _size(sizeSnapshot.data!) : 'Checking file…'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            trailing: IconButton(
                              tooltip: 'Remove download',
                              onPressed: () => _remove(file, title),
                              icon: Icon(Icons.delete_outline_rounded, color: colors.onSurfaceVariant),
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

class _DownloadMetric extends StatelessWidget {
  const _DownloadMetric({required this.value, required this.label, required this.color});
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(
          color: color, fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: color.withValues(alpha: .78), letterSpacing: .65, fontWeight: FontWeight.w700)),
      ],
    );
  }
}
, caseSensitive: false)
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
    final colors = theme.colorScheme;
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
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [colors.primary, colors.primary.withValues(alpha: .82)],
                  ),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: colors.onPrimary.withValues(alpha: .14),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(Icons.offline_pin_rounded, color: colors.onPrimary, size: 24),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Your offline library',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: colors.onPrimary, fontWeight: FontWeight.w800)),
                              const SizedBox(height: 3),
                              Text('Listen to saved recitations anytime.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.onPrimary.withValues(alpha: .82))),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: _refresh,
                          tooltip: 'Refresh downloads',
                          icon: Icon(Icons.refresh_rounded, color: colors.onPrimary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        _DownloadMetric(
                          value: '${files.length}',
                          label: 'RECITATIONS',
                          color: colors.onPrimary,
                        ),
                        const SizedBox(width: 22),
                        FutureBuilder<int>(
                          future: _totalBytes(files),
                          builder: (context, sizeSnapshot) => _DownloadMetric(
                            value: sizeSnapshot.hasData ? _size(sizeSnapshot.data!) : '…',
                            label: 'DEVICE STORAGE',
                            color: colors.onPrimary,
                          ),
                        ),
                        const Spacer(),
                        FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            foregroundColor: colors.primary,
                            backgroundColor: colors.onPrimary,
                          ),
                          onPressed: () => DefaultTabController.of(context).animateTo(1),
                          icon: const Icon(Icons.headphones_rounded, size: 18),
                          label: const Text('Browse'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            FutureBuilder<List<Map<String, Object?>>>(
              future: _transfers,
              builder: (context, transferSnapshot) {
                final transfers = transferSnapshot.data ?? const [];
                if (transfers.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: colors.outlineVariant.withValues(alpha: .55)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Icon(Icons.downloading_rounded, color: colors.primary, size: 19),
                          const SizedBox(width: 8),
                          Text('Download activity',
                            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                        ]),
                        const SizedBox(height: 12),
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
                              padding: const EdgeInsets.only(bottom: 11),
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
                                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                                    )),
                                    const SizedBox(width: 8),
                                    Text(status == 'failed' ? 'Failed' : status == 'downloading' ? 'Downloading' : status,
                                      style: theme.textTheme.labelSmall?.copyWith(
                                        color: status == 'failed' ? colors.error : colors.primary,
                                        fontWeight: FontWeight.w700)),
                                  ]),
                                  const SizedBox(height: 7),
                                  if (status == 'downloading')
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: LinearProgressIndicator(value: progress, minHeight: 5),
                                    )
                                  else if (status == 'failed')
                                    Text('Open Listen to retry this download.',
                                      style: theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
                                ],
                              ),
                            );
                          }),
                      ],
                    ),
                  ),
                );
              },
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 2, 18, 8),
              child: Row(
                children: [
                  Text('SAVED RECITATIONS',
                    style: theme.textTheme.labelLarge?.copyWith(
                      letterSpacing: 1.05, fontWeight: FontWeight.w800, color: colors.primary)),
                  const Spacer(),
                  Text('${files.length} items',
                    style: theme.textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant)),
                ],
              ),
            ),
            Expanded(
              child: files.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Container(
                            width: 76,
                            height: 76,
                            decoration: BoxDecoration(
                              color: colors.primaryContainer.withValues(alpha: .65),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(Icons.headphones_outlined, size: 36, color: colors.primary),
                          ),
                          const SizedBox(height: 16),
                          Text('Your library is waiting',
                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                          const SizedBox(height: 6),
                          Text('Browse recitations and download a Surah to listen offline. Your saved audio will appear here.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant)),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: () => DefaultTabController.of(context).animateTo(1),
                            icon: const Icon(Icons.headphones_rounded),
                            label: const Text('Browse recitations'),
                          ),
                        ]),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
                      itemCount: files.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final file = files[index];
                        final number = _surahNumber(file);
                        final meta = number == null ? null : surahMetaData[number - 1];
                        final title = meta?.transliteration ?? file.uri.pathSegments.last;
                        return Container(
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(17),
                            border: Border.all(color: colors.outlineVariant.withValues(alpha: .55)),
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
                            leading: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: colors.primaryContainer.withValues(alpha: .7),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(Icons.music_note_rounded, color: colors.primary),
                            ),
                            title: Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                            subtitle: FutureBuilder<int>(
                              future: _fileSize(file),
                              builder: (context, sizeSnapshot) => Text(
                                '${_reciter(file)} · ${sizeSnapshot.hasData ? _size(sizeSnapshot.data!) : 'Checking file…'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            trailing: IconButton(
                              tooltip: 'Remove download',
                              onPressed: () => _remove(file, title),
                              icon: Icon(Icons.delete_outline_rounded, color: colors.onSurfaceVariant),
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

class _DownloadMetric extends StatelessWidget {
  const _DownloadMetric({required this.value, required this.label, required this.color});
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(
          color: color, fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: color.withValues(alpha: .78), letterSpacing: .65, fontWeight: FontWeight.w700)),
      ],
    );
  }
}
