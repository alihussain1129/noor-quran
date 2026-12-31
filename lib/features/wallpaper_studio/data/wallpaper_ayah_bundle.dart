import '../../quran/data/surah_names.dart';

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../quran/data/quran_providers.dart';
import '../../quran/data/tafseer_blocks_providers.dart';
import '../../quran/data/translation_providers.dart';
import 'content_layer.dart';
import 'wallpaper_settings.dart';
import 'wallpaper_snapshot.dart';
import 'wallpaper_tafseer.dart';
import 'wallpaper_text.dart';

/// Everything one wallpaper needs for ONE ayah: the Arabic, the translation
/// and the Tafseer all come from the same surah and ayah. Both the real
/// wallpaper and the preview use this, so they cannot disagree.
class AyahBundle {
  const AyahBundle({
    required this.content,
    this.translationUrdu,
    this.tafseer = const WallpaperTafseer.none(),
    this.tafseerLabel,
    this.tafseerNote,
    this.tafseerRtl = true,
    this.tafseerFont = 'NotoNastaliqUrdu',
    this.issues = const [],
  });

  final AyahContent content;

  /// Whether the chosen translation is Urdu (null when none was loaded).
  final bool? translationUrdu;
  final WallpaperTafseer tafseer;
  final String? tafseerLabel;
  final String? tafseerNote;
  final bool tafseerRtl;
  final String tafseerFont;

  /// Plain-language reasons why something asked for is not shown.
  final List<String> issues;
}

/// Loads the Arabic of [surah]:[ayah] and then the rest. Null if the ayah is
/// not in the installed Quran.
Future<AyahBundle?> loadAyahBundleFor({
  required ProviderContainer container,
  required WallpaperSettings settings,
  required int surah,
  required int ayah,
}) async {
  try {
    final ayahs = await container.read(surahAyahsProvider(surah).future);
    final bismillah = await container.read(bismillahProvider.future);
    final found = ayahs.where((a) => a.number == ayah).firstOrNull;
    if (found == null) return null;
    return await loadAyahBundle(
      container: container,
      settings: settings,
      surah: found.surah,
      ayah: found.number,
      arabic: wallpaperAyahText(
        surah: found.surah,
        ayah: found.number,
        stored: found.text,
        bismillah: bismillah,
      ),
    );
  } catch (_) {
    return null;
  }
}

Future<AyahBundle> loadAyahBundle({
  required ProviderContainer container,
  required WallpaperSettings settings,
  required int surah,
  required int ayah,
  required String arabic,
}) async {
  final issues = <String>[];

  String? translation;
  bool? urdu;
  if (settings.showTranslation) {
    try {
      final packs = await container.read(translationPacksProvider.future);
      final want = settings.translationLang == TranslationLang.urdu
          ? 'ur'
          : 'en';
      final chosen =
          packs.where((p) => p.id == settings.translationPackId).firstOrNull ??
          packs.where((p) => p.language == want).firstOrNull;
      if (chosen == null) {
        issues.add(
          want == 'ur'
              ? 'No Urdu translation is installed.'
              : 'No English translation is installed.',
        );
      } else {
        final texts = await container.read(
          translationSurahProvider((pack: chosen.id, surah: surah)).future,
        );
        final t = texts[ayah];
        if (t == null || t.trim().isEmpty) {
          issues.add('This translation has no text for $surah:$ayah.');
        } else {
          translation = t;
          urdu = chosen.language == 'ur';
        }
      }
    } catch (_) {
      issues.add('The translation could not be loaded.');
    }
  }

  var tafseer = const WallpaperTafseer.none();
  String? label;
  String? note;
  var rtl = true;
  var font = 'NotoNastaliqUrdu';
  if (settings.showTafseer) {
    try {
      final packs = await container.read(tafseerBlocksPacksProvider.future);
      if (packs.isEmpty) {
        issues.add('No approved Tafseer is installed.');
      } else {
        final pack =
            packs.where((p) => p.id == settings.tafseerPackId).firstOrNull ??
            packs.first;
        rtl = pack.isRtl;
        font = pack.language == 'ur'
            ? 'NotoNastaliqUrdu'
            : (pack.language == 'ar' ? 'NotoNaskhArabic' : 'Manrope');
        final blocks = await container.read(
          tafseerBlocksForAyahProvider((
            pack: pack.id,
            surah: surah,
            ayah: ayah,
          )).future,
        );
        final byStart = <int, List<TafseerBlock>>{};
        for (final b in blocks) {
          (byStart[b.ayahStart] ??= []).add(b);
        }
        tafseer = resolveWallpaperTafseer(byStart: byStart, ayah: ayah);
        if (tafseer.placement == TafseerPlacement.none) {
          issues.add('This edition has no Tafseer for $surah:$ayah.');
        } else {
          label = '${pack.title} — ${pack.author}';
          final a = tafseer.rangeStart;
          final z = tafseer.rangeEnd;
          final isUr = pack.language == 'ur';
          if (tafseer.isReferenceOnly) {
            note = isUr
                ? 'اس آیت کی تفسیر آیات $a–$z کے ساتھ ملاحظہ کریں'
                : 'Commentary is given with ayat $a–$z';
          } else if (a != null && z != null && z > a) {
            note = isUr
                ? 'یہ تفسیر آیات $a–$z کے لیے ہے'
                : 'This commentary covers ayat $a–$z';
          }
        }
      }
    } catch (_) {
      issues.add('The Tafseer could not be loaded.');
      tafseer = const WallpaperTafseer.none();
    }
  }

  return AyahBundle(
    content: AyahContent(
      surah: surah,
      ayah: ayah,
      arabic: arabic,
      translation: translation,
    ),
    translationUrdu: urdu,
    tafseer: tafseer,
    tafseerLabel: label,
    tafseerNote: note,
    tafseerRtl: rtl,
    tafseerFont: font,
    issues: issues,
  );
}

/// Draws the text layer for [bundle] using the user's settings. If nothing
/// asked for is available, the Arabic is drawn so the wallpaper is never blank.
Future<Uint8List> renderAyahLayer({
  required AyahBundle bundle,
  required WallpaperSettings settings,
  required int width,
  required int height,
  Uint8List? backgroundPng,
  double backgroundOverlayOpacity = 0,
  void Function(String code)? onNotice,
}) {
  final tr = bundle.content.translation?.trim();
  final hasTr = settings.showTranslation && tr != null && tr.isNotEmpty;
  final hasTf = settings.showTafseer && bundle.tafseer.hasText;
  final showAr = settings.showArabic || (!hasTr && !hasTf);
  return renderContentLayerPng(
    width: width,
    height: height,
    arabic: showAr ? bundle.content.arabic : null,
    translation: hasTr ? tr : null,
    urdu:
        bundle.translationUrdu ??
        (settings.translationLang == TranslationLang.urdu),
    reference:
        '${surahNames[bundle.content.surah - 1]} ${bundle.content.surah}:${bundle.content.ayah}',
    referenceStyle: settings.typography.reference,
    color: Color(settings.textColor),
    shadow: settings.shadow,
    shadowStrength: settings.shadowStrength,
    tafseer: hasTf ? bundle.tafseer.text : null,
    tafseerLabel: settings.showTafseer ? bundle.tafseerLabel : null,
    tafseerNote: settings.showTafseer ? bundle.tafseerNote : null,
    tafseerRtl: bundle.tafseerRtl,
    tafseerFont: bundle.tafseerFont,
    arabicScale: settings.arabicScale,
    translationScale: settings.translationScale,
    tafseerScale: settings.tafseerScale,
    arabicSpacing: settings.arabicSpacing,
    translationSpacing: settings.translationSpacing,
    tafseerSpacing: settings.tafseerSpacing,
    contentSpacing: settings.contentSpacing,
    align: settings.contentAlign,
    panel: settings.panel,
    backgroundPng: backgroundPng,
    backgroundOverlayOpacity: backgroundOverlayOpacity,
    adaptTextColor: settings.textColorMode != WallpaperTextColorMode.custom ||
        !settings.customColorAyah ||
        !settings.customColorTranslation ||
        !settings.customColorReference,
    preserveRequestedColor: settings.textColorMode == WallpaperTextColorMode.custom,
    customColorAyah: settings.customColorAyah,
    customColorTranslation: settings.customColorTranslation,
    customColorReference: settings.customColorReference,
    onNotice: onNotice,
  );
}
