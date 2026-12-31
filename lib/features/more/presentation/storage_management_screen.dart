import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../quran/audio/quran_audio_downloads.dart';

class StorageManagementScreen extends StatefulWidget {
  const StorageManagementScreen({super.key});

  @override
  State<StorageManagementScreen> createState() => _StorageManagementScreenState();
}

class _StorageManagementScreenState extends State<StorageManagementScreen> {
  final QuranAudioDownloads _downloads = QuranAudioDownloads();
  bool _loading = true;
  List<File> _files = const [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final files = await _downloads.listDownloaded();
      if (!mounted) return;
      setState(() {
        _files = files;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Downloaded audio could not be loaded. Please try again.';
        _loading = false;
      });
    }
  }

  int get _totalBytes => _files.fold<int>(
        0,
        (total, file) {
          try {
            return total + file.lengthSync();
          } on FileSystemException {
            return total;
          }
        },
      );

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  String _displayName(File file) {
    final name = file.uri.pathSegments.isEmpty
        ? file.path
        : file.uri.pathSegments.last;
    return name.replaceAll(RegExp(r'[_-]+'), ' ').replaceAll(RegExp(r'\.mp3$', caseSensitive: false), '');
  }

  Future<void> _remove(File file) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove downloaded recording?'),
        content: Text(
          '“${_displayName(file)}” will be removed from this device. You can download it again later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await _downloads.remove(file);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Downloaded recording removed.')),
      );
      await _reload();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not remove this recording.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Storage & downloads'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _reload,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    Icon(Icons.offline_bolt_rounded, color: theme.colorScheme.primary, size: 30),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Quran audio downloads', style: theme.textTheme.titleMedium),
                          const SizedBox(height: 4),
                          Text(
                            _loading
                                ? 'Calculating downloaded audio…'
                                : '${_files.length} recordings · ${_formatBytes(_totalBytes)}',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Only recordings you choose below can be removed. Noor never automatically deletes completed audio downloads.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            if (_loading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(28),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (_error != null)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.error_outline_rounded),
                  title: Text(_error!),
                  trailing: TextButton(onPressed: _reload, child: const Text('Retry')),
                ),
              )
            else if (_files.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Icon(Icons.download_for_offline_outlined, size: 36),
                      SizedBox(height: 10),
                      Text('No downloaded recordings'),
                      SizedBox(height: 4),
                      Text('Audio you save for offline listening will appear here.'),
                    ],
                  ),
                ),
              )
            else ...[
              Text('Saved recordings', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    for (var i = 0; i < _files.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.audio_file_rounded),
                        title: Text(_displayName(_files[i]), maxLines: 2, overflow: TextOverflow.ellipsis),
                        subtitle: Text(() {
                          try {
                            return '${_formatBytes(_files[i].lengthSync())} · ${DateFormat.yMMMd().format(_files[i].lastModifiedSync())}';
                          } on FileSystemException {
                            return 'File details unavailable';
                          }
                        }()),
                        trailing: IconButton(
                          tooltip: 'Remove download',
                          onPressed: () => _remove(_files[i]),
                          icon: const Icon(Icons.delete_outline_rounded),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            Text(
              'Your personal wallpapers, wallpaper generations, Quran data and settings are not changed from this screen.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
