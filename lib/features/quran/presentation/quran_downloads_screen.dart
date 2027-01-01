import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/content/content_providers.dart';
import '../data/quran_providers.dart';
import '../audio/quran_audio_downloads.dart';
import '../audio/quran_audio_controller.dart';
import '../data/surah_meta_data.dart';

class QuranDownloadsScreen extends ConsumerStatefulWidget {
  const QuranDownloadsScreen({super.key, this.onBrowseRecitations});

  final VoidCallback? onBrowseRecitations;

  @override
  ConsumerState<QuranDownloadsScreen> createState() =>
      _QuranDownloadsScreenState();
}

class _QuranDownloadsScreenState extends ConsumerState<QuranDownloadsScreen> {
  final _downloads = QuranAudioDownloads();
  late Future<List<File>> _files;
  late Future<List<Map<String, Object?>>> _transfers;

  @override
  void initState() {
    super.initState();
    _files = _downloads.listDownloaded();
    _transfers = _loadTransfers();
  }

  void _browseRecitations() {
    final callback = widget.onBrowseRecitations;
    if (callback != null) {
      callback();
    } else {
      context.go('/quran?tab=listen');
    }
  }

  Future<List<Map<String, Object?>>> _loadTransfers() async {
    try {
      return await ref.read(databaseProvider).query(
        'quran_audio_download',
        columns: [
          'reciter_id',
          'surah',
          'reciter_name',
          'status',
          'downloaded_bytes',
          'expected_bytes',
          'updated_at',
        ],
        where: 'status != ?',
        whereArgs: ['downloaded'],
        orderBy: 'updated_at DESC',
      );
    } catch (_) {
      return const [];
    }
  }

  void _refresh() {
    setState(() {
      _files = _downloads.listDownloaded();
      _transfers = _loadTransfers();
    });
  }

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
    final match = RegExp(
      r'surah_(\d{3})\.(?:mp3|m4a)$',
      caseSensitive: false,
    ).firstMatch(file.uri.pathSegments.last);
    final value = int.tryParse(match?.group(1) ?? '');
    return value != null && value >= 1 && value <= 114 ? value : null;
  }

  String _reciter(File file) =>
      file.uri.pathSegments.last.startsWith('luhaidan_')
          ? 'Sheikh Muhammad Al-Luhaidan'
          : 'Mishary Rashid Alafasy';

  String _size(int bytes) {
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(0)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _remove(File file, String title) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove download?'),
        content: Text(
          'Remove $title from this device? You can download it again later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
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
          // The next download will repair its catalogue record.
        }
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Download removed.')),
        );
        _refresh();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not remove this download.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest
                  .withValues(alpha: .45),
              borderRadius: BorderRadius.circular(13),
            ),
            child: TabBar(
              dividerColor: Colors.transparent,
              indicatorSize: TabBarIndicatorSize.tab,
              indicator: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(10),
              ),
              labelColor: Theme.of(context).colorScheme.primary,
              unselectedLabelColor:
                  Theme.of(context).colorScheme.onSurfaceVariant,
              labelStyle: const TextStyle(fontWeight: FontWeight.w700),
              tabs: const [
                Tab(text: 'Audio'),
                Tab(text: 'Quran Text'),
              ],
            ),
          ),
        ),
        Expanded(
          child: TabBarView(
            children: [
              _buildAudioDownloads(context),
              const _QuranTextDownloadTab(),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _buildAudioDownloads(BuildContext context) {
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
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.cloud_off_outlined,
                      size: 32, color: colors.onSurfaceVariant),
                  const SizedBox(height: 10),
                  const Text('Could not load your audio downloads.'),
                  TextButton(
                    onPressed: _refresh,
                    child: const Text('Try again'),
                  ),
                ],
              ),
            ),
          );
        }

        final files = snapshot.data ?? const <File>[];
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${files.length} saved ${files.length == 1 ? 'recitation' : 'recitations'}',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colors.onSurface,
                          ),
                        ),
                        const SizedBox(height: 3),
                        FutureBuilder<int>(
                          future: _totalBytes(files),
                          builder: (context, sizeSnapshot) => Text(
                            sizeSnapshot.hasData
                                ? '${_size(sizeSnapshot.data!)} stored on this device'
                                : 'Calculating storage…',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _refresh,
                    tooltip: 'Refresh downloads',
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                  const SizedBox(width: 4),
                  FilledButton.tonalIcon(
                    onPressed: _browseRecitations,
                    icon: const Icon(Icons.headphones_rounded, size: 18),
                    label: const Text('Browse'),
                  ),
                ],
              ),
            ),
            _buildActivity(context),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 6),
              child: Row(
                children: [
                  Text(
                    'SAVED AUDIO',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w800,
                      letterSpacing: .9,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${files.length} items',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: files.isEmpty
                  ? _emptyAudioState(context)
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(12, 2, 12, 20),
                      itemCount: files.length,
                      separatorBuilder: (_, _) => Divider(
                        height: 1,
                        indent: 62,
                        color: colors.outlineVariant.withValues(alpha: .55),
                      ),
                      itemBuilder: (context, index) {
                        final file = files[index];
                        final number = _surahNumber(file);
                        final meta =
                            number == null ? null : surahMetaData[number - 1];
                        final title =
                            meta?.transliteration ??
                            file.uri.pathSegments.last;
                        return ListTile(
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 8),
                          leading: Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: colors.primaryContainer
                                  .withValues(alpha: .55),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.graphic_eq_rounded,
                              color: colors.primary,
                              size: 21,
                            ),
                          ),
                          title: Text(
                            title,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: FutureBuilder<int>(
                            future: _fileSize(file),
                            builder: (context, sizeSnapshot) => Text(
                              '${_reciter(file)} · ${sizeSnapshot.hasData ? _size(sizeSnapshot.data!) : 'Checking size…'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          trailing: IconButton(
                            tooltip: 'Remove download',
                            onPressed: () => _remove(file, title),
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              color: colors.onSurfaceVariant,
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

  Widget _buildActivity(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return FutureBuilder<List<Map<String, Object?>>>(
      future: _transfers,
      builder: (context, snapshot) {
        final transfers = snapshot.data ?? const [];
        if (transfers.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Divider(color: colors.outlineVariant.withValues(alpha: .55)),
              const SizedBox(height: 5),
              Row(
                children: [
                  Icon(Icons.downloading_rounded,
                      size: 17, color: colors.primary),
                  const SizedBox(width: 7),
                  Text(
                    'Download activity',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              for (final transfer in transfers.take(4))
                _TransferRow(transfer: transfer),
            ],
          ),
        );
      },
    );
  }

  Widget _emptyAudioState(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.headphones_outlined,
              size: 38,
              color: colors.primary.withValues(alpha: .8),
            ),
            const SizedBox(height: 14),
            Text(
              'No saved recitations yet',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Browse recitations and download a Surah to listen offline.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.tonalIcon(
              onPressed: _browseRecitations,
              icon: const Icon(Icons.headphones_rounded),
              label: const Text('Browse recitations'),
            ),
          ],
        ),
      ),
    );
  }
}

class _TransferRow extends StatelessWidget {
  const _TransferRow({required this.transfer});

  final Map<String, Object?> transfer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final downloaded =
        (transfer['downloaded_bytes'] as num?)?.toInt() ?? 0;
    final expected = (transfer['expected_bytes'] as num?)?.toInt() ?? 0;
    final progress = expected > 0
        ? (downloaded / expected).clamp(0.0, 1.0).toDouble()
        : null;
    final status = transfer['status']?.toString() ?? 'pending';
    final surah = (transfer['surah'] as num?)?.toInt();
    final name = transfer['reciter_name']?.toString() ?? 'Recitation';
    final title = surah != null && surah >= 1 && surah <= 114
        ? '${surahMetaData[surah - 1].transliteration} · $name'
        : name;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                status == 'failed'
                    ? 'Failed'
                    : status == 'downloading'
                        ? 'Downloading'
                        : status,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: status == 'failed' ? colors.error : colors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          if (status == 'downloading') ...[
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(value: progress, minHeight: 4),
            ),
          ] else if (status == 'failed') ...[
            const SizedBox(height: 3),
            Text(
              'Open Listen to retry this download.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _QuranTextDownloadTab extends ConsumerWidget {
  const _QuranTextDownloadTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final summary = ref.watch(offlineContentSummaryProvider);
    final indopak = ref.watch(indopakEditionInstalledProvider);

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
      children: [
        Text(
          'Installed editions',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Verified Quran text available for offline reading.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 14),
        _EditionStatusRow(
          icon: Icons.menu_book_rounded,
          title: 'Uthmani script',
          subtitle: summary.when(
            data: (value) =>
                '${value.quranAyahCount} Arabic Ayahs stored on this device',
            loading: () => 'Checking installed Quran text…',
            error: (_, _) => 'Arabic Quran text is managed locally',
          ),
          status: 'Installed',
          installed: true,
        ),
        Divider(
          height: 1,
          indent: 52,
          color: colors.outlineVariant.withValues(alpha: .55),
        ),
        indopak.when(
          data: (installed) => _EditionStatusRow(
            icon: Icons.translate_rounded,
            title: 'IndoPak Nastaleeq',
            subtitle: installed
                ? 'Available in Quran Settings'
                : 'Requires the complete verified text and compatible font',
            status: installed ? 'Installed' : 'Not installed',
            installed: installed,
          ),
          loading: () => const _EditionStatusRow(
            icon: Icons.translate_rounded,
            title: 'IndoPak Nastaleeq',
            subtitle: 'Checking installed text and font…',
            status: 'Checking',
            installed: false,
            loading: true,
          ),
          error: (_, _) => _EditionStatusRow(
            icon: Icons.translate_rounded,
            title: 'IndoPak Nastaleeq',
            subtitle: 'Could not verify this edition right now.',
            status: 'Unavailable',
            installed: false,
            failed: true,
          ),
        ),
        const SizedBox(height: 18),
        OutlinedButton.icon(
          onPressed: () => context.push('/quran/settings'),
          icon: const Icon(Icons.tune_rounded),
          label: const Text('Quran reading settings'),
        ),
        const SizedBox(height: 12),
        Text(
          'Quran text editions are installed only as complete, integrity-checked content. This screen reports installed editions and does not start an unverified text download.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
            height: 1.45,
          ),
        ),
      ],
    );
  }
}

class _EditionStatusRow extends StatelessWidget {
  const _EditionStatusRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.status,
    required this.installed,
    this.loading = false,
    this.failed = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String status;
  final bool installed;
  final bool loading;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final statusColor = failed
        ? colors.error
        : installed
            ? colors.primary
            : colors.onSurfaceVariant;

    return ListTile(
      contentPadding: EdgeInsets.zero,
      minLeadingWidth: 38,
      leading: Icon(icon, color: colors.primary, size: 23),
      title: Text(
        title,
        style: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 3),
        child: Text(subtitle),
      ),
      trailing: loading
          ? const SizedBox(
              width: 17,
              height: 17,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(
              status,
              style: theme.textTheme.labelSmall?.copyWith(
                color: statusColor,
                fontWeight: FontWeight.w700,
              ),
            ),
    );
  }
}
