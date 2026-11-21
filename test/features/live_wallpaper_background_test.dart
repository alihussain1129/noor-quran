import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/wallpaper_studio/data/live_wallpaper_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel(liveWallpaperChannelName);
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return true;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('sends the scene image to Android', () async {
    final ok = await saveLiveBackground(Uint8List.fromList([1, 2, 3]));
    expect(ok, isTrue);
    expect(calls.single.method, 'saveBackground');
    expect((calls.single.arguments as Map)['png'], isA<Uint8List>());
  });

  test('null removes the scene image', () async {
    final ok = await saveLiveBackground(null);
    expect(ok, isTrue);
    expect(calls.single.method, 'saveBackground');
    expect((calls.single.arguments as Map)['png'], isNull);
  });

  test('returns false when the platform fails', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          throw PlatformException(code: 'boom');
        });
    expect(await saveLiveBackground(Uint8List.fromList([1])), isFalse);
  });
}
