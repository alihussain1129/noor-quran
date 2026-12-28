import 'dart:io';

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
    await source.writeAsBytes([1, 2, 3, 4]);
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
}
