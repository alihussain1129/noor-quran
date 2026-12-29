import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_library.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDirectory;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDirectory = await Directory.systemTemp.createTemp('noor-bundled-wallpapers-');
  });

  tearDown(() async {
    if (await tempDirectory.exists()) {
      await tempDirectory.delete(recursive: true);
    }
  });

  test('APK bundles 100 licensed real-photo wallpaper assets by category', () async {
    final bundleManifest = jsonDecode(
      await rootBundle.loadString('assets/wallpapers/manifest.json'),
    ) as Map<String, dynamic>;
    final bundledPhotos = (bundleManifest['photos'] as List)
        .cast<Map<String, dynamic>>();
    final bundledAssetPaths = bundledPhotos
        .map((photo) => photo['asset'] as String)
        .toSet();
    expect(bundleManifest['count'], 100);
    expect(bundledPhotos, hasLength(100));
    expect(bundledAssetPaths, hasLength(100));
    for (final assetPath in bundledAssetPaths) {
      expect((await rootBundle.load(assetPath)).lengthInBytes, greaterThan(0));
    }

    final prefs = await SharedPreferences.getInstance();
    final store = WallpaperLibraryStore(prefs, directory: tempDirectory, seedBundledAssets: true);
    final entries = await store.load();

    expect(entries, hasLength(100));
    expect(entries.map((entry) => entry.sourceUrl).toSet(), hasLength(100));
    expect(entries.every((entry) => entry.sourceUrl!.startsWith('https://upload.wikimedia.org/')), isTrue);
    expect(entries.every((entry) => entry.filePageUrl!.startsWith('https://commons.wikimedia.org/wiki/')), isTrue);
    expect(entries.every((entry) => entry.license != null && entry.licenseUrl != null), isTrue);
    expect(entries.every((entry) => entry.artist != null && entry.artist!.isNotEmpty), isTrue);

    final counts = <String, int>{};
    for (final entry in entries) {
      counts.update(entry.collection, (count) => count + 1, ifAbsent: () => 1);
      expect(await File(entry.path).exists(), isTrue, reason: entry.name);
      expect(await File(entry.path).length(), greaterThan(0), reason: entry.name);
    }
    expect(counts.keys, containsAll([
      'Makkah & Madinah',
      'Historic Islamic Cities',
      'Grand Mosque Interiors',
      'Courtyards & Architecture',
      'Islamic Heritage & Geometric Details',
      'Night & Cinematic Scenes',
      'Gardens & Landscapes',
      'Quran & Spiritual Aesthetics',
      'Ramadan Aesthetics',
      'Islamic Hospitality & Still Life',
    ]));
    expect(counts.values, hasLength(10));
    expect(counts.values.every((count) => count == 10), isTrue);

    final secondLoad = await store.load();
    expect(secondLoad, hasLength(100));
    expect(secondLoad.map((entry) => entry.path).toSet(), hasLength(100));
  });
}
