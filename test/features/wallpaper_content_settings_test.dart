import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_settings.dart';

void main() {
  test('new defaults: Quran only, Arabic shown, daily, sequential background', () {
    const s = WallpaperSettings();
    expect(s.contentMode, ContentMode.quran);
    expect(s.showArabic, isTrue);
    expect(s.rotation, RotationInterval.daily);
    expect(s.backgroundMode, BackgroundMode.sequential);
  });

  test('new fields survive a JSON round trip', () {
    const s = WallpaperSettings(
      contentMode: ContentMode.mixed,
      showArabic: true,
      rotation: RotationInterval.weekly,
      backgroundMode: BackgroundMode.sequential,
    );
    final back = WallpaperSettings.fromJson(s.toJson());
    expect(back, s);
    expect(back.contentMode, ContentMode.mixed);
    expect(back.showArabic, isTrue);
    expect(back.rotation, RotationInterval.weekly);
    expect(back.backgroundMode, BackgroundMode.sequential);
  });

  test('old stored settings without the new keys load with the defaults', () {
    final s = WallpaperSettings.fromJson(<String, Object?>{'showClock': false});
    expect(s.showClock, isFalse);
    expect(s.contentMode, ContentMode.quran);
    expect(s.showArabic, isTrue);
  });

  test('bad values fall back to the defaults', () {
    final s = WallpaperSettings.fromJson(<String, Object?>{
      'contentMode': 'nope',
      'showArabic': 'yes',
      'rotation': 5,
      'backgroundMode': null,
    });
    expect(s.contentMode, ContentMode.quran);
    expect(s.showArabic, isTrue);
    expect(s.rotation, RotationInterval.daily);
    expect(s.backgroundMode, BackgroundMode.sequential);
  });
}
