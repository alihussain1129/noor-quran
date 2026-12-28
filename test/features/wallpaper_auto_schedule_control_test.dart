import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_auto_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('timezone changes invalidate local wallpaper schedules', () {
    final lahore = wallpaperTimeZoneKey('PKT', 300);
    final utc = wallpaperTimeZoneKey('UTC', 0);
    final daylight = wallpaperTimeZoneKey('PDT', -420);

    expect(lahore, isNot(utc));
    expect(utc, isNot(daylight));
    expect(wallpaperTimeZoneKey('PKT', 300), lahore);
  });

  test('clearing automatic rotation preserves the active wallpaper files', () async {
    final root = await Directory.systemTemp.createTemp('noor-auto-schedule-');
    addTearDown(() => root.delete(recursive: true));
    SharedPreferences.setMockInitialValues({
      kAutoRootKey: root.path,
    });
    final prefs = await SharedPreferences.getInstance();
    final active = File('${root.path}/active.json')
      ..writeAsStringSync('{"active":"g-active"}');
    final generation = Directory('${root.path}/g-active')
      ..createSync();
    final manifest = File('${generation.path}/manifest.json')
      ..writeAsStringSync('{}');
    final schedule = File('${root.path}/schedule.json')
      ..writeAsStringSync('{"v":1,"slots":[]}');

    await clearAutoWallpaperSchedule(prefs);

    expect(await schedule.exists(), isFalse);
    expect(await active.exists(), isTrue);
    expect(await manifest.exists(), isTrue);
  });
}
