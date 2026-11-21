import 'package:flutter/material.dart';

import 'noor_colors.dart';

/// Quran-section colours. Dark = deep emerald with gold; light = warm ivory.
/// Gold text on ivory fails contrast, so light mode uses a darker gold.
@immutable
class NoorReaderPalette {
  const NoorReaderPalette({
    required this.bgTop,
    required this.bgBottom,
    required this.surface,
    required this.line,
    required this.text,
    required this.muted,
    required this.accent,
    required this.accentText,
    required this.field,
    required this.makkiBg,
    required this.makkiFg,
    required this.madaniBg,
    required this.madaniFg,
    required this.parchment,
    required this.parchmentText,
  });

  final Color bgTop;
  final Color bgBottom;
  final Color surface;
  final Color line;
  final Color text;
  final Color muted;
  final Color accent;
  final Color accentText;
  final Color field;
  final Color makkiBg;
  final Color makkiFg;
  final Color madaniBg;
  final Color madaniFg;
  final Color parchment;
  final Color parchmentText;

  static const dark = NoorReaderPalette(
    bgTop: Color(0xFF0B3B38),
    bgBottom: Color(0xFF071F1F),
    surface: Color(0xFF0F3A37),
    line: Color(0x40C6A66B),
    text: Color(0xFFF1EBDD),
    muted: Color(0xFF9DBDB6),
    accent: NoorColors.gold,
    accentText: Color(0xFFE2C98F),
    field: Color(0xFF0C302E),
    makkiBg: Color(0xFF14584F),
    makkiFg: Color(0xFF8FE3CF),
    madaniBg: Color(0xFF4A3B17),
    madaniFg: Color(0xFFE8CC8A),
    parchment: Color(0xFFF4E9CF),
    parchmentText: Color(0xFF1B2A24),
  );

  static const light = NoorReaderPalette(
    bgTop: Color(0xFFF7F5EF),
    bgBottom: Color(0xFFEFEBDD),
    surface: Color(0xFFFFFFFF),
    line: Color(0xFFE0D8C3),
    text: NoorColors.lightText,
    muted: NoorColors.lightMuted,
    accent: NoorColors.gold,
    accentText: Color(0xFF8A6D2F),
    field: Color(0xFFFFFFFF),
    makkiBg: Color(0xFFDCEFEA),
    makkiFg: NoorColors.emerald,
    madaniBg: Color(0xFFF3E7C8),
    madaniFg: Color(0xFF7A5C1B),
    parchment: Color(0xFFFBF3DF),
    parchmentText: Color(0xFF1B2A24),
  );

  static NoorReaderPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}
