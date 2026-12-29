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

  test('bulk selection updates multiple photos together', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final root = await Directory.systemTemp.createTemp('noor-wallpaper-bulk-');
    addTearDown(() => root.delete(recursive: true));
    final store = WallpaperLibraryStore(
      prefs,
      directory: Directory('${root.path}/library'),
    );
    final photos = <WallpaperImageEntry>[];
    for (var i = 0; i < 3; i++) {
      final source = File('${root.path}/photo-$i.jpg')
        ..writeAsBytesSync([0xFF, 0xD8, 0xFF, i]);
      photos.add(await store.importImage(source));
    }

    await store.setEnabledMany(
      [photos[0].id, photos[1].id],
      false,
    );

    final saved = await store.load();
    expect(saved.firstWhere((e) => e.id == photos[0].id).enabled, isFalse);
    expect(saved.firstWhere((e) => e.id == photos[1].id).enabled, isFalse);
    expect(saved.firstWhere((e) => e.id == photos[2].id).enabled, isTrue);
  });

  test('gallery folders create, move, rename and delete without deleting photos', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final root = await Directory.systemTemp.createTemp('noor-wallpaper-folders-');
    addTearDown(() => root.delete(recursive: true));
    final store = WallpaperLibraryStore(
      prefs,
      directory: Directory('${root.path}/library'),
    );
    final original = File('${root.path}/folder-photo.jpg')
      ..writeAsBytesSync([0xFF, 0xD8, 0xFF, 0xD9]);
    final photo = await store.importImage(
      original,
      displayName: 'Masjid',
      collection: 'Makkah',
    );

    expect(await store.loadFolders(), contains('Makkah'));
    await store.createFolder('Madinah');
    await store.moveToFolder([photo.id], 'Madinah');
    expect((await store.load()).single.collection, 'Madinah');

    await store.renameFolder('Madinah', 'Masjid Al Nabawi');
    expect((await store.load()).single.collection, 'Masjid Al Nabawi');
    expect(await store.loadFolders(), contains('Masjid Al Nabawi'));

    await store.deleteFolder('Masjid Al Nabawi');
    final remaining = (await store.load()).single;
    expect(remaining.collection, 'Unsorted');
    expect(await File(remaining.path).exists(), isTrue);
    expect(await original.exists(), isTrue);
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
  test('legacy internet wallpapers are removed while gallery photos remain', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final root = await Directory.systemTemp.createTemp('noor-wallpaper-migration-');
    final store = WallpaperLibraryStore(prefs, directory: Directory('${root.path}/library'));
    final galleryOriginal = File('${root.path}/gallery.jpg')
      ..writeAsBytesSync([0xFF, 0xD8, 0xFF, 0xD9]);
    final gallery = await store.importImage(galleryOriginal, displayName: 'My photo');
    await store.importBytes(
      Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9]),
      fileExtension: '.jpg',
      displayName: 'Legacy downloaded photo',
      sourceUrl: 'https://upload.wikimedia.org/legacy.jpg',
    );
    final entries = await store.load();
    expect(entries.map((entry) => entry.id), [gallery.id]);
    expect(await File(gallery.path).exists(), isTrue);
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
