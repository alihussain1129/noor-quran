import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

const builtinWallpaperManifestAsset = 'assets/wallpapers/builtin/manifest.json';
const builtinWallpaperCategoryNamesKey = 'wallpaper.builtin.category_names.v1';

class BuiltinWallpaperCategory {
  const BuiltinWallpaperCategory({
    required this.id,
    required this.defaultName,
    required this.imageCount,
  });

  final String id;
  final String defaultName;
  final int imageCount;
}

class BuiltinWallpaperEntry {
  const BuiltinWallpaperEntry({
    required this.id,
    required this.categoryId,
    required this.asset,
    required this.width,
    required this.height,
    required this.originalName,
    required this.bytes,
    required this.sha256,
  });

  final String id;
  final String categoryId;
  final String asset;
  final int width;
  final int height;
  final String originalName;
  final int bytes;
  final String sha256;
}

class BuiltinWallpaperCatalog {
  const BuiltinWallpaperCatalog({
    required this.categories,
    required this.images,
  });

  final List<BuiltinWallpaperCategory> categories;
  final List<BuiltinWallpaperEntry> images;

  static Future<BuiltinWallpaperCatalog>? _cached;

  static Future<BuiltinWallpaperCatalog> load() => _cached ??= _load();

  static Future<BuiltinWallpaperCatalog> _load() async {
    final raw = await rootBundle.loadString(builtinWallpaperManifestAsset);
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic> ||
        decoded['schemaVersion'] != 1 ||
        decoded['categories'] is! List ||
        decoded['images'] is! List) {
      throw const FormatException('Invalid built-in wallpaper manifest.');
    }
    final categories = <BuiltinWallpaperCategory>[];
    final categoryIds = <String>{};
    for (final item in decoded['categories'] as List) {
      if (item is! Map) continue;
      final id = item['id'];
      final name = item['name'];
      final count = item['imageCount'];
      if (id is! String ||
          !RegExp(r'^[a-z][a-z0-9_-]{0,39}$').hasMatch(id) ||
          name is! String ||
          count is! int ||
          !categoryIds.add(id)) {
        throw const FormatException('Invalid built-in wallpaper category.');
      }
      categories.add(
        BuiltinWallpaperCategory(id: id, defaultName: name, imageCount: count),
      );
    }
    final images = <BuiltinWallpaperEntry>[];
    final imageIds = <String>{};
    for (final item in decoded['images'] as List) {
      if (item is! Map) continue;
      final id = item['id'];
      final categoryId = item['categoryId'];
      final asset = item['asset'];
      final width = item['width'];
      final height = item['height'];
      final originalName = item['originalName'];
      final bytes = item['bytes'];
      final hash = item['sha256'];
      if (id is! String ||
          !RegExp(r'^builtin:[a-z][a-z0-9_-]{0,39}:[0-9]{3}$').hasMatch(id) ||
          categoryId is! String ||
          !categoryIds.contains(categoryId) ||
          asset is! String ||
          !asset.startsWith('assets/wallpapers/builtin/$categoryId/') ||
          asset.contains('..') ||
          width is! int ||
          height is! int ||
          originalName is! String ||
          bytes is! int ||
          hash is! String ||
          !RegExp(r'^[a-f0-9]{64}$').hasMatch(hash) ||
          !imageIds.add(id)) {
        throw const FormatException('Invalid built-in wallpaper image.');
      }
      images.add(
        BuiltinWallpaperEntry(
          id: id,
          categoryId: categoryId,
          asset: asset,
          width: width,
          height: height,
          originalName: originalName,
          bytes: bytes,
          sha256: hash,
        ),
      );
    }
    if (images.isEmpty || categories.isEmpty) {
      throw const FormatException(
        'The built-in wallpaper collection is empty.',
      );
    }
    return BuiltinWallpaperCatalog(
      categories: List.unmodifiable(categories),
      images: List.unmodifiable(images),
    );
  }

  Future<Map<String, String>> categoryNames(SharedPreferences prefs) async {
    final raw = prefs.getString(builtinWallpaperCategoryNamesKey);
    Map<String, dynamic> saved = const {};
    if (raw != null) {
      try {
        final value = jsonDecode(raw);
        if (value is Map<String, dynamic>) saved = value;
      } catch (_) {
        // Invalid preferences are ignored; manifest defaults remain usable.
      }
    }
    return {
      for (final category in categories)
        category.id:
            saved[category.id] is String &&
                (saved[category.id] as String).trim().isNotEmpty
            ? (saved[category.id] as String).trim()
            : category.defaultName,
    };
  }

  Future<void> saveCategoryName(
    SharedPreferences prefs,
    String categoryId,
    String name,
  ) async {
    if (!categories.any((category) => category.id == categoryId)) {
      throw ArgumentError.value(categoryId, 'categoryId');
    }
    final clean = name.trim();
    if (clean.isEmpty || clean.length > 60) {
      throw ArgumentError.value(name, 'name');
    }
    final names = await categoryNames(prefs);
    names[categoryId] = clean;
    await prefs.setString(builtinWallpaperCategoryNamesKey, jsonEncode(names));
  }

  Future<void> resetCategoryName(
    SharedPreferences prefs,
    String categoryId,
  ) async {
    if (!categories.any((category) => category.id == categoryId)) {
      throw ArgumentError.value(categoryId, 'categoryId');
    }
    final names = await categoryNames(prefs);
    final category = categories.firstWhere((item) => item.id == categoryId);
    names[categoryId] = category.defaultName;
    await prefs.setString(
      builtinWallpaperCategoryNamesKey,
      jsonEncode({
        for (final item in categories)
          if (item.id != categoryId && names[item.id] != item.defaultName)
            item.id: names[item.id],
      }),
    );
  }
}
