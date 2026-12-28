import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_library.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('personal wallpaper is copied privately and can be paused or removed', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final root = await Directory.systemTemp.createTemp('noor-wallpapers-');
    final source = File('${root.path}/original.jpg');
    await source.writeAsBytes([0xFF, 0xD8, 0xFF, 0xD9]);
    final store = WallpaperLibraryStore(prefs, directory: Directory('${root.path}/library'));

    final added = await store.importImage(source, displayName: 'Masjid at sunset');
    expect(added.enabled, isTrue);
    expect(await File(added.path).exists(), isTrue);
    expect(await source.exists(), isTrue);

    await store.setEnabled(added.id, false);
    expect((await store.load()).single.enabled, isFalse);

    await store.remove(added.id);
    expect(await store.load(), isEmpty);
    expect(await File(added.path).exists(), isFalse);
    expect(await source.exists(), isTrue);
    await root.delete(recursive: true);
  });

  test('failed library writes remove private copies but preserve gallery originals', () async {
    final root = await Directory.systemTemp.createTemp('noor-wallpaper-write-failure-');
    addTearDown(() => root.delete(recursive: true));
    final source = File('${root.path}/gallery-original.jpg')
      ..writeAsBytesSync([0xFF, 0xD8, 0xFF, 0xD9]);
    final library = Directory('${root.path}/library');
    final store = WallpaperLibraryStore(
      _FailingWallpaperPreferences(),
      directory: library,
    );

    await expectLater(store.importImage(source), throwsA(isA<StateError>()));
    expect(await source.exists(), isTrue);
    expect(library.listSync(), isEmpty);

    await expectLater(
      store.importBytes(
        Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9]),
        fileExtension: '.jpg',
        displayName: 'Downloaded image',
      ),
      throwsA(isA<StateError>()),
    );
    expect(library.listSync(), isEmpty);
  });

  test('unsupported and oversized images are rejected', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final root = await Directory.systemTemp.createTemp('noor-wallpapers-invalid-');
    final store = WallpaperLibraryStore(prefs, directory: root);
    final unsupported = File('${root.path}/document.pdf')..writeAsBytesSync([1]);
    await expectLater(store.importImage(unsupported), throwsFormatException);
    final oversized = File('${root.path}/large.jpg');
    await oversized.writeAsBytes(List<int>.filled(25 * 1024 * 1024 + 1, 0));
    await expectLater(store.importImage(oversized), throwsFormatException);
    await root.delete(recursive: true);
  });
  test('downloaded wallpapers retain source and licence attribution', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final root = await Directory.systemTemp.createTemp('noor-wallpaper-download-');
    final store = WallpaperLibraryStore(prefs, directory: Directory('${root.path}/library'));

    final added = await store.importBytes(
      Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9]),
      fileExtension: '.jpg',
      displayName: 'Madinah at night',
      sourceUrl: 'https://upload.wikimedia.org/example.jpg',
      filePageUrl: 'https://commons.wikimedia.org/wiki/File:Example.jpg',
      license: 'CC BY-SA 4.0',
      licenseUrl: 'https://creativecommons.org/licenses/by-sa/4.0/',
      artist: 'Example Photographer',
      collection: 'Madinah',
    );
    final loaded = (await store.load()).single;
    expect(loaded.name, 'Madinah at night');
    expect(loaded.license, 'CC BY-SA 4.0');
    expect(loaded.licenseUrl, 'https://creativecommons.org/licenses/by-sa/4.0/');
    expect(loaded.artist, 'Example Photographer');
    expect(loaded.collection, 'Madinah');
    expect(loaded.filePageUrl, contains('commons.wikimedia.org'));
    expect(await File(added.path).exists(), isTrue);

    final duplicate = await store.importBytes(
      Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9]),
      fileExtension: '.jpg',
      displayName: 'Duplicate Madinah photo',
      sourceUrl: 'https://upload.wikimedia.org/example.jpg',
      filePageUrl: 'https://commons.wikimedia.org/wiki/File:Example.jpg',
      license: 'CC BY-SA 4.0',
      licenseUrl: 'https://creativecommons.org/licenses/by-sa/4.0/',
      artist: 'Example Photographer',
      collection: 'Madinah',
    );
    expect(duplicate.id, added.id);
    expect(await store.load(), hasLength(1));

    await store.setEnabled(added.id, false);
    final paused = (await store.load()).single;
    expect(paused.enabled, isFalse);
    expect(paused.collection, 'Madinah');
    expect(paused.license, 'CC BY-SA 4.0');
    expect(paused.licenseUrl, 'https://creativecommons.org/licenses/by-sa/4.0/');
    await root.delete(recursive: true);
  });

  test('older wallpaper entries without a collection remain readable', () {
    final entry = WallpaperImageEntry.fromJson({
      'id': 'legacy-photo',
      'name': 'Legacy photo',
      'path': '/tmp/legacy-photo.jpg',
      'enabled': true,
      'createdAt': 1,
      'size': 4,
      'sourceUrl': 'https://upload.wikimedia.org/legacy.jpg',
    });
    expect(entry.collection, 'Imported');
    expect(entry.toJson()['collection'], 'Imported');
  });

  test('downloaded wallpaper bytes enforce image type and size limits', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final root = await Directory.systemTemp.createTemp('noor-wallpaper-download-invalid-');
    final store = WallpaperLibraryStore(prefs, directory: root);
    await expectLater(
      store.importBytes(Uint8List.fromList([1, 2]), fileExtension: '.svg', displayName: 'Vector'),
      throwsFormatException,
    );
    await expectLater(
      store.importBytes(Uint8List(25 * 1024 * 1024 + 1),
        fileExtension: '.jpg', displayName: 'Too large'),
      throwsFormatException,
    );
    await root.delete(recursive: true);
  });

  test('gallery imports detect the actual image format instead of trusting its filename', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final root = await Directory.systemTemp.createTemp('noor-wallpaper-signature-');
    final store = WallpaperLibraryStore(prefs, directory: root);

    await expectLater(
      store.importBytes(Uint8List.fromList([1, 2, 3, 4]),
        fileExtension: '.jpg', displayName: 'Not really a photo'),
      throwsFormatException,
    );

    final disguised = File('${root.path}/gallery-export.jpg')
      ..writeAsBytesSync([
        0x52, 0x49, 0x46, 0x46, 0, 0, 0, 0, 0x57, 0x45, 0x42, 0x50,
      ]);
    final imported = await store.importImage(disguised);
    expect(imported.path, endsWith('.webp'));
    expect(await File(imported.path).exists(), isTrue);
    expect((await store.load()).single.name, 'gallery-export');
    expect(await disguised.exists(), isTrue);
    await root.delete(recursive: true);
  });

  test('PNG and WebP image signatures are accepted only with matching extensions', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final root = await Directory.systemTemp.createTemp('noor-wallpaper-signatures-valid-');
    final store = WallpaperLibraryStore(prefs, directory: root);

    final png = await store.importBytes(
      Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]),
      fileExtension: '.png', displayName: 'PNG wallpaper',
    );
    final webp = await store.importBytes(
      Uint8List.fromList([0x52, 0x49, 0x46, 0x46, 0, 0, 0, 0, 0x57, 0x45, 0x42, 0x50]),
      fileExtension: '.webp', displayName: 'WebP wallpaper',
    );
    expect((await store.load()).map((entry) => entry.id), containsAll([png.id, webp.id]));
    await root.delete(recursive: true);
  });

}

class _FailingWallpaperPreferences implements SharedPreferences {
  @override
  String? getString(String key) => null;

  @override
  Future<bool> setString(String key, String value) async => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
