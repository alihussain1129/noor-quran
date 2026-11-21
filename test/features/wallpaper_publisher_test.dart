import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/prayer/data/prayer_settings.dart';
import 'package:noor/features/wallpaper_studio/data/live_wallpaper_channel.dart';
import 'package:noor/features/wallpaper_studio/data/live_wallpaper_publisher.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_settings.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_snapshot.dart';

const _channel = MethodChannel(liveWallpaperChannelName);
const _arabic = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ';

Map<String, Object?> _snapshot(AyahContent? ayah) => buildWallpaperSnapshot(
  settings: const WallpaperSettings(),
  prayer: const PrayerSettings(latitude: 31.5204, longitude: 74.3587),
  now: DateTime(2026, 11, 21),
  ayah: ayah,
);

List<MethodCall> _mock(WidgetTester tester) {
  final calls = <MethodCall>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, (
    call,
  ) async {
    calls.add(call);
    return true;
  });
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      _channel,
      null,
    ),
  );
  return calls;
}

Map<String, Object?> _sentJson(MethodCall c) =>
    jsonDecode((c.arguments as Map)['json'] as String) as Map<String, Object?>;

void main() {
  testWidgets('sends the exact Arabic and a PNG layer', (tester) async {
    final calls = _mock(tester);
    final ok = await tester.runAsync(
      () => publishLiveContent(
        snapshot: _snapshot(
          const AyahContent(surah: 1, ayah: 1, arabic: _arabic),
        ),
        width: 1080,
        height: 2340,
      ),
    );
    expect(ok, isTrue);
    expect(calls, hasLength(1));
    expect(calls.single.method, 'saveContent');
    final ayah = _sentJson(calls.single)['ayah']! as Map;
    expect(ayah['arabic'], _arabic);
    expect(ayah['reference'], '1:1');
    final layer = (calls.single.arguments as Map)['layer'] as Uint8List;
    expect(layer.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
  });

  testWidgets('without an ayah no layer is sent', (tester) async {
    final calls = _mock(tester);
    await tester.runAsync(
      () => publishLiveContent(
        snapshot: _snapshot(null),
        width: 1080,
        height: 2340,
      ),
    );
    expect((calls.single.arguments as Map)['layer'], isNull);
    expect(_sentJson(calls.single)['ayah'], isNull);
  });

  testWidgets('an ayah that cannot fit is removed, not cut', (tester) async {
    final calls = _mock(tester);
    await tester.runAsync(
      () => publishLiveContent(
        snapshot: _snapshot(
          AyahContent(surah: 2, ayah: 282, arabic: 'word ' * 3000),
        ),
        width: 1080,
        height: 2340,
      ),
    );
    expect((calls.single.arguments as Map)['layer'], isNull);
    expect(_sentJson(calls.single)['ayah'], isNull);
  });

  testWidgets('without the Android side it reports failure', (tester) async {
    final ok = await tester.runAsync(
      () => publishLiveContent(
        snapshot: _snapshot(null),
        width: 1080,
        height: 2340,
      ),
    );
    expect(ok, isFalse);
  });
}
