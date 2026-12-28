import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/storage/prefs.dart';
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
    final prefs = await SharedPreferences.getInstance();
    final store = WallpaperLibraryStore(prefs, directory: tempDirectory);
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
      'Makkah',
      'Madinah',
      'Mosques',
      'Ramadan',
      'Eid-ul-Fitr',
      'Eid-ul-Adha',
      'Islamic Architecture',
      'Islamic Gardens',
      'Nature & Landscapes',
      'Quran & Lanterns',
    ]));
    expect(counts.values.every((count) => count == 10), isTrue);

    final secondLoad = await store.load();
    expect(secondLoad, hasLength(100));
    expect(secondLoad.map((entry) => entry.path).toSet(), hasLength(100));
  });
}
