import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/wallpaper_studio/data/live_wallpaper_channel.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_auto_engine.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_generation_store.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_settings.dart';

final _testPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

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

  test('refreshes legacy wallpaper date and prayer snapshot without changing its Ayah', () async {
    final root = await Directory.systemTemp.createTemp('noor-date-refresh-');
    addTearDown(() => root.delete(recursive: true));
    final previous = {
      'v': 1,
      'dateKey': '1900-01-01',
      'settings': WallpaperSettings().toJson(),
      'ayah': {
        'surah': 1,
        'ayah': 1,
        'arabic': 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
        'translation': null,
        'translationLang': 'urdu',
      },
    };
    SharedPreferences.setMockInitialValues({
      kAutoRootKey: root.path,
      liveWallpaperSnapshotPreferenceKey: jsonEncode(previous),
    });
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    final result = await refreshWallpaperDateData(container);

    expect(result.ok, isTrue);
    final updated = jsonDecode(
      prefs.getString(liveWallpaperSnapshotPreferenceKey)!,
    ) as Map<String, dynamic>;
    final now = DateTime.now();
    final expectedDate =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    expect(updated['dateKey'], expectedDate);
    expect(
      (updated['ayah'] as Map)['arabic'],
      (previous['ayah'] as Map)['arabic'],
    );
    expect(updated['hijri'], isA<Map<String, dynamic>>());
  });

  test('refreshes the active generation snapshot while preserving its files', () async {
    final root = await Directory.systemTemp.createTemp('noor-generation-date-');
    addTearDown(() => root.delete(recursive: true));
    SharedPreferences.setMockInitialValues({
      kAutoRootKey: root.path,
    });
    final prefs = await SharedPreferences.getInstance();
    final store = WallpaperGenerationStore(root);
    final previous = {
      'v': 1,
      'dateKey': '1900-01-01',
      'settings': WallpaperSettings().toJson(),
      'ayah': {
        'surah': 1,
        'ayah': 1,
        'arabic': 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
        'translation': null,
        'translationLang': 'urdu',
      },
    };
    final originalId = await store.publish(snapshotJson: jsonEncode(previous));
    expect(originalId, isNotNull);
    final container = ProviderContainer(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    final result = await refreshWallpaperDateData(container);

    expect(result.ok, isTrue);
    final active = await store.resolveActive();
    expect(active, isNotNull);
    final activeGeneration = active!;
    expect(activeGeneration.id, isNot(originalId));
    final updated = jsonDecode(
      await activeGeneration.file('snapshot.json').readAsString(),
    ) as Map<String, dynamic>;
    expect(updated['dateKey'], isNot('1900-01-01'));
    expect(
      (updated['ayah'] as Map)['arabic'],
      (previous['ayah'] as Map)['arabic'],
    );
  });

  test('refreshes scheduled date and prayer data without changing its Ayah', () async {
    final root = await Directory.systemTemp.createTemp('noor-scheduled-date-');
    addTearDown(() => root.delete(recursive: true));
    SharedPreferences.setMockInitialValues({
      kAutoRootKey: root.path,
    });
    final prefs = await SharedPreferences.getInstance();
    final store = WallpaperGenerationStore(root);
    final now = DateTime.now();
    // The previous day's final slot may remain active after midnight.
    final slotStart = DateTime(now.year, now.month, now.day - 1).millisecondsSinceEpoch;
    final previous = {
      'v': 1,
      'dateKey': '1900-01-01',
      'settings': WallpaperSettings().toJson(),
      'ayah': {
        'surah': 1,
        'ayah': 1,
        'arabic': 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
        'translation': null,
        'translationLang': 'urdu',
      },
    };
    final originalId = await store.publish(
      snapshotJson: jsonEncode(previous),
      layer: _testPng,
      background: _testPng,
    );
    expect(originalId, isNotNull);
    final schedule = File('${root.path}/schedule.json');
    await schedule.writeAsString(jsonEncode({
      'v': 1,
      'slots': [
        {'s': slotStart, 'id': originalId, 'c': 'ayah:1:1', 'b': 'builtin:test'},
      ],
    }));
    final container = ProviderContainer(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    final result = await refreshScheduledWallpaperDateData(container, prefs);

    expect(result.ok, isTrue);
    final updatedSchedule = jsonDecode(await schedule.readAsString()) as Map;
    final slots = updatedSchedule['slots'] as List;
    final updatedId = (slots.single as Map)['id'] as String;
    expect(updatedId, isNot(originalId));
    final updatedGeneration = await store.loadGeneration(updatedId);
    expect(updatedGeneration, isNotNull);
    final refreshedGeneration = updatedGeneration!;
    expect(refreshedGeneration.hasLayer, isTrue);
    expect(refreshedGeneration.hasBackground, isTrue);
    final updated = jsonDecode(
      await refreshedGeneration.file('snapshot.json').readAsString(),
    ) as Map<String, dynamic>;
    final expectedDate =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    expect(updated['dateKey'], expectedDate);
    expect(
      (updated['ayah'] as Map)['arabic'],
      (previous['ayah'] as Map)['arabic'],
    );
    expect((await store.resolveActive())!.id, updatedId);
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
