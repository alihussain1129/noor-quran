import 'hadith_library.dart';
import 'wallpaper_settings.dart';

const hadithContentVersion = 1;

/// The generic `content` entry for one hadith, text exactly as stored.
/// Returns null (never a partial entry) when anything requested is missing.
Map<String, Object?>? hadithContentFor({
  required HadithItem item,
  required TranslationLang lang,
  required bool showArabic,
  required bool showTranslation,
  bool arabicFallback = false,
}) {
  if (!showArabic && !showTranslation) return null;
  if (item.id.trim().isEmpty || item.reference.trim().isEmpty) return null;

  final tr = showTranslation ? item.translation(lang) : null;
  // No translation exists: show the Arabic instead, never an empty wallpaper.
  final fallback =
      arabicFallback && showTranslation && tr == null && item.ar != null;
  if (showTranslation && tr == null && !fallback) return null;

  final ar = (showArabic || fallback) ? item.ar : null;
  if ((showArabic || fallback) && ar == null) return null;

  final meta = tr ?? ar;
  if (meta == null) return null;

  return {
    'v': hadithContentVersion,
    'kind': 'hadith',
    'id': item.id,
    'arabic': ar?.text,
    'translation': tr?.text,
    'translationLang': lang.name,
    'reference': item.reference,
    'grade': meta.grade,
    'attribution': meta.attribution,
  };
}

/// Same as [hadithContentFor] but looks the item up and refuses everything
/// while the library's terms are unverified.
Map<String, Object?>? hadithContentFromLibrary({
  required HadithLibrary library,
  required String id,
  required TranslationLang lang,
  required bool showArabic,
  required bool showTranslation,
  bool arabicFallback = false,
}) {
  if (!library.termsChecked) return null;
  final item = library.byId(id);
  if (item == null) return null;
  return hadithContentFor(
    item: item,
    lang: lang,
    showArabic: showArabic,
    showTranslation: showTranslation,
    arabicFallback: arabicFallback,
  );
}

/// Adds the hadith to a snapshot made by buildWallpaperSnapshot. The legacy
/// `ayah` field is cleared so only one kind of content is ever sent.
Map<String, Object?> withHadithContent(
  Map<String, Object?> snapshot,
  Map<String, Object?> content,
) => {...snapshot, 'ayah': null, 'content': content};
