import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'hadith_layer.dart';
import 'live_wallpaper_channel.dart';
import 'wallpaper_layer.dart';
import 'wallpaper_settings.dart';

/// Sends the snapshot to the Android wallpaper.
///
/// Legacy `ayah` snapshots: if the ayah image cannot be made, the ayah is
/// removed from what is sent, so nothing partial is shown.
///
/// Generic `content` snapshots (hadith): if anything is invalid or the image
/// cannot be made, nothing is sent at all and false is returned, so the last
/// working wallpaper stays as it was.
Future<bool> publishLiveContent({
  required Map<String, Object?> snapshot,
  required int width,
  required int height,
}) async {
  final data = {...snapshot};

  final content = data['content'];
  if (content is Map) {
    return _publishGenericContent(data, content, width, height);
  }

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

Future<bool> _publishGenericContent(
  Map<String, Object?> data,
  Map<Object?, Object?> content,
  int width,
  int height,
) async {
  try {
    if (content['kind'] != 'hadith') return false;
    final rawSettings = data['settings'];
    if (rawSettings is! Map) return false;
    final settings = WallpaperSettings.fromJson(
      Map<String, Object?>.from(rawSettings),
    );
    final reference = content['reference'];
    final grade = content['grade'];
    final attribution = content['attribution'];
    if (reference is! String || grade is! String || attribution is! String) {
      return false;
    }
    final layer = await renderHadithLayerPng(
      width: width,
      height: height,
      arabic: content['arabic'] as String?,
      translation: content['translation'] as String?,
      urdu: content['translationLang'] == 'urdu',
      reference: reference,
      grade: grade,
      attribution: attribution,
      color: Color(settings.textColor),
      shadow: settings.shadow,
      shadowStrength: settings.shadowStrength,
    );
    data['ayah'] = null;
    data['content'] = Map<String, Object?>.from(content);
    return await saveLiveContent(jsonEncode(data), layer);
  } catch (_) {
    return false;
  }
}
