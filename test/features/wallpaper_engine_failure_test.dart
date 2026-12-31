import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_generation_store.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_auto_engine.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_settings.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

final Uint8List _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

Map<String, List<int>> _snapshot(Directory root) {
  final out = <String, List<int>>{};
  if (!root.existsSync()) return out;
  for (final e in root.listSync(recursive: true)) {
    if (e is File && !e.path.toLowerCase().contains('lock')) {
      out[e.path.substring(root.path.length)] = e.readAsBytesSync();
    }
  }
  return out;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory base;
  late Directory root;

  setUp(() {
    base = Directory.systemTemp.createTempSync('noor_fail_');
    root = Directory('${base.path}/noor_wallpaper');
  });
  tearDown(() {
    if (base.existsSync()) base.deleteSync(recursive: true);
  });

  test(
    'when every build fails, files and pointer stay byte-identical',
    () async {
      SharedPreferences.setMockInitialValues({
        'wallpaper.auto.enabled': true,
        'wallpaper.auto.root': root.path,
      });
      final store = WallpaperGenerationStore(root);
      final id = await store.publish(
        snapshotJson: '{"v":1,"dateKey":"2026-11-23","tag":"seed"}',
        layer: _png,
        background: _png,
      );
      expect(id, isNotNull);

      File('${root.path}/schedule.json').writeAsStringSync(
        '{"v":1,"fp":"seed","createdAt":0,"coversUntil":0,"slots":[]}',
      );
      final before = _snapshot(root);
      final pointerBefore = await store.readPointer();

      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(
        overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
      );
      addTearDown(c.dispose);
      // databaseProvider is NOT overridden, so every build must fail.
      final result = await runAutoWallpaper(c, force: true);

      expect((result as dynamic).ok, isFalse);
      expect(await store.readPointer(), pointerBefore);
      final after = _snapshot(root);
      expect(after.containsKey('/schedule.json'), isTrue);
      expect(after.keys.toSet(), before.keys.toSet());
      for (final k in before.keys) {
        expect(after[k], before[k], reason: 'changed: $k');
      }
    },
  );
  test('manual live wallpaper receives text colour updates immediately', () async {
    const channel = MethodChannel('com.noor.noor/live_wallpaper');
    var refreshCalls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'refresh') {
        refreshCalls++;
        return true;
      }
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });
    SharedPreferences.setMockInitialValues({
      'wallpaper.auto.root': root.path,
    });
    final prefs = await SharedPreferences.getInstance();
    final store = WallpaperGenerationStore(root);
    final initial = const WallpaperSettings();
    final id = await store.publish(
      snapshotJson: jsonEncode({
        'v': 1,
        'dateKey': '2026-12-31',
        'settings': initial.toJson(),
        'ayah': null,
      }),
      layer: _png,
      background: _png,
    );
    expect(id, isNotNull);

    final container = ProviderContainer(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    await container.read(wallpaperSettingsProvider.notifier).update(
      (current) => current.copyWith(
        textColorMode: WallpaperTextColorMode.custom,
        textColor: 0xFFFFA6B8,
      ),
    );

    final result = await refreshActiveWallpaperText(container);
    expect(result.ok, isTrue);
    expect(result.activated, isTrue);
    expect(refreshCalls, 1, reason: 'Android must redraw without waiting for its minute tick.');

    final active = await store.resolveActive();
    expect(active, isNotNull);
    final snapshot = jsonDecode(
      await active!.file('snapshot.json').readAsString(),
    ) as Map<String, dynamic>;
    final settings = snapshot['settings'] as Map<String, dynamic>;
    expect(settings['textColorMode'], 'custom');
    expect(settings['textColor'], 0xFFFFA6B8);
  });

  test('hadith wallpaper text is regenerated when custom colour changes', () async {
    const channel = MethodChannel('com.noor.noor/live_wallpaper');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'refresh') return true;
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });
    SharedPreferences.setMockInitialValues({
      'wallpaper.auto.root': root.path,
      'wallpaper.auto.width': 540,
      'wallpaper.auto.height': 1170,
    });
    final prefs = await SharedPreferences.getInstance();
    final store = WallpaperGenerationStore(root);
    final initial = const WallpaperSettings();
    final id = await store.publish(
      snapshotJson: jsonEncode({
        'v': 1,
        'dateKey': '2026-12-31',
        'settings': initial.toJson(),
        'ayah': null,
        'content': {
          'v': 1,
          'kind': 'hadith',
          'id': 'test-hadith',
          'arabic': 'إِنَّمَا الْأَعْمَالُ بِالنِّيَّاتِ',
          'translation': 'Actions are judged by intentions.',
          'translationLang': 'english',
          'reference': 'Sahih al-Bukhari 1',
          'grade': 'Sahih',
          'attribution': 'Narrated Umar ibn al-Khattab',
        },
      }),
      layer: _png,
      background: _png,
    );
    expect(id, isNotNull);
    final activeBefore = await store.resolveActive();
    final layerBefore = await activeBefore!.file('layer.png').readAsBytes();

    final container = ProviderContainer(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    await container.read(wallpaperSettingsProvider.notifier).update(
      (current) => current.copyWith(
        textColorMode: WallpaperTextColorMode.custom,
        textColor: 0xFFFFA6B8,
      ),
    );

    final result = await refreshActiveWallpaperText(container);
    expect(result.ok, isTrue);
    final activeAfter = await store.resolveActive();
    expect(activeAfter, isNotNull);
    final snapshot = jsonDecode(
      await activeAfter!.file('snapshot.json').readAsString(),
    ) as Map<String, dynamic>;
    expect(
      (snapshot['settings'] as Map<String, dynamic>)['textColor'],
      0xFFFFA6B8,
    );
    final layerAfter = await activeAfter.file('layer.png').readAsBytes();
    expect(layerAfter, isNot(equals(layerBefore)),
        reason: 'The hadith image must be re-rendered, not retain stale text pixels.');
  });

}
