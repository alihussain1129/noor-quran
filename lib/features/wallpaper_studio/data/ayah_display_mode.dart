import 'wallpaper_settings.dart';

/// The four ready-made content modes. They are only a view over the three
/// independent switches (Arabic, Tarjuma, Tafseer). Any other combination
/// is reported as [custom].
enum AyahDisplayMode {
  arabicOnly,
  arabicTarjuma,
  arabicTarjumaTafseer,
  arabicTafseer,
  custom,
}

String ayahDisplayModeLabel(AyahDisplayMode m) => switch (m) {
  AyahDisplayMode.arabicOnly => 'Arabic only',
  AyahDisplayMode.arabicTarjuma => 'Arabic + Tarjuma',
  AyahDisplayMode.arabicTarjumaTafseer => 'Arabic + Tarjuma + Tafseer',
  AyahDisplayMode.arabicTafseer => 'Arabic + Tafseer',
  AyahDisplayMode.custom => 'Custom',
};

bool hasAnyAyahContent(WallpaperSettings s) =>
    s.showArabic || s.showTranslation || s.showTafseer;

/// A friendly message when the ayah is on but every content type is off.
String? ayahConfigProblem(WallpaperSettings s) {
  if (s.showAyah && !hasAnyAyahContent(s)) {
    return 'Turn on at least one of Arabic, Urdu Tarjuma or Tafseer.';
  }
  return null;
}

AyahDisplayMode ayahDisplayModeOf(WallpaperSettings s) {
  final a = s.showArabic;
  final t = s.showTranslation;
  final f = s.showTafseer;
  if (a && !t && !f) return AyahDisplayMode.arabicOnly;
  if (a && t && !f) return AyahDisplayMode.arabicTarjuma;
  if (a && t && f) return AyahDisplayMode.arabicTarjumaTafseer;
  if (a && !t && f) return AyahDisplayMode.arabicTafseer;
  return AyahDisplayMode.custom;
}

WallpaperSettings applyAyahDisplayMode(WallpaperSettings s, AyahDisplayMode m) {
  switch (m) {
    case AyahDisplayMode.arabicOnly:
      return s.copyWith(
        showAyah: true,
        showArabic: true,
        showTranslation: false,
        showTafseer: false,
      );
    case AyahDisplayMode.arabicTarjuma:
      return s.copyWith(
        showAyah: true,
        showArabic: true,
        showTranslation: true,
        showTafseer: false,
      );
    case AyahDisplayMode.arabicTarjumaTafseer:
      return s.copyWith(
        showAyah: true,
        showArabic: true,
        showTranslation: true,
        showTafseer: true,
      );
    case AyahDisplayMode.arabicTafseer:
      return s.copyWith(
        showAyah: true,
        showArabic: true,
        showTranslation: false,
        showTafseer: true,
      );
    case AyahDisplayMode.custom:
      return s;
  }
}

/// A preset only sets content switches, sizes and the panel, and only when
/// the user taps it. It never touches packs, background, colour or schedule.
class AyahPreset {
  const AyahPreset(this.name, this.apply);
  final String name;
  final WallpaperSettings Function(WallpaperSettings) apply;
}

final List<AyahPreset> ayahPresets = [
  AyahPreset(
    'Arabic Focus',
    (s) => applyAyahDisplayMode(
      s,
      AyahDisplayMode.arabicOnly,
    ).copyWith(arabicScale: 1.2, panel: TextPanel.none),
  ),
  AyahPreset(
    'Quran & Tarjuma',
    (s) => applyAyahDisplayMode(
      s,
      AyahDisplayMode.arabicTarjuma,
    ).copyWith(arabicScale: 1.0, translationScale: 1.0, panel: TextPanel.none),
  ),
  AyahPreset(
    'Quran, Tarjuma & Tafseer',
    (s) => applyAyahDisplayMode(
      s,
      AyahDisplayMode.arabicTarjumaTafseer,
    ).copyWith(tafseerScale: 0.9, panel: TextPanel.dark),
  ),
  AyahPreset(
    'Minimal',
    (s) => applyAyahDisplayMode(
      s,
      AyahDisplayMode.arabicOnly,
    ).copyWith(arabicScale: 1.0, panel: TextPanel.none),
  ),
  AyahPreset(
    'Elegant Panel',
    (s) => applyAyahDisplayMode(
      s,
      AyahDisplayMode.arabicTarjuma,
    ).copyWith(panel: TextPanel.cream),
  ),
];
