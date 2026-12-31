import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const wallpaperLibraryKey = 'wallpaper.library.v1';
const _bundledWallpaperManifestVersionKey = 'wallpaper.bundled.photos.manifest.version';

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
  WallpaperLibraryStore(
    this.prefs, {
    this.directory,
    bool? seedBundledAssets,
  }) : seedBundledAssets = seedBundledAssets ?? kReleaseMode;
  final SharedPreferences prefs;
  final Directory? directory;
  /// Production APKs seed bundled photographs automatically. Tests and debug
  /// previews can opt in explicitly without polluting personal-library tests.
  final bool seedBundledAssets;

  Future<Directory> _root() async {
    final root = directory ??
        Directory(p.join((await getApplicationSupportDirectory()).path, 'noor_wallpapers'));
    await root.create(recursive: true);
    return root;
  }

  Future<List<WallpaperImageEntry>> load() async {
    if (seedBundledAssets) await _seedBundledPhotos();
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

  /// Copies the 100 build-time photo assets into Noor's private wallpaper
  /// library once. After this first copy, all photos remain available offline
  /// and use the same enable/category/rotation controls as imported photos.
  Future<void> _seedBundledPhotos() async {
    final createdFiles = <File>[];
    try {
      final decoded = jsonDecode(
        await rootBundle.loadString('assets/wallpapers/manifest.json'),
      );
      if (decoded is! Map || decoded['photos'] is! List) return;
      final manifestVersion = decoded['version'] is int
          ? decoded['version'] as int
          : 1;
      if (prefs.getInt(_bundledWallpaperManifestVersionKey) == manifestVersion) {
        return;
      }
      final photos = decoded['photos'] as List;
      if (photos.length != 100) {
        throw const FormatException('The bundled wallpaper manifest must contain exactly 100 photos.');
      }

      final raw = prefs.getString(wallpaperLibraryKey);
      final current = <WallpaperImageEntry>[];
      if (raw != null) {
        final saved = jsonDecode(raw);
        if (saved is List) {
          for (final item in saved) {
            if (item is Map) {
              try {
                current.add(WallpaperImageEntry.fromJson(
                  Map<String, Object?>.from(item),
                ));
              } catch (_) {
                // Keep valid saved entries; skip malformed legacy metadata.
              }
            }
          }
        }
      }
      final manifestBySource = <String, Map<String, Object?>>{};
      for (final item in photos) {
        if (item is! Map) continue;
        final source = item['sourceUrl']?.toString() ?? '';
        if (source.isNotEmpty) {
          manifestBySource[source] = Map<String, Object?>.from(item);
        }
      }
      // Refresh collection labels and attribution for already-seeded photos
      // while preserving each person's enabled state and private local copy.
      final refreshedCurrent = current.map((entry) {
        final source = entry.sourceUrl;
        final metadata = source == null ? null : manifestBySource[source];
        if (metadata == null) return entry;
        return WallpaperImageEntry(
          id: entry.id,
          name: metadata['name']?.toString() ?? entry.name,
          path: entry.path,
          enabled: entry.enabled,
          createdAt: entry.createdAt,
          size: entry.size,
          sourceUrl: entry.sourceUrl,
          filePageUrl: metadata['filePageUrl']?.toString() ?? entry.filePageUrl,
          license: metadata['license']?.toString() ?? entry.license,
          licenseUrl: metadata['licenseUrl']?.toString() ?? entry.licenseUrl,
          artist: metadata['artist']?.toString() ?? entry.artist,
          collection: metadata['collection']?.toString() ?? entry.collection,
        );
      }).toList();
      final knownSources = refreshedCurrent.map((entry) => entry.sourceUrl).toSet();
      final root = await _root();
      final seeded = <WallpaperImageEntry>[];
      for (var index = 0; index < photos.length; index++) {
        final item = photos[index];
        if (item is! Map) {
          throw const FormatException('A bundled wallpaper record is invalid.');
        }
        final asset = item['asset']?.toString() ?? '';
        final sourceUrl = item['sourceUrl']?.toString() ?? '';
        final extension = p.extension(asset).toLowerCase();
        if (!asset.startsWith('assets/wallpapers/photos/') ||
            !const ['.jpg', '.jpeg', '.png', '.webp'].contains(extension) ||
            sourceUrl.isEmpty) {
          throw const FormatException('A bundled wallpaper record has invalid asset metadata.');
        }
        if (knownSources.contains(sourceUrl)) continue;
        final data = await rootBundle.load(asset);
        final bytes = Uint8List.view(
          data.buffer,
          data.offsetInBytes,
          data.lengthInBytes,
        );
        _validateImageHeader(bytes, extension);
        final stableId = sha256.convert(utf8.encode(sourceUrl)).toString().substring(0, 16);
        final filename = 'bundled_photo_$stableId$extension';
        final target = File(p.join(root.path, filename));
        if (!await target.exists()) {
          await target.writeAsBytes(bytes, flush: true);
          createdFiles.add(target);
        }
        seeded.add(WallpaperImageEntry(
          id: 'bundled-photo-$stableId',
          name: item['name']?.toString() ?? 'Islamic photograph',
          path: target.path,
          enabled: true,
          createdAt: 0,
          size: bytes.length,
          sourceUrl: sourceUrl,
          filePageUrl: item['filePageUrl']?.toString(),
          license: item['license']?.toString(),
          licenseUrl: item['licenseUrl']?.toString(),
          artist: item['artist']?.toString(),
          collection: item['collection']?.toString() ?? 'Mosques',
        ));
        knownSources.add(sourceUrl);
      }
      await _save([...refreshedCurrent, ...seeded]);
      final marked = await prefs.setInt(
        _bundledWallpaperManifestVersionKey,
        manifestVersion,
      );
      if (!marked) {
        throw StateError('Could not save the bundled wallpaper setup state.');
      }
    } catch (_) {
      for (final file in createdFiles) {
        try {
          if (await file.exists()) await file.delete();
        } on FileSystemException {
          // Preserve the original error path and retry seeding next time.
        }
      }
      // Asset bundles are absent in isolated unit tests and development
      // previews. The normal Android release build always stages the manifest.
    }
  }

  Future<WallpaperImageEntry> importImage(File source, {String? displayName}) async {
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
        createdAt: DateTime.now().millisecondsSinceEpoch, size: size,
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

  Future<void> setEnabled(String id, bool enabled) async {
    final current = await load();
    await _save([
      for (final e in current)
        if (e.id == id)
          WallpaperImageEntry(id: e.id, name: e.name, path: e.path,
            enabled: enabled, createdAt: e.createdAt, size: e.size,
            sourceUrl: e.sourceUrl, filePageUrl: e.filePageUrl,
            license: e.license, licenseUrl: e.licenseUrl, artist: e.artist,
            collection: e.collection)
        else e,
    ]);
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
