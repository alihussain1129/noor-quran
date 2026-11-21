/// Bump when the rules below change. The search index is rebuilt automatically.
const normalizationVersion = 1;

bool _isStrippable(int c) =>
    c == 0x0640 || // tatweel
    (c >= 0x0610 && c <= 0x061A) ||
    (c >= 0x064B && c <= 0x065F) || // harakat, madd, hamza marks
    (c >= 0x06D6 && c <= 0x06ED); // Quranic annotation and small marks

bool _isSpace(int c) => c == 0x20 || c == 0xA0 || c == 0x09 || c == 0x0A;

/// Produces text for SEARCH ONLY. The stored Quran text is never changed.
///
/// [daggerAsAlef] turns the superscript alef (U+0670) into a full alef, as in
/// العالمين; otherwise it is dropped, as in ذلك.
String normalizeArabic(String input, {bool daggerAsAlef = false}) {
  final b = StringBuffer();
  var lastSpace = true;
  for (final c in input.runes) {
    if (_isStrippable(c)) continue;
    if (_isSpace(c)) {
      if (!lastSpace) b.write(' ');
      lastSpace = true;
      continue;
    }
    lastSpace = false;
    switch (c) {
      case 0x0670:
        if (daggerAsAlef) b.writeCharCode(0x0627);
      case 0x0622: // آ -> ءا (how the Uthmani text spells it)
        b
          ..writeCharCode(0x0621)
          ..writeCharCode(0x0627);
      case 0x0623 || 0x0625 || 0x0671: // أ إ ٱ -> ا
        b.writeCharCode(0x0627);
      case 0x0649: // ى -> ي
        b.writeCharCode(0x064A);
      default:
        b.writeCharCode(c);
    }
  }
  return b.toString().trim();
}

/// Parses "2:255" style references. Returns null when [input] is not one.
(int, int)? parseAyahReference(String input) {
  final m = RegExp(r'^\s*(\d{1,3})\s*[:.]\s*(\d{1,3})\s*$').firstMatch(input);
  if (m == null) return null;
  final surah = int.parse(m.group(1)!);
  final ayah = int.parse(m.group(2)!);
  if (surah < 1 || surah > 114 || ayah < 1) return null;
  return (surah, ayah);
}
