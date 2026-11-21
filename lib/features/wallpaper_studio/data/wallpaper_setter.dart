import 'dart:typed_data';

import 'package:async_wallpaper/async_wallpaper.dart';

/// Applies a PNG as the wallpaper. Uses the direct strategy so no system
/// cropper or picker opens. Returns true only if Android confirmed it.
Future<bool> setWallpaperPng(Uint8List png, WallpaperTarget target) async {
  final result = await AsyncWallpaper.applyWallpaper(
    StaticWallpaperRequest(
      source: WallpaperSource.bytes(png),
      target: target,
      strategy: WallpaperApplyStrategy.direct,
    ),
  );
  return result.status == WallpaperOperationStatus.applied;
}
