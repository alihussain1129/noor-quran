import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const wallpaperLibraryKey = 'wallpaper.library.v1';
const wallpaperFoldersKey = 'wallpaper.library.folders.v1';

class WallpaperImageEntry {
  const WallpaperImageEntry({
    required this.id, required this.name, required this.path,
    required this.enabled, required this.createdAt, required this.size,
    this.sourceUrl, this.filePageUrl, this.license, this.licenseUrl, this.artist,
    this.collection = 'Imported',
  });
  final String id;
  final String name;
  final String path;
  final bool enabled;
  final int createdAt;
  final int size;
  final String? sourceUrl;
  final String? filePageUrl;
  final String? license;
  final String? licenseUrl;
  final String? artist;
  final String collection;

  Map<String, Object?> toJson() => {
    'id': id, 'name': name, 'path': path, 'enabled': enabled,
    'createdAt': createdAt, 'size': size,
    'sourceUrl': sourceUrl, 'filePageUrl': filePageUrl,
    'license': license, 'licenseUrl': licenseUrl, 'artist': artist,
    'collection': collection,
  };

  factory WallpaperImageEntry.fromJson(Map<String, Object?> json) =>
      WallpaperImageEntry(
        id: json['id'] as String,
        name: json['name'] as String? ?? 'My wallpaper',
        path: json['path'] as String,
        enabled: json['enabled'] as bool? ?? true,
        createdAt: json['createdAt'] as int? ?? 0,
        size: json['size'] as int? ?? 0,
        sourceUrl: json['sourceUrl'] as String?,
        filePageUrl: json['filePageUrl'] as String?,
        license: json['license'] as String?,
        licenseUrl: json['licenseUrl'] as String?,
        artist: json['artist'] as String?,
        collection: json['collection'] as String? ?? 'Imported',
      );
}

/// Private, offline-first image collection. Removing an entry deletes only
/// Noor's private copy; the original in the phone gallery is never touched.
class WallpaperLibraryStore {
  WallpaperLibraryStore(this.prefs, {this.directory});
  final SharedPreferences prefs;
  final Directory? directory;

  Future<Directory> _root() async {
    final root = directory ??
        Directory(p.join((await getApplicationSupportDirectory()).path, 'noor_wallpapers'));
    await root.create(recursive: true);
    return root;
  }

  Future<List<WallpaperImageEntry>> load() async {
    await _removeLegacyDownloadedPhotos();
    final raw = prefs.getString(wallpaperLibraryKey);
    if (raw == null) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final root = await _root();
      final entries = <WallpaperImageEntry>[];
      for (final item in decoded) {
        if (item is! Map) continue;
        final entry = WallpaperImageEntry.fromJson(Map<String, Object?>.from(item));
        final file = File(entry.path);
        if (p.isWithin(root.path, file.path) && await file.exists()) entries.add(entry);
      }
      return entries;
    } catch (_) {
      return const [];
    }
  }

  /// Removes legacy internet/bundled photographs from earlier versions.
  /// Personal photos imported from the phone gallery are always preserved.
  Future<void> _removeLegacyDownloadedPhotos() async {
    final raw = prefs.getString(wallpaperLibraryKey);
    if (raw == null) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      final keep = <WallpaperImageEntry>[];
      final remove = <WallpaperImageEntry>[];
      for (final item in decoded) {
        if (item is! Map) continue;
        try {
          final entry = WallpaperImageEntry.fromJson(
            Map<String, Object?>.from(item),
          );
          (entry.sourceUrl == null ? keep : remove).add(entry);
        } catch (_) {
          // Ignore malformed legacy entries; retain valid gallery photos.
        }
      }
      if (remove.isEmpty) return;
      await _save(keep);
      final root = await _root();
      for (final entry in remove) {
        final file = File(entry.path);
        if (p.isWithin(root.path, file.path)) {
          try {
            if (await file.exists()) await file.delete();
          } on FileSystemException {
            // Metadata is already removed; a leftover file is harmless.
          }
        }
      }
    } catch (_) {
      // Do not risk changing a library that cannot be decoded safely.
    }
  }

  Future<WallpaperImageEntry> importImage(
    File source, {
    String? displayName,
    String collection = 'Unsorted',
  }) async {
    if (!await source.exists()) throw const FileSystemException('Selected image does not exist.');
    final size = await source.length();
    if (size <= 0 || size > 25 * 1024 * 1024) {
      throw const FormatException('Image must be smaller than 25 MB.');
    }
    final handle = await source.open();
    late final Uint8List header;
    try {
      header = Uint8List.fromList(await handle.read(12));
    } finally {
      await handle.close();
    }
    // Some Android gallery providers (notably Samsung's) return a valid
    // WebP/PNG image with a .jpg or .jpeg display name. Trust the file
    // signature, not the provider's extension, and store it with the
    // matching extension so the renderer can reopen it reliably.
    final ext = _imageExtensionForHeader(header);
    if (ext == null) {
      throw const FormatException('Choose a valid JPG, PNG or WebP image.');
    }
    final root = await _root();
    final id = '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${Random.secure().nextInt(0x7fffffff).toRadixString(16)}';
    final target = File(p.join(root.path, '$id$ext'));
    try {
      await source.copy(target.path);
      final entry = WallpaperImageEntry(
        id: id,
        name: (displayName == null || displayName.trim().isEmpty)
            ? p.basenameWithoutExtension(source.path) : displayName.trim(),
        path: target.path, enabled: true,
        createdAt: DateTime.now().millisecondsSinceEpoch,
        size: size,
        collection: collection.trim().isEmpty ? 'Unsorted' : collection.trim(),
      );
      final current = await load();
      await _save([...current, entry]);
      return entry;
    } catch (_) {
      // Only remove Noor's private copy. The selected gallery original is
      // never modified or deleted when a library write fails.
      if (await target.exists()) await target.delete();
      rethrow;
    }
  }

  Future<WallpaperImageEntry> importBytes(
    Uint8List bytes, {
    required String fileExtension,
    required String displayName,
    String? sourceUrl,
    String? filePageUrl,
    String? license,
    String? licenseUrl,
    String? artist,
    String collection = 'Other',
  }) async {
    final ext = fileExtension.toLowerCase();
    if (!const ['.jpg', '.jpeg', '.png', '.webp'].contains(ext)) {
      throw const FormatException('Choose a JPG, PNG or WebP image.');
    }
    if (bytes.isEmpty || bytes.length > 25 * 1024 * 1024) {
      throw const FormatException('Image must be smaller than 25 MB.');
    }
    _validateImageHeader(bytes, ext);
    final current = await load();
    if (sourceUrl != null) {
      for (final existing in current) {
        if (existing.sourceUrl == sourceUrl) return existing;
      }
    }
    final root = await _root();
    final id = '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${Random.secure().nextInt(0x7fffffff).toRadixString(16)}';
    final target = File(p.join(root.path, '$id$ext'));
    try {
      await target.writeAsBytes(bytes, flush: true);
      final entry = WallpaperImageEntry(
        id: id,
        name: displayName.trim().isEmpty ? 'Downloaded wallpaper' : displayName.trim(),
        path: target.path,
        enabled: true,
        createdAt: DateTime.now().millisecondsSinceEpoch,
        size: bytes.length,
        sourceUrl: sourceUrl,
        filePageUrl: filePageUrl,
        license: license,
        licenseUrl: licenseUrl,
        artist: artist,
        collection: collection,
      );
      await _save([...current, entry]);
      return entry;
    } catch (_) {
      // Roll back an unregistered download so failed metadata writes do not
      // leave untracked files in the private wallpaper directory.
      if (await target.exists()) await target.delete();
      rethrow;
    }
  }

  /// Returns saved folder names plus folders already present on older entries.
  Future<List<String>> loadFolders() async {
    final names = <String>{'Unsorted'};
    final raw = prefs.getStringList(wallpaperFoldersKey) ?? const <String>[];
    names.addAll(raw.map((name) => name.trim()).where((name) => name.isNotEmpty));
    for (final entry in await load()) {
      if (entry.sourceUrl == null && entry.collection.trim().isNotEmpty) {
        names.add(entry.collection.trim());
      }
    }
    return names.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  }

  Future<void> createFolder(String name) async {
    final normalized = name.trim();
    if (normalized.isEmpty || normalized.length > 40) {
      throw const FormatException('Folder names must be between 1 and 40 characters.');
    }
    final folders = await loadFolders();
    if (folders.any((folder) => folder.toLowerCase() == normalized.toLowerCase())) {
      throw StateError('A folder with that name already exists.');
    }
    final saved = await prefs.setStringList(wallpaperFoldersKey, [...folders, normalized]);
    if (!saved) throw StateError('Could not save the wallpaper folder.');
  }

  Future<void> moveToFolder(Iterable<String> ids, String folder) async {
    final target = folder.trim();
    if (target.isEmpty) throw const FormatException('Choose a folder name.');
    final wanted = ids.toSet();
    if (wanted.isEmpty) return;
    final current = await load();
    var changed = false;
    final updated = current.map((entry) {
      if (wanted.contains(entry.id) &&
          entry.sourceUrl == null &&
          entry.collection != target) {
        changed = true;
        return WallpaperImageEntry(
          id: entry.id, name: entry.name, path: entry.path,
          enabled: entry.enabled, createdAt: entry.createdAt, size: entry.size,
          sourceUrl: entry.sourceUrl, filePageUrl: entry.filePageUrl,
          license: entry.license, licenseUrl: entry.licenseUrl,
          artist: entry.artist, collection: target,
        );
      }
      return entry;
    }).toList();
    if (changed) await _save(updated);
    final folders = await loadFolders();
    if (!folders.any((value) => value.toLowerCase() == target.toLowerCase())) {
      final saved = await prefs.setStringList(wallpaperFoldersKey, [...folders, target]);
      if (!saved) throw StateError('Photos moved, but the folder list could not be saved.');
    }
  }

  Future<void> renameFolder(String oldName, String newName) async {
    final target = newName.trim();
    if (target.isEmpty || target.length > 40) {
      throw const FormatException('Folder names must be between 1 and 40 characters.');
    }
    if (oldName == 'Unsorted') {
      throw StateError('The Unsorted folder cannot be renamed.');
    }
    final folders = await loadFolders();
    if (folders.any((name) => name.toLowerCase() == target.toLowerCase())) {
      throw StateError('A folder with that name already exists.');
    }
    final current = await load();
    final updated = current.map((entry) {
      if (entry.sourceUrl == null && entry.collection == oldName) {
        return WallpaperImageEntry(
          id: entry.id, name: entry.name, path: entry.path,
          enabled: entry.enabled, createdAt: entry.createdAt, size: entry.size,
          sourceUrl: entry.sourceUrl, filePageUrl: entry.filePageUrl,
          license: entry.license, licenseUrl: entry.licenseUrl,
          artist: entry.artist, collection: target,
        );
      }
      return entry;
    }).toList();
    await _save(updated);
    final next = folders.where((name) => name != oldName).toList()..add(target);
    if (!await prefs.setStringList(wallpaperFoldersKey, next)) {
      throw StateError('Folder photos were renamed, but folder metadata could not be saved.');
    }
  }

  Future<void> deleteFolder(String name) async {
    if (name == 'Unsorted') {
      throw StateError('The Unsorted folder cannot be deleted.');
    }
    final current = await load();
    final updated = current.map((entry) {
      if (entry.sourceUrl == null && entry.collection == name) {
        return WallpaperImageEntry(
          id: entry.id, name: entry.name, path: entry.path,
          enabled: entry.enabled, createdAt: entry.createdAt, size: entry.size,
          sourceUrl: entry.sourceUrl, filePageUrl: entry.filePageUrl,
          license: entry.license, licenseUrl: entry.licenseUrl,
          artist: entry.artist, collection: 'Unsorted',
        );
      }
      return entry;
    }).toList();
    await _save(updated);
    final folders = (await loadFolders()).where((folder) => folder != name).toList();
    if (!await prefs.setStringList(wallpaperFoldersKey, folders)) {
      throw StateError('Photos were moved to Unsorted, but folder metadata could not be saved.');
    }
  }

  Future<void> setEnabled(String id, bool enabled) =>
      setEnabledMany([id], enabled);

  /// Updates a whole selection in one library read and one preferences write.
  /// This avoids repeated JSON parsing and disk checks for bulk Select/Unselect.
  Future<void> setEnabledMany(Iterable<String> ids, bool enabled) async {
    final wanted = ids.toSet();
    if (wanted.isEmpty) return;
    final current = await load();
    var changed = false;
    final updated = [
      for (final e in current)
        if (wanted.contains(e.id) && e.enabled != enabled)
          WallpaperImageEntry(
            id: e.id,
            name: e.name,
            path: e.path,
            enabled: enabled,
            createdAt: e.createdAt,
            size: e.size,
            sourceUrl: e.sourceUrl,
            filePageUrl: e.filePageUrl,
            license: e.license,
            licenseUrl: e.licenseUrl,
            artist: e.artist,
            collection: e.collection,
          )
        else
          e,
    ];
    for (var i = 0; i < current.length; i++) {
      if (wanted.contains(current[i].id) && current[i].enabled != enabled) {
        changed = true;
        break;
      }
    }
    if (changed) await _save(updated);
  }

  Future<void> remove(String id) async {
    final current = await load();
    final removed = current.where((e) => e.id == id).toList();
    if (removed.isEmpty) return;

    // Commit the library change first. If preferences cannot be written,
    // keep the image files intact so the user's saved wallpapers survive.
    await _save(current.where((e) => e.id != id).toList());
    for (final entry in removed) {
      try {
        await File(entry.path).delete();
      } on FileSystemException {
        // The entry is already removed from the library. A leftover private
        // file is safer than reporting failure after deleting the metadata.
      }
    }
  }


  static String? _imageExtensionForHeader(Uint8List bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
      return '.jpg';
    }
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 && bytes[1] == 0x50 &&
        bytes[2] == 0x4E && bytes[3] == 0x47 &&
        bytes[4] == 0x0D && bytes[5] == 0x0A &&
        bytes[6] == 0x1A && bytes[7] == 0x0A) {
      return '.png';
    }
    if (bytes.length >= 12 &&
        String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
        String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP') {
      return '.webp';
    }
    return null;
  }

  static void _validateImageHeader(Uint8List bytes, String extension) {
    final isJpeg = bytes.length >= 3 &&
        bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF;
    final isPng = bytes.length >= 8 &&
        bytes[0] == 0x89 && bytes[1] == 0x50 &&
        bytes[2] == 0x4E && bytes[3] == 0x47 &&
        bytes[4] == 0x0D && bytes[5] == 0x0A &&
        bytes[6] == 0x1A && bytes[7] == 0x0A;
    final isWebp = bytes.length >= 12 &&
        String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
        String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP';
    final matchesExtension = switch (extension) {
      '.jpg' || '.jpeg' => isJpeg,
      '.png' => isPng,
      '.webp' => isWebp,
      _ => false,
    };
    if (!matchesExtension) {
      throw const FormatException('The selected file is not a valid image of its declared type.');
    }
  }

  Future<void> _save(List<WallpaperImageEntry> entries) async {
    final saved = await prefs.setString(
      wallpaperLibraryKey,
      jsonEncode(entries.map((e) => e.toJson()).toList()),
    );
    if (!saved) {
      throw StateError('Could not save the wallpaper library. Your existing wallpapers were kept.');
    }
  }
}
