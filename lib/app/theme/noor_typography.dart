import 'package:flutter/material.dart';

/// Applies the bundled font that matches the active language.
ThemeData withNoorFonts(ThemeData base, Locale locale) {
  final family = switch (locale.languageCode) {
    'ur' => 'NotoNastaliqUrdu',
    'ar' => 'NotoNaskhArabic',
    _ => 'Manrope',
  };
  const fallback = ['NotoNaskhArabic', 'NotoNastaliqUrdu'];
  return base.copyWith(
    textTheme: base.textTheme.apply(
      fontFamily: family,
      fontFamilyFallback: fallback,
    ),
    primaryTextTheme: base.primaryTextTheme.apply(
      fontFamily: family,
      fontFamilyFallback: fallback,
    ),
  );
}
