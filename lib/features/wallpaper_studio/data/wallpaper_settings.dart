import 'dart:convert';

import 'wallpaper_typography.dart';

enum WallpaperAlign { start, center, end }

enum ClockPlacement { top, center, bottom }

enum TranslationLang { urdu, english }

enum WallpaperFont { manrope, naskh, nastaliq }

enum ContentMode { quran, hadith, mixed }

enum RotationInterval { manual, every12h, daily, weekly, byPrayer }

enum BackgroundMode { fixed, random, sequential }

/// Panel drawn behind the ayah text so it stays readable.
enum TextPanel { none, subtle, cream, dark }

enum WallpaperTextColorMode { intelligent, custom }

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
    this.textColorMode = WallpaperTextColorMode.intelligent,
    this.textColors = const {},
    this.customColorClock = true,
    this.customColorDates = true,
    this.customColorAyah = true,
    this.customColorTranslation = true,
    this.customColorReference = true,
    this.customColorPrayerTimes = true,
    this.customColorCountdown = true,
    this.customIntervalEnabled = false,
    this.customIntervalMinutes = 1,
    this.customIntervalAnchorMillis,
    this.shadow = true,
    this.shadowStrength = 0.6,
    this.overlayOpacity = 0.35,
    this.backgroundId = 'gradient:1',
    this.animations = false,
    this.dailyRotation = false,
    this.contentMode = ContentMode.quran,
    this.showArabic = true,
    this.rotation = RotationInterval.daily,
    this.backgroundMode = BackgroundMode.sequential,
    this.selectedBackgroundIds = const [],
    this.selectedBuiltinWallpaperIds = const [],
    this.selectedPhotoCategories = const [],
    this.showTafseer = false,
    this.translationPackId = '',
    this.tafseerPackId = '',
    this.arabicScale = 1.0,
    this.translationScale = 1.0,
    this.tafseerScale = 1.0,
    this.arabicSpacing = 1.0,
    this.translationSpacing = 1.0,
    this.tafseerSpacing = 1.0,
    this.contentAlign = WallpaperAlign.center,
    this.contentSpacing = 1.0,
    this.panel = TextPanel.none,
    this.typography = const WallpaperTypography(),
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
  final WallpaperTextColorMode textColorMode;
  /// Independent ARGB colours for clock, dates, prayer labels, prayer times and countdown.
  /// Missing entries inherit the global text colour for backwards compatibility.
  final Map<String, int> textColors;
  int textColorFor(String element) => textColors[element] ?? textColor;
  /// Per-element opt-ins for the custom font colour. Defaults preserve the
  /// previous behaviour: custom mode colours every text group.
  final bool customColorClock;
  final bool customColorDates;
  final bool customColorAyah;
  final bool customColorTranslation;
  final bool customColorReference;
  final bool customColorPrayerTimes;
  final bool customColorCountdown;
  final bool customIntervalEnabled;
  final int customIntervalMinutes;
  /// Stable start of the current custom-rotation cycle, persisted across refreshes.
  final int? customIntervalAnchorMillis;
  static const maximumCustomIntervalMinutes = 525600; // 365 days.
  static const maximumCustomSlots = 72;
  final bool shadow;
  final double shadowStrength;
  final double overlayOpacity;

  /// 'gradient:N', 'asset:PATH' or 'file:PATH'.
  final String backgroundId;
  final bool animations;
  final bool dailyRotation;

  /// What the daily wallpaper shows: an ayah, a hadith or either.
  final ContentMode contentMode;

  /// The Arabic is shown by default. Saved choices are kept as they are.
  final bool showArabic;
  final RotationInterval rotation;
  final BackgroundMode backgroundMode;

  /// Legacy gradient selection retained for settings-file compatibility only.
  /// It is no longer used by the built-in photographic wallpaper collection.
  final List<String> selectedBackgroundIds;

  /// Empty means no bundled photographic wallpapers are selected for rotation.
  final List<String> selectedBuiltinWallpaperIds;

  /// Empty means all personal-photo categories are eligible. The sentinel
  /// '__none__' means the user explicitly excluded every photo category.
  final List<String> selectedPhotoCategories;

  /// Tafseer under the ayah. Off unless the user turns it on.
  final bool showTafseer;

  /// Empty means: use the first installed pack of the chosen language.
  final String translationPackId;

  /// Empty means: use the first installed Tafseer edition.
  final String tafseerPackId;

  /// Multipliers on the default size and the default line height.
  final double arabicScale;
  final double translationScale;
  final double tafseerScale;
  final double arabicSpacing;
  final double translationSpacing;
  final double tafseerSpacing;
  final WallpaperAlign contentAlign;

  /// Multiplier on the gaps between Arabic, Tarjuma and Tafseer.
  final double contentSpacing;
  final TextPanel panel;
  /// Styles for clock, dates, prayer labels/times and next-prayer countdown.
  /// Quranic Ayat and Tarjuma deliberately use their own typography settings.
  final WallpaperTypography typography;

  static const minClockScale = 0.6;
  static const maxClockScale = 1.6;
  static const maxOverlay = 0.8;
  static const minTextScale = 0.7;
  static const maxTextScale = 1.6;
  static const minLineSpacing = 0.8;
  static const maxLineSpacing = 1.5;
  static const minContentSpacing = 0.5;
  static const maxContentSpacing = 2.0;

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
    WallpaperTextColorMode? textColorMode,
    Map<String, int>? textColors,
    bool? customColorClock,
    bool? customColorDates,
    bool? customColorAyah,
    bool? customColorTranslation,
    bool? customColorReference,
    bool? customColorPrayerTimes,
    bool? customColorCountdown,
    bool? customIntervalEnabled,
    int? customIntervalMinutes,
    int? customIntervalAnchorMillis,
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
    List<String>? selectedBackgroundIds,
    List<String>? selectedBuiltinWallpaperIds,
    List<String>? selectedPhotoCategories,
    bool? showTafseer,
    String? translationPackId,
    String? tafseerPackId,
    double? arabicScale,
    double? translationScale,
    double? tafseerScale,
    double? arabicSpacing,
    double? translationSpacing,
    double? tafseerSpacing,
    WallpaperAlign? contentAlign,
    double? contentSpacing,
    TextPanel? panel,
    WallpaperTypography? typography,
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
      textColorMode: textColorMode ?? this.textColorMode,
      textColors: textColors == null ? this.textColors : Map.unmodifiable(textColors),
      // Custom colour is one wallpaper-wide choice, never a per-element mode.
      customColorClock: true,
      customColorDates: true,
      customColorAyah: true,
      customColorTranslation: true,
      customColorReference: true,
      customColorPrayerTimes: true,
      customColorCountdown: true,
      customIntervalEnabled: customIntervalEnabled ?? this.customIntervalEnabled,
      customIntervalMinutes: (customIntervalMinutes ?? this.customIntervalMinutes).clamp(1, maximumCustomIntervalMinutes),
      customIntervalAnchorMillis: customIntervalAnchorMillis ?? this.customIntervalAnchorMillis,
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
      selectedBackgroundIds: selectedBackgroundIds == null
          ? this.selectedBackgroundIds
          : List<String>.unmodifiable(selectedBackgroundIds.toSet()),
      selectedBuiltinWallpaperIds: selectedBuiltinWallpaperIds == null
          ? this.selectedBuiltinWallpaperIds
          : List<String>.unmodifiable(selectedBuiltinWallpaperIds.toSet()),
      selectedPhotoCategories: selectedPhotoCategories == null
          ? this.selectedPhotoCategories
          : List<String>.unmodifiable(selectedPhotoCategories.toSet()),
      showTafseer: showTafseer ?? this.showTafseer,
      translationPackId: translationPackId ?? this.translationPackId,
      tafseerPackId: tafseerPackId ?? this.tafseerPackId,
      arabicScale: _clampD(
        arabicScale ?? this.arabicScale,
        minTextScale,
        maxTextScale,
      ),
      translationScale: _clampD(
        translationScale ?? this.translationScale,
        minTextScale,
        maxTextScale,
      ),
      tafseerScale: _clampD(
        tafseerScale ?? this.tafseerScale,
        minTextScale,
        maxTextScale,
      ),
      arabicSpacing: _clampD(
        arabicSpacing ?? this.arabicSpacing,
        minLineSpacing,
        maxLineSpacing,
      ),
      translationSpacing: _clampD(
        translationSpacing ?? this.translationSpacing,
        minLineSpacing,
        maxLineSpacing,
      ),
      tafseerSpacing: _clampD(
        tafseerSpacing ?? this.tafseerSpacing,
        minLineSpacing,
        maxLineSpacing,
      ),
      contentAlign: contentAlign ?? this.contentAlign,
      contentSpacing: _clampD(
        contentSpacing ?? this.contentSpacing,
        minContentSpacing,
        maxContentSpacing,
      ),
      panel: panel ?? this.panel,
      typography: typography ?? this.typography,
    );
  }

  Map<String, Object?> toJson() => {
    'v': 2,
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
    'textColorMode': textColorMode.name,
    'textColors': textColors,
    // Retain legacy keys, but normalize them to the single global colour mode.
    'customColorClock': true,
    'customColorDates': true,
    'customColorAyah': true,
    'customColorTranslation': true,
    'customColorReference': true,
    'customColorPrayerTimes': true,
    'customColorCountdown': true,
    'customIntervalEnabled': customIntervalEnabled,
    'customIntervalMinutes': customIntervalMinutes,
    'customIntervalAnchorMillis': customIntervalAnchorMillis,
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
    'selectedBackgroundIds': selectedBackgroundIds,
    'selectedBuiltinWallpaperIds': selectedBuiltinWallpaperIds,
    'selectedPhotoCategories': selectedPhotoCategories,
    'showTafseer': showTafseer,
    'translationPackId': translationPackId,
    'tafseerPackId': tafseerPackId,
    'arabicScale': arabicScale,
    'translationScale': translationScale,
    'tafseerScale': tafseerScale,
    'arabicSpacing': arabicSpacing,
    'translationSpacing': translationSpacing,
    'tafseerSpacing': tafseerSpacing,
    'contentAlign': contentAlign.name,
    'contentSpacing': contentSpacing,
    'panel': panel.name,
    'typography': typography.toJson(),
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
    // Version 1 used the emerald gradient as the implicit default. Move that
    // legacy default to the neutral navy background, while preserving an
    // explicitly selected gradient:0 in version 2 and later settings.
    final settingsVersion = j['v'] is int ? j['v'] as int : 1;
    final backgroundId = bg is String && bg.isNotEmpty
        ? (settingsVersion < 2 && bg == 'gradient:0' ? 'gradient:1' : bg)
        : d.backgroundId;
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
      textColorMode: e('textColorMode', WallpaperTextColorMode.values, d.textColorMode),
      textColors: j['textColors'] is Map
          ? Map<String, int>.unmodifiable((j['textColors'] as Map).map((key, value) => MapEntry(key.toString(), value is int ? value & 0xFFFFFFFF : d.textColor)))
          : const {},
      // Older per-element opt-outs are intentionally migrated to one global
      // custom colour so every wallpaper text element stays consistent.
      customColorClock: true,
      customColorDates: true,
      customColorAyah: true,
      customColorTranslation: true,
      customColorReference: true,
      customColorPrayerTimes: true,
      customColorCountdown: true,
      customIntervalEnabled: b('customIntervalEnabled', b('testIntervalEnabled', d.customIntervalEnabled)),
      customIntervalMinutes: (j['customIntervalMinutes'] ?? j['testIntervalMinutes']) is int
          ? ((j['customIntervalMinutes'] ?? j['testIntervalMinutes']) as int).clamp(1, maximumCustomIntervalMinutes)
          : d.customIntervalMinutes,
      customIntervalAnchorMillis: j['customIntervalAnchorMillis'] is int
          ? j['customIntervalAnchorMillis'] as int
          : d.customIntervalAnchorMillis,
      shadow: b('shadow', d.shadow),
      shadowStrength: n('shadowStrength', d.shadowStrength, 0, 1),
      overlayOpacity: n('overlayOpacity', d.overlayOpacity, 0, maxOverlay),
      backgroundId: backgroundId,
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
      selectedBackgroundIds: j['selectedBackgroundIds'] is List
          ? (j['selectedBackgroundIds'] as List)
                .whereType<String>()
                .where((id) => id == '__none__' || id.startsWith('gradient:'))
                .toSet()
                .toList(growable: false)
          : d.selectedBackgroundIds,
      selectedBuiltinWallpaperIds: j['selectedBuiltinWallpaperIds'] is List
          ? (j['selectedBuiltinWallpaperIds'] as List)
                .whereType<String>()
                .where(
                  (id) => RegExp(
                    r'^builtin:(mosques|ramadan|gardens|deserts|skies):[0-9]{3}$',
                  ).hasMatch(id),
                )
                .toSet()
                .toList(growable: false)
          : d.selectedBuiltinWallpaperIds,
      selectedPhotoCategories: j['selectedPhotoCategories'] is List
          ? (j['selectedPhotoCategories'] as List)
                .whereType<String>()
                .where((value) => value.isNotEmpty)
                .toSet()
                .toList(growable: false)
          : d.selectedPhotoCategories,
      showTafseer: b('showTafseer', d.showTafseer),
      translationPackId: j['translationPackId'] is String
          ? j['translationPackId']! as String
          : d.translationPackId,
      tafseerPackId: j['tafseerPackId'] is String
          ? j['tafseerPackId']! as String
          : d.tafseerPackId,
      arabicScale: n('arabicScale', d.arabicScale, minTextScale, maxTextScale),
      translationScale: n(
        'translationScale',
        d.translationScale,
        minTextScale,
        maxTextScale,
      ),
      tafseerScale: n(
        'tafseerScale',
        d.tafseerScale,
        minTextScale,
        maxTextScale,
      ),
      arabicSpacing: n(
        'arabicSpacing',
        d.arabicSpacing,
        minLineSpacing,
        maxLineSpacing,
      ),
      translationSpacing: n(
        'translationSpacing',
        d.translationSpacing,
        minLineSpacing,
        maxLineSpacing,
      ),
      tafseerSpacing: n(
        'tafseerSpacing',
        d.tafseerSpacing,
        minLineSpacing,
        maxLineSpacing,
      ),
      contentAlign: e('contentAlign', WallpaperAlign.values, d.contentAlign),
      contentSpacing: n(
        'contentSpacing',
        d.contentSpacing,
        minContentSpacing,
        maxContentSpacing,
      ),
      panel: e('panel', TextPanel.values, d.panel),
      typography: WallpaperTypography.fromJson(j['typography']),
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
