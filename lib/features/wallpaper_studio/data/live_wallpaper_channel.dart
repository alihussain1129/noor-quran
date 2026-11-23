import 'package:flutter/services.dart';

const liveWallpaperChannelName = 'com.noor.noor/live_wallpaper';
const _channel = MethodChannel(liveWallpaperChannelName);

/// Hands the day's snapshot and the ayah image to the Android wallpaper.
/// Returns false on any failure, including a platform without the service.
Future<bool> saveLiveContent(String json, Uint8List? layer) async {
  try {
    return await _channel.invokeMethod<bool>('saveContent', {
          'json': json,
          'layer': layer,
        }) ??
        false;
  } catch (_) {
    return false;
  }
}

/// Stores the scene image the live wallpaper draws behind everything.
/// Passing null removes it, so the wallpaper uses its plain gradient.
Future<bool> saveLiveBackground(Uint8List? png) async {
  try {
    return await _channel.invokeMethod<bool>('saveBackground', {'png': png}) ??
        false;
  } catch (_) {
    return false;
  }
}

/// Opens Android's own live wallpaper preview. The person confirms there.
/// True means the screen opened, not that the wallpaper was applied.
Future<bool> openLivePicker() async {
  try {
    return await _channel.invokeMethod<bool>('openPicker') ?? false;
  } catch (_) {
    return false;
  }
}

/// True only when Android reports Noor as the current wallpaper.
Future<bool> isLiveWallpaperActive() async {
  try {
    return await _channel.invokeMethod<bool>('isActive') ?? false;
  } catch (_) {
    return false;
  }
}

/// The folder where the Android wallpaper looks for generations.
Future<String?> liveWallpaperGenerationRoot() async {
  try {
    return await _channel.invokeMethod<String>('generationRoot');
  } catch (_) {
    return null;
  }
}
