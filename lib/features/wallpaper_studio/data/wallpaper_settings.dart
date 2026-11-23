import 'dart:convert';

enum WallpaperAlign { start, center, end }

enum ClockPlacement { top, center, bottom }

enum TranslationLang { urdu, english }

enum WallpaperFont { manrope, naskh, nastaliq }

enum ContentMode { quran, hadith, mixed }

enum RotationInterval { manual, every12h, daily, weekly, byPrayer }

enum BackgroundMode { fixed, random, sequential }

/// Everything the user can change about the wallpaper. The Arabic of an ayah
/// is never part of this: it always comes from the verified Quran data.
class WallpaperSettings {
  const WallpaperSettings({
    this.showClock = true,
    this.clock24h = false,
    this.clockScale = 1.0,
    this.clockPlacement = ClockPlacement.top,
    this.showHijri = true,
    this.hijriOffset = 0,
    this.showGregorian = true,
    this.showAyah = true,
    this.showTranslation = true,
    this.translationLang = TranslationLang.urdu,
    this.showPrayerTable = true,
    this.showNextPrayer = true,
    this.align = WallpaperAlign.center,
    this.font = WallpaperFont.manrope,
    this.textColor = 0xFFF7F5EF,
    this.shadow = true,
    this.shadowStrength = 0.6,
    this.overlayOpacity = 0.35,
    this.backgroundId = 'gradient:0',
    this.animations = false,
    this.dailyRotation = false,
    this.contentMode = ContentMode.quran,
    this.showArabic = false,
    this.rotation = RotationInterval.daily,
    this.backgroundMode = BackgroundMode.fixed,
  });

  final bool showClock;
  final bool clock24h;
  final double clockScale;
  final ClockPlacement clockPlacement;
  final bool showHijri;

  /// Moon sighting can differ by a day between countries: -1, 0 or +1.
  final int hijriOffset;
  final bool showGregorian;
  final bool showAyah;
  final bool showTranslation;
  final TranslationLang translationLang;
  final bool showPrayerTable;
  final bool showNextPrayer;
  final WallpaperAlign align;
  final WallpaperFont font;

  /// ARGB.
  final int textColor;
  final bool shadow;
  final double shadowStrength;
  final double overlayOpacity;

  /// 'gradient:N', 'asset:PATH' or 'file:PATH'.
  final String backgroundId;
  final bool animations;
  final bool dailyRotation;

  /// What the daily wallpaper shows: an ayah, a hadith or either.
  final ContentMode contentMode;

  /// The Arabic is hidden by default; the translation is the main text.
  final bool showArabic;
  final RotationInterval rotation;
  final BackgroundMode backgroundMode;

  static const minClockScale = 0.6;
  static const maxClockScale = 1.6;
  static const maxOverlay = 0.8;

  WallpaperSettings copyWith({
    bool? showClock,
    bool? clock24h,
    double? clockScale,
    ClockPlacement? clockPlacement,
    bool? showHijri,
    int? hijriOffset,
    bool? showGregorian,
    bool? showAyah,
    bool? showTranslation,
    TranslationLang? translationLang,
    bool? showPrayerTable,
    bool? showNextPrayer,
    WallpaperAlign? align,
    WallpaperFont? font,
    int? textColor,
    bool? shadow,
    double? shadowStrength,
    double? overlayOpacity,
    String? backgroundId,
    bool? animations,
    bool? dailyRotation,
    ContentMode? contentMode,
    bool? showArabic,
    RotationInterval? rotation,
    BackgroundMode? backgroundMode,
  }) {
    return WallpaperSettings(
      showClock: showClock ?? this.showClock,
      clock24h: clock24h ?? this.clock24h,
      clockScale: _clampD(
        clockScale ?? this.clockScale,
        minClockScale,
        maxClockScale,
      ),
      clockPlacement: clockPlacement ?? this.clockPlacement,
      showHijri: showHijri ?? this.showHijri,
      hijriOffset: (hijriOffset ?? this.hijriOffset).clamp(-1, 1),
      showGregorian: showGregorian ?? this.showGregorian,
      showAyah: showAyah ?? this.showAyah,
      showTranslation: showTranslation ?? this.showTranslation,
      translationLang: translationLang ?? this.translationLang,
      showPrayerTable: showPrayerTable ?? this.showPrayerTable,
      showNextPrayer: showNextPrayer ?? this.showNextPrayer,
      align: align ?? this.align,
      font: font ?? this.font,
      textColor: (textColor ?? this.textColor) & 0xFFFFFFFF,
      shadow: shadow ?? this.shadow,
      shadowStrength: _clampD(shadowStrength ?? this.shadowStrength, 0, 1),
      overlayOpacity: _clampD(
        overlayOpacity ?? this.overlayOpacity,
        0,
        maxOverlay,
      ),
      backgroundId: backgroundId ?? this.backgroundId,
      animations: animations ?? this.animations,
      dailyRotation: dailyRotation ?? this.dailyRotation,
      contentMode: contentMode ?? this.contentMode,
      showArabic: showArabic ?? this.showArabic,
      rotation: rotation ?? this.rotation,
      backgroundMode: backgroundMode ?? this.backgroundMode,
    );
  }

  Map<String, Object?> toJson() => {
    'v': 1,
    'showClock': showClock,
    'clock24h': clock24h,
    'clockScale': clockScale,
    'clockPlacement': clockPlacement.name,
    'showHijri': showHijri,
    'hijriOffset': hijriOffset,
    'showGregorian': showGregorian,
    'showAyah': showAyah,
    'showTranslation': showTranslation,
    'translationLang': translationLang.name,
    'showPrayerTable': showPrayerTable,
    'showNextPrayer': showNextPrayer,
    'align': align.name,
    'font': font.name,
    'textColor': textColor,
    'shadow': shadow,
    'shadowStrength': shadowStrength,
    'overlayOpacity': overlayOpacity,
    'backgroundId': backgroundId,
    'animations': animations,
    'dailyRotation': dailyRotation,
    'contentMode': contentMode.name,
    'showArabic': showArabic,
    'rotation': rotation.name,
    'backgroundMode': backgroundMode.name,
  };

  /// Tolerant: a missing, wrong-typed or out-of-range value falls back to the
  /// default or the nearest valid value, so bad stored data can never crash.
  factory WallpaperSettings.fromJson(Map<String, Object?> j) {
    const d = WallpaperSettings();
    bool b(String k, bool def) => j[k] is bool ? j[k]! as bool : def;
    double n(String k, double def, double lo, double hi) =>
        j[k] is num ? _clampD((j[k]! as num).toDouble(), lo, hi) : def;
    T e<T extends Enum>(String k, List<T> values, T def) {
      final v = j[k];
      for (final x in values) {
        if (x.name == v) return x;
      }
      return def;
    }

    final hijri = j['hijriOffset'];
    final color = j['textColor'];
    final bg = j['backgroundId'];
    return WallpaperSettings(
      showClock: b('showClock', d.showClock),
      clock24h: b('clock24h', d.clock24h),
      clockScale: n('clockScale', d.clockScale, minClockScale, maxClockScale),
      clockPlacement: e(
        'clockPlacement',
        ClockPlacement.values,
        d.clockPlacement,
      ),
      showHijri: b('showHijri', d.showHijri),
      hijriOffset: hijri is int ? hijri.clamp(-1, 1) : d.hijriOffset,
      showGregorian: b('showGregorian', d.showGregorian),
      showAyah: b('showAyah', d.showAyah),
      showTranslation: b('showTranslation', d.showTranslation),
      translationLang: e(
        'translationLang',
        TranslationLang.values,
        d.translationLang,
      ),
      showPrayerTable: b('showPrayerTable', d.showPrayerTable),
      showNextPrayer: b('showNextPrayer', d.showNextPrayer),
      align: e('align', WallpaperAlign.values, d.align),
      font: e('font', WallpaperFont.values, d.font),
      textColor: color is int ? color & 0xFFFFFFFF : d.textColor,
      shadow: b('shadow', d.shadow),
      shadowStrength: n('shadowStrength', d.shadowStrength, 0, 1),
      overlayOpacity: n('overlayOpacity', d.overlayOpacity, 0, maxOverlay),
      backgroundId: bg is String && bg.isNotEmpty ? bg : d.backgroundId,
      animations: b('animations', d.animations),
      dailyRotation: b('dailyRotation', d.dailyRotation),
      contentMode: e('contentMode', ContentMode.values, d.contentMode),
      showArabic: b('showArabic', d.showArabic),
      rotation: e('rotation', RotationInterval.values, d.rotation),
      backgroundMode: e(
        'backgroundMode',
        BackgroundMode.values,
        d.backgroundMode,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is WallpaperSettings &&
      jsonEncode(toJson()) == jsonEncode(other.toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;
}

double _clampD(double v, double lo, double hi) =>
    v.isNaN ? lo : (v < lo ? lo : (v > hi ? hi : v));
