import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/wallpaper_studio/data/builtin_wallpaper_catalog.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('manifest exposes the validated photographic collection', () async {
    final catalog = await BuiltinWallpaperCatalog.load();
    expect(catalog.images, hasLength(142));
    expect(catalog.categories, hasLength(5));
    expect(catalog.images.map((image) => image.id).toSet(), hasLength(142));
    expect(
      catalog.images.every(
        (image) => image.asset.startsWith('assets/wallpapers/builtin/'),
      ),
      isTrue,
    );
  });

  test(
    'category names can be renamed and reset without changing IDs',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final catalog = await BuiltinWallpaperCatalog.load();

      final before = await catalog.categoryNames(prefs);
      expect(before['mosques'], 'Mosques and Islamic Architecture');

      await catalog.saveCategoryName(prefs, 'mosques', 'Mosque Collection');
      final renamed = await catalog.categoryNames(prefs);
      expect(renamed['mosques'], 'Mosque Collection');
      expect(catalog.categories.first.id, 'mosques');

      await catalog.resetCategoryName(prefs, 'mosques');
      final reset = await catalog.categoryNames(prefs);
      expect(reset['mosques'], 'Mosques and Islamic Architecture');
    },
  );
}
