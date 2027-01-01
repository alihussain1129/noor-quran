enum WallpaperFontPreset { airy, system, balanced, crisp, condensed, editorial, rounded, mono, iphone, samsung, pixel, serif, custom }

/// Typography for one non-Quranic wallpaper text group.
class WallpaperTextStyle {
  const WallpaperTextStyle({
    this.preset = WallpaperFontPreset.airy,
    this.scale = 1,
    this.bold = false,
    this.italic = false,
    this.letterSpacing = 0,
    this.customFamily = 'sans-serif',
    this.color,
  });

  final WallpaperFontPreset preset;
  final double scale;
  final bool bold;
  final bool italic;
  final double letterSpacing;
  final String customFamily;
  /// Optional per-element ARGB colour. Null keeps intelligent wallpaper contrast.
  final int? color;

  WallpaperTextStyle copyWith({
    WallpaperFontPreset? preset,
    double? scale,
    bool? bold,
    bool? italic,
    double? letterSpacing,
    String? customFamily,
    int? color,
    bool clearColor = false,
  }) => WallpaperTextStyle(
    preset: preset ?? this.preset,
    scale: _clamp(scale ?? this.scale, 0.65, 1.8),
    bold: bold ?? this.bold,
    italic: italic ?? this.italic,
    letterSpacing: _clamp(letterSpacing ?? this.letterSpacing, -1.5, 4),
    customFamily: _families.contains(customFamily) ? customFamily! : this.customFamily,
    color: clearColor ? null : (color ?? this.color),
  );

  Map<String, Object?> toJson() => {
    'preset': preset.name,
    'scale': scale,
    'bold': bold,
    'italic': italic,
    'letterSpacing': letterSpacing,
    'customFamily': customFamily,
    'color': color,
  };

  factory WallpaperTextStyle.fromJson(Object? value) {
    if (value is! Map) return const WallpaperTextStyle();
    final map = value;
    final presetName = map['preset'];
    final preset = WallpaperFontPreset.values.firstWhere(
      (e) => e.name == presetName,
      orElse: () => WallpaperFontPreset.system,
    );
    final family = map['customFamily'];
    return WallpaperTextStyle(
      preset: preset,
      scale: map['scale'] is num ? _clamp((map['scale'] as num).toDouble(), 0.65, 1.8) : 1,
      bold: map['bold'] == true,
      italic: map['italic'] == true,
      letterSpacing: map['letterSpacing'] is num
          ? _clamp((map['letterSpacing'] as num).toDouble(), -1.5, 4)
          : 0,
      customFamily: family is String && _families.contains(family) ? family : 'sans-serif',
      color: map['color'] is int ? (map['color'] as int) & 0xFFFFFFFF : null,
    );
  }

  static const _families = <String>{
    'sans-serif', 'sans-serif-light', 'sans-serif-medium',
    'sans-serif-condensed', 'sans-serif-rounded', 'serif', 'monospace',
  };

  String get androidFamily => switch (preset) {
    WallpaperFontPreset.airy || WallpaperFontPreset.iphone => 'sans-serif-light',
    WallpaperFontPreset.system || WallpaperFontPreset.balanced || WallpaperFontPreset.samsung => 'sans-serif',
    WallpaperFontPreset.crisp || WallpaperFontPreset.pixel => 'sans-serif-medium',
    WallpaperFontPreset.condensed => 'sans-serif-condensed',
    WallpaperFontPreset.editorial => 'serif',
    WallpaperFontPreset.serif => 'serif',
    WallpaperFontPreset.rounded => 'sans-serif-rounded',
    WallpaperFontPreset.mono => 'monospace',
    WallpaperFontPreset.custom => customFamily,
  };
}

class WallpaperTypography {
  const WallpaperTypography({
    this.clock = const WallpaperTextStyle(preset: WallpaperFontPreset.airy, scale: 1.0),
    this.dates = const WallpaperTextStyle(preset: WallpaperFontPreset.airy, scale: 1.0),
    this.prayers = const WallpaperTextStyle(preset: WallpaperFontPreset.airy, scale: 1.0),
    this.countdown = const WallpaperTextStyle(preset: WallpaperFontPreset.airy, scale: 1.0),
    this.reference = const WallpaperTextStyle(preset: WallpaperFontPreset.airy, scale: 0.9, bold: true),
    this.arabic = const WallpaperTextStyle(preset: WallpaperFontPreset.airy),
    this.translation = const WallpaperTextStyle(preset: WallpaperFontPreset.airy),
  });

  final WallpaperTextStyle clock;
  final WallpaperTextStyle dates;
  final WallpaperTextStyle prayers;
  final WallpaperTextStyle countdown;
  final WallpaperTextStyle reference;
  final WallpaperTextStyle arabic;
  final WallpaperTextStyle translation;

  WallpaperTypography copyWith({
    WallpaperTextStyle? clock,
    WallpaperTextStyle? dates,
    WallpaperTextStyle? prayers,
    WallpaperTextStyle? countdown,
    WallpaperTextStyle? reference,
    WallpaperTextStyle? arabic,
    WallpaperTextStyle? translation,
  }) => WallpaperTypography(
    clock: clock ?? this.clock,
    dates: dates ?? this.dates,
    prayers: prayers ?? this.prayers,
    countdown: countdown ?? this.countdown,
    reference: reference ?? this.reference,
    arabic: arabic ?? this.arabic,
    translation: translation ?? this.translation,
  );

  Map<String, Object?> toJson() => {
    'clock': clock.toJson(),
    'dates': dates.toJson(),
    'prayers': prayers.toJson(),
    'countdown': countdown.toJson(),
    'reference': reference.toJson(),
    'arabic': arabic.toJson(),
    'translation': translation.toJson(),
  };

  factory WallpaperTypography.fromJson(Object? value) {
    if (value is! Map) return const WallpaperTypography();
    final defaults = const WallpaperTypography();
    WallpaperTextStyle read(String key, WallpaperTextStyle fallback) =>
        value[key] == null ? fallback : WallpaperTextStyle.fromJson(value[key]);
    return WallpaperTypography(
      clock: read('clock', defaults.clock),
      dates: read('dates', defaults.dates),
      prayers: read('prayers', defaults.prayers),
      countdown: read('countdown', defaults.countdown),
      reference: read('reference', defaults.reference),
      arabic: read('arabic', defaults.arabic),
      translation: read('translation', defaults.translation),
    );
  }
}

double _clamp(double value, double min, double max) =>
    value.isNaN ? min : value.clamp(min, max).toDouble();
