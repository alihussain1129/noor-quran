import 'package:flutter/material.dart';

import 'noor_colors.dart';
import '../design_system/noor_tokens.dart';

abstract final class NoorTheme {
  static ThemeData light() => _build(
    const ColorScheme(
      brightness: Brightness.light,
      primary: NoorColors.emerald,
      onPrimary: NoorColors.ivory,
      secondary: NoorColors.gold,
      onSecondary: NoorColors.deepGreen,
      tertiary: NoorColors.aqua,
      onTertiary: NoorColors.deepGreen,
      error: Color(0xFFB3261E),
      onError: Colors.white,
      surface: NoorColors.ivory,
      onSurface: NoorColors.lightText,
      surfaceContainerHighest: NoorColors.lightSurfaceAlt,
      onSurfaceVariant: NoorColors.lightMuted,
      outline: Color(0xFFCFD8D4),
    ),
  );

  static ThemeData dark() => _build(
    const ColorScheme(
      brightness: Brightness.dark,
      primary: NoorColors.aqua,
      onPrimary: NoorColors.deepGreen,
      secondary: NoorColors.gold,
      onSecondary: NoorColors.deepGreen,
      tertiary: NoorColors.emerald,
      onTertiary: NoorColors.ivory,
      error: Color(0xFFF2B8B5),
      onError: Color(0xFF601410),
      surface: NoorColors.night,
      onSurface: NoorColors.darkText,
      surfaceContainerHighest: NoorColors.darkSurfaceAlt,
      onSurfaceVariant: NoorColors.darkMuted,
      outline: Color(0xFF2E4A4A),
    ),
  );

  static ThemeData _build(ColorScheme cs) {
    final isLight = cs.brightness == Brightness.light;
    final accent = isLight ? cs.primary : NoorColors.gold;
    return ThemeData(
      useMaterial3: true,
      colorScheme: cs,
      scaffoldBackgroundColor: cs.surface,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: cs.onSurface,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: isLight ? NoorColors.lightSurface : NoorColors.darkSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(NoorRadius.card),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        backgroundColor: isLight
            ? NoorColors.lightSurface
            : NoorColors.deepGreen,
        indicatorColor: accent.withValues(alpha: isLight ? 0.12 : 0.22),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? accent : cs.onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? accent : cs.onSurfaceVariant,
            size: 26,
          );
        }),
      ),
    );
  }
}
