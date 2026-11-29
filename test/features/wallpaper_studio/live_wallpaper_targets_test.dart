import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/wallpaper_studio/data/live_wallpaper_channel.dart';

void main() {
  test('Android 13 reports home only; lock stays unknown', () {
    final t = LiveWallpaperTargets.fromMap({
      'sdk': 33,
      'perScreenKnown': false,
      'home': true,
      'lock': null,
    });
    expect(t.home, isTrue);
    expect(t.lock, isNull);
    expect(t.perScreenKnown, isFalse);
  });

  test('per-screen Android reports both screens', () {
    final t = LiveWallpaperTargets.fromMap({
      'sdk': 35,
      'perScreenKnown': true,
      'home': true,
      'lock': false,
    });
    expect(t.lock, isFalse);
    expect(t.perScreenKnown, isTrue);
  });

  test('missing or invalid data is unknown, never "applied"', () {
    expect(LiveWallpaperTargets.fromMap(null).home, isFalse);
    expect(LiveWallpaperTargets.fromMap('x').lock, isNull);
    expect(LiveWallpaperTargets.fromMap({'home': 'yes'}).home, isFalse);
  });
}
