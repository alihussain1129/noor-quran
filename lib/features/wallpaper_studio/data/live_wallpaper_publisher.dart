import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../quran/data/surah_names.dart';
import 'content_layer.dart';
import 'hadith_layer.dart';
import 'live_wallpaper_channel.dart';
import 'wallpaper_image_renderer.dart';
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
  Uint8List? backgroundPng,
}) async {
  final data = {...snapshot};

  final content = data['content'];
  if (content is Map) {
    return _publishGenericContent(
      data,
      content,
      width,
      height,
      backgroundPng: backgroundPng,
    );
  }

  final ayah = data['ayah'];
  Uint8List? layer;
  if (ayah is Map) {
    // Keep the persisted snapshot reference consistent with the rendered layer.
    // Older snapshots may contain only the numeric "1:1" reference.
    final normalizedAyah = Map<Object?, Object?>.from(ayah);
    normalizedAyah['reference'] = _ayahReference(ayah);
    data['ayah'] = normalizedAyah;
    final rawSettings = data['settings'];
    if (rawSettings is! Map) return false;
    final settings = WallpaperSettings.fromJson(
      Map<String, Object?>.from(rawSettings),
    );
    if (!settings.showAyah) {
      data['ayah'] = null;
    } else {
      try {
        final translation =
            settings.showTranslation && ayah['translation'] is String
            ? ayah['translation'] as String
            : null;
        final hasTranslation = translation?.trim().isNotEmpty == true;
        final arabic = ayah['arabic'] is String
            ? ayah['arabic'] as String
            : '';
        // Never publish an empty Quran layer. If translation is unavailable or
        // hidden, retain the verified Arabic rather than showing only a citation.
        final showArabic = settings.showArabic || !hasTranslation;
        final fallbackColor =
            settings.textColorMode == WallpaperTextColorMode.custom
            ? Color(settings.textColor)
            : backgroundPng == null
                ? adaptiveWallpaperTextColorForColor(
                    const Color(0xFF0E4040),
                    blackOverlayOpacity: settings.overlayOpacity,
                  )
                : Color(settings.textColor);
        layer = await renderContentLayerPng(
          width: width,
          height: height,
          arabic: showArabic ? arabic : null,
          translation: translation,
          urdu: ayah['translationLang'] == 'urdu',
          reference: _ayahReference(ayah),
          referenceStyle: settings.typography.reference,
          arabicColor: settings.typography.arabic.color == null ? null : Color(settings.typography.arabic.color!),
          translationColor: settings.typography.translation.color == null ? null : Color(settings.typography.translation.color!),
          color: fallbackColor,
          shadow: settings.shadow,
          shadowStrength: settings.shadowStrength,
          backgroundPng: backgroundPng,
          backgroundOverlayOpacity: settings.overlayOpacity,
          adaptTextColor: settings.textColorMode != WallpaperTextColorMode.custom,
          preserveRequestedColor:
              settings.textColorMode == WallpaperTextColorMode.custom,
          arabicScale: settings.arabicScale,
          translationScale: settings.translationScale,
          arabicSpacing: settings.arabicSpacing,
          translationSpacing: settings.translationSpacing,
          contentSpacing: settings.contentSpacing,
          align: settings.contentAlign,
          panel: settings.panel,
        );
      } catch (_) {
        layer = null;
      }
      if (layer == null) data['ayah'] = null;
    }
  }
  return _saveLegacySnapshot(data, layer, width, height);
}

String _ayahReference(Map<dynamic, dynamic> ayah) {
  final surah = ayah['surah'];
  final number = ayah['ayah'];
  if (surah is int &&
      surah >= 1 &&
      surah <= surahNames.length &&
      number is int &&
      number > 0) {
    return '${surahNames[surah - 1]} $surah:$number';
  }
  final supplied = ayah['reference'];
  return supplied is String && supplied.trim().isNotEmpty
      ? supplied
      : 'Quran reference unavailable';
}

Future<bool> _saveLegacySnapshot(
  Map<String, Object?> snapshot,
  Uint8List? layer,
  int width,
  int height,
) async {
  final saved = await saveLiveContent(jsonEncode(snapshot), layer);
  if (!saved) return false;
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(liveWallpaperSnapshotPreferenceKey, jsonEncode(snapshot));
    await prefs.setInt(liveWallpaperWidthPreferenceKey, width);
    await prefs.setInt(liveWallpaperHeightPreferenceKey, height);
  } catch (_) {
    // Native publication is already complete; persistence only enables later
    // appearance edits to rebuild the legacy wallpaper without losing content.
  }
  return true;
}

Future<bool> _publishGenericContent(
  Map<String, Object?> data,
  Map<Object?, Object?> content,
  int width,
  int height, {
  Uint8List? backgroundPng,
}) async {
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
    final arabic = settings.showArabic && content['arabic'] is String
        ? content['arabic'] as String?
        : null;
    final translation = settings.showTranslation && content['translation'] is String
        ? content['translation'] as String?
        : null;
    if ((arabic == null || arabic.trim().isEmpty) &&
        (translation == null || translation.trim().isEmpty)) {
      return false;
    }
    final fallbackColor = settings.textColorMode == WallpaperTextColorMode.custom
        ? Color(settings.textColor)
        : backgroundPng == null
            ? adaptiveWallpaperTextColorForColor(
                const Color(0xFF0E4040),
                blackOverlayOpacity: settings.overlayOpacity,
              )
            : Color(settings.textColor);
    final layer = await renderHadithLayerPng(
      width: width,
      height: height,
      arabic: arabic,
      translation: translation,
      urdu: content['translationLang'] == 'urdu',
      reference: reference,
      referenceStyle: settings.typography.reference,
      arabicColor: settings.typography.arabic.color == null ? null : Color(settings.typography.arabic.color!),
      translationColor: settings.typography.translation.color == null ? null : Color(settings.typography.translation.color!),
      grade: grade,
      attribution: attribution,
      color: fallbackColor,
      shadow: settings.shadow,
      shadowStrength: settings.shadowStrength,
      backgroundPng: backgroundPng,
      backgroundOverlayOpacity: settings.overlayOpacity,
      adaptTextColor: settings.textColorMode != WallpaperTextColorMode.custom,
    );
    data['ayah'] = null;
    data['content'] = Map<String, Object?>.from(content);
    return await _saveLegacySnapshot(data, layer, width, height);
  } catch (_) {
    return false;
  }
}
