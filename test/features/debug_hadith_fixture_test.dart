import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/wallpaper_studio/data/debug_hadith_fixture.dart';
import 'package:noor/features/wallpaper_studio/data/hadith_wallpaper_snapshot.dart';
import 'package:noor/features/wallpaper_studio/data/live_wallpaper_channel.dart';
import 'package:noor/features/wallpaper_studio/data/live_wallpaper_publisher.dart';

bool _isPng(Uint8List b) =>
    b.length > 8 &&
    b[0] == 0x89 &&
    b[1] == 0x50 &&
    b[2] == 0x4E &&
    b[3] == 0x47;

Map<String, Object?> _base() => {
  'v': 1,
  'dateKey': 'k',
  'settings': <String, Object?>{},
  'ayah': {
    'surah': 1,
    'ayah': 1,
    'arabic': 'x',
    'reference': '1:1',
    'translation': null,
    'translationLang': 'urdu',
  },
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel(liveWallpaperChannelName),
          (call) async {
            calls.add(call);
            return true;
          },
        );
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel(liveWallpaperChannelName),
          null,
        );
  });

  test('fixture is clearly synthetic and complete', () {
    final c = debugHadithFixture();
    expect(c['kind'], 'hadith');
    expect(c['arabic'], 'هذا نص تجريبي للاختبار فقط');
    expect(
      c['translation'],
      'Synthetic debug text. This is not a real hadith and has no religious source.',
    );
    expect(c['reference'], 'DEBUG FIXTURE');
    expect(c['grade'], 'Synthetic test, not graded');
    expect(c['attribution'], 'Debug build only');
  });

  testWidgets('the fixture publishes a PNG layer and a hadith snapshot', (
    tester,
  ) async {
    final ok = await tester.runAsync(
      () => publishLiveContent(
        snapshot: withHadithContent(_base(), debugHadithFixture()),
        width: 360,
        height: 800,
      ),
    );
    expect(ok, isTrue);
    expect(calls, hasLength(1));
    expect(calls.single.method, 'saveContent');
    final args = calls.single.arguments as Map;
    expect(_isPng(args['layer'] as Uint8List), isTrue);
    final sent = jsonDecode(args['json'] as String) as Map;
    expect(sent['ayah'], isNull);
    final content = sent['content'] as Map;
    expect(content['reference'], 'DEBUG FIXTURE');
    expect(content['grade'], 'Synthetic test, not graded');
    expect(content['attribution'], 'Debug build only');
  });

  testWidgets('a fixture that cannot be rendered sends nothing', (
    tester,
  ) async {
    final broken = {...debugHadithFixture(), 'grade': null};
    final ok = await tester.runAsync(
      () => publishLiveContent(
        snapshot: withHadithContent(_base(), broken),
        width: 360,
        height: 800,
      ),
    );
    expect(ok, isFalse);
    expect(calls, isEmpty);
  });
}
