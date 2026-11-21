import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'live_wallpaper_channel.dart';
import 'wallpaper_layer.dart';
import 'wallpaper_settings.dart';

/// Sends the snapshot to the Android wallpaper. If the ayah image cannot be
/// made, the ayah is removed from what is sent, so nothing partial is shown.
Future<bool> publishLiveContent({
  required Map<String, Object?> snapshot,
  required int width,
  required int height,
}) async {
  final data = {...snapshot};
  final ayah = data['ayah'];
  Uint8List? layer;
  if (ayah is Map) {
    final settings = WallpaperSettings.fromJson(
      Map<String, Object?>.from(data['settings']! as Map),
    );
    try {
      layer = await renderAyahLayerPng(
        width: width,
        height: height,
        arabic: ayah['arabic']! as String,
        reference: ayah['reference']! as String,
        translation: ayah['translation'] as String?,
        urdu: ayah['translationLang'] == 'urdu',
        color: Color(settings.textColor),
        shadow: settings.shadow,
        shadowStrength: settings.shadowStrength,
      );
    } catch (_) {
      layer = null;
    }
    if (layer == null) data['ayah'] = null;
  }
  return saveLiveContent(jsonEncode(data), layer);
}
