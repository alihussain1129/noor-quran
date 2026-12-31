import 'package:flutter/services.dart';

const liveWallpaperChannelName = 'com.noor.noor/live_wallpaper';
const liveWallpaperSnapshotPreferenceKey = 'wallpaper.live.legacy.snapshot';
const liveWallpaperWidthPreferenceKey = 'wallpaper.live.legacy.width';
const liveWallpaperHeightPreferenceKey = 'wallpaper.live.legacy.height';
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

/// Asks the active Android wallpaper service to redraw from the newest
/// generation immediately, rather than waiting for its next minute tick.
Future<bool> refreshLiveWallpaper() async {
  try {
    return await _channel.invokeMethod<bool>('refresh') ?? false;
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

/// What Android can tell Noor about where its live wallpaper is active.
/// [lock] is null when this Android version cannot report the lock screen
/// separately, which must never be shown as "applied" or "not applied".
class LiveWallpaperTargets {
  const LiveWallpaperTargets({
    required this.sdk,
    required this.perScreenKnown,
    required this.home,
    required this.lock,
  });

  final int sdk;
  final bool perScreenKnown;
  final bool home;
  final bool? lock;

  static const unknown = LiveWallpaperTargets(
    sdk: 0,
    perScreenKnown: false,
    home: false,
    lock: null,
  );

  factory LiveWallpaperTargets.fromMap(Object? raw) {
    if (raw is! Map) return unknown;
    final lock = raw['lock'];
    return LiveWallpaperTargets(
      sdk: raw['sdk'] is int ? raw['sdk'] as int : 0,
      perScreenKnown: raw['perScreenKnown'] == true,
      home: raw['home'] == true,
      lock: lock is bool ? lock : null,
    );
  }
}

/// Where Android reports Noor's live wallpaper as active right now.
Future<LiveWallpaperTargets> liveWallpaperTargets() async {
  try {
    final raw = await _channel.invokeMethod<Object?>('activeTargets');
    return LiveWallpaperTargets.fromMap(raw);
  } catch (_) {
    return LiveWallpaperTargets.unknown;
  }
}
