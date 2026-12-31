import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../quran/audio/quran_audio_downloads.dart';
import '../../wallpaper_studio/data/wallpaper_auto_engine.dart';

class StorageManagementScreen extends StatefulWidget {
  const StorageManagementScreen({super.key});

  @override
  State<StorageManagementScreen> createState() => _StorageManagementScreenState();
}

class _StorageManagementScreenState extends State<StorageManagementScreen> {
  final _downloads = QuranAudioDownloads();
  bool _loading = true;
  List<File> _files = const [];
  String? _error;
  int _generationCount = 0;
  int _generationBytes = 0;
  int _personalWallpaperBytes = 0;
  int _downloadedFontBytes = 0;
  int _temporaryCacheBytes = 0;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<int> _directoryBytes(Directory directory) async {
    if (!await directory.exists()) return 0;
    var bytes = 0;
    await for (final entity in directory.list(recursive: true, followLinks: false)) {
      if (entity is File) {
        try {
          bytes += await entity.length();
        } on FileSystemException {
          // A file may disappear while the OS clears temporary data.
        }
      }
    }
    return bytes;
  }

  Future<void> _reload() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final files = await _downloads.listDownloaded();
      final prefs = await SharedPreferences.getInstance();
      final generationRoot = await resolveGenerationRoot(prefs);
      var generationCount = 0;
      var generationBytes = 0;
      if (await generationRoot.exists()) {
        final generationId = RegExp(r'^g-[0-9a-z]+-[0-9a-f]+
      final support = await getApplicationSupportDirectory();
      final personalWallpaperBytes = await _directoryBytes(
        Directory('${support.path}/noor_wallpapers'),
      );
      final downloadedFontBytes = await _directoryBytes(
        Directory('${support.path}/fonts'),
      );
      final temporaryCacheBytes =
          await _directoryBytes(await getTemporaryDirectory()) +
          await _directoryBytes(await getApplicationCacheDirectory());
      if (!mounted) return;
      setState(() {
        _files = files;
        _generationCount = generationCount;
        _generationBytes = generationBytes;
        _personalWallpaperBytes = personalWallpaperBytes;
        _downloadedFontBytes = downloadedFontBytes;
        _temporaryCacheBytes = temporaryCacheBytes;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Storage information could not be loaded. Please try again.';
        _loading = false;
      });
    }
  }

  int get _audioBytes {
    var total = 0;
    for (final file in _files) {
      try {
        total += file.lengthSync();
      } on FileSystemException {
        // A download may be removed between refreshes.
      }
    }
    return total;
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  String _displayName(File file) {
    final segments = file.uri.pathSegments;
    final name = segments.isEmpty ? file.path : segments.last;
    return name
        .replaceAll(RegExp(r'[_-]+'), ' ')
        .replaceAll(RegExp(r'\.mp3$', caseSensitive: false), '');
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
    final secondary = theme.colorScheme.onSurfaceVariant;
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
              child: ListTile(
                leading: Icon(
                  Icons.offline_bolt_rounded,
                  color: theme.colorScheme.primary,
                ),
                title: const Text('Quran audio downloads'),
                subtitle: Text(
                  _loading
                      ? 'Calculating downloaded audio…'
                      : '${_files.length} recordings · ${_formatBytes(_audioBytes)}',
                ),
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.wallpaper_rounded),
                    title: const Text('Live wallpaper generations'),
                    subtitle: Text(
                      _loading
                          ? 'Checking saved generations…'
                          : '$_generationCount saved · ${_formatBytes(_generationBytes)}',
                    ),
                    trailing: const Icon(Icons.lock_outline_rounded),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.photo_library_outlined),
                    title: const Text('Personal wallpaper library'),
                    subtitle: Text(
                      _loading
                          ? 'Checking saved photos…'
                          : _formatBytes(_personalWallpaperBytes),
                    ),
                    trailing: const Icon(Icons.lock_outline_rounded),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.font_download_outlined),
                    title: const Text('Downloaded Quran fonts'),
                    subtitle: Text(
                      _loading
                          ? 'Checking downloaded fonts…'
                          : _formatBytes(_downloadedFontBytes),
                    ),
                    trailing: const Icon(Icons.lock_outline_rounded),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.cached_rounded),
                    title: const Text('App cache'),
                    subtitle: Text(
                      _loading
                          ? 'Checking cached files…'
                          : _formatBytes(_temporaryCacheBytes),
                    ),
                    trailing: const Icon(Icons.info_outline_rounded),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Wallpaper generations, personal photos and downloaded fonts are protected here. Cache sizes include the app cache and temporary files. Only downloaded audio recordings can be removed below; completed downloads are never automatically deleted.',
              style: theme.textTheme.bodySmall?.copyWith(color: secondary),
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
                  trailing: TextButton(
                    onPressed: _reload,
                    child: const Text('Retry'),
                  ),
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
                      Text('Audio saved for offline listening will appear here.'),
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
                        title: Text(
                          _displayName(_files[i]),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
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
          ],
        ),
      ),
    );
  }
}
);
        await for (final entity in generationRoot.list(
          recursive: false,
          followLinks: false,
        )) {
          if (entity is! Directory || !generationId.hasMatch(
            entity.uri.pathSegments.isEmpty
                ? ''
                : entity.uri.pathSegments.last,
          )) {
            continue;
          }
          generationCount++;
          // Count only files inside real generation folders. Root metadata,
          // abandoned temporary folders and unrelated files are not generation
          // storage and must not inflate the displayed total.
          generationBytes += await _directoryBytes(entity);
        }
      }
      final support = await getApplicationSupportDirectory();
      final personalWallpaperBytes = await _directoryBytes(
        Directory('${support.path}/noor_wallpapers'),
      );
      final downloadedFontBytes = await _directoryBytes(
        Directory('${support.path}/fonts'),
      );
      final temporaryCacheBytes =
          await _directoryBytes(await getTemporaryDirectory()) +
          await _directoryBytes(await getApplicationCacheDirectory());
      if (!mounted) return;
      setState(() {
        _files = files;
        _generationCount = generationCount;
        _generationBytes = generationBytes;
        _personalWallpaperBytes = personalWallpaperBytes;
        _downloadedFontBytes = downloadedFontBytes;
        _temporaryCacheBytes = temporaryCacheBytes;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Storage information could not be loaded. Please try again.';
        _loading = false;
      });
    }
  }

  int get _audioBytes {
    var total = 0;
    for (final file in _files) {
      try {
        total += file.lengthSync();
      } on FileSystemException {
        // A download may be removed between refreshes.
      }
    }
    return total;
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  String _displayName(File file) {
    final segments = file.uri.pathSegments;
    final name = segments.isEmpty ? file.path : segments.last;
    return name
        .replaceAll(RegExp(r'[_-]+'), ' ')
        .replaceAll(RegExp(r'\.mp3$', caseSensitive: false), '');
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
    final secondary = theme.colorScheme.onSurfaceVariant;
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
              child: ListTile(
                leading: Icon(
                  Icons.offline_bolt_rounded,
                  color: theme.colorScheme.primary,
                ),
                title: const Text('Quran audio downloads'),
                subtitle: Text(
                  _loading
                      ? 'Calculating downloaded audio…'
                      : '${_files.length} recordings · ${_formatBytes(_audioBytes)}',
                ),
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.wallpaper_rounded),
                    title: const Text('Live wallpaper generations'),
                    subtitle: Text(
                      _loading
                          ? 'Checking saved generations…'
                          : '$_generationCount saved · ${_formatBytes(_generationBytes)}',
                    ),
                    trailing: const Icon(Icons.lock_outline_rounded),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.photo_library_outlined),
                    title: const Text('Personal wallpaper library'),
                    subtitle: Text(
                      _loading
                          ? 'Checking saved photos…'
                          : _formatBytes(_personalWallpaperBytes),
                    ),
                    trailing: const Icon(Icons.lock_outline_rounded),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.font_download_outlined),
                    title: const Text('Downloaded Quran fonts'),
                    subtitle: Text(
                      _loading
                          ? 'Checking downloaded fonts…'
                          : _formatBytes(_downloadedFontBytes),
                    ),
                    trailing: const Icon(Icons.lock_outline_rounded),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.cached_rounded),
                    title: const Text('App cache'),
                    subtitle: Text(
                      _loading
                          ? 'Checking cached files…'
                          : _formatBytes(_temporaryCacheBytes),
                    ),
                    trailing: const Icon(Icons.info_outline_rounded),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Wallpaper generations, personal photos and downloaded fonts are protected here. Cache sizes include the app cache and temporary files. Only downloaded audio recordings can be removed below; completed downloads are never automatically deleted.',
              style: theme.textTheme.bodySmall?.copyWith(color: secondary),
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
                  trailing: TextButton(
                    onPressed: _reload,
                    child: const Text('Retry'),
                  ),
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
                      Text('Audio saved for offline listening will appear here.'),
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
                        title: Text(
                          _displayName(_files[i]),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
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
          ],
        ),
      ),
    );
  }
}
