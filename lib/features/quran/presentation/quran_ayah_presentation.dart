/// The Bismillah used at the opening of surahs 95 and 97 in Tanzil Uthmani.
/// The shaddah on the ba is intentional: Tanzil records idgham with the final
/// sakin ba of the preceding surah. Do not replace it with Al-Fatihah's form.
const tanzilIdghamBismillah =
    'بِّسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ';

/// Returns the exact Bismillah prefix embedded in a Tanzil first-ayah row.
/// Surah 1 keeps it as numbered ayah 1; surah 9 has no opening Bismillah.
String? tanzilOpeningBismillah({
  required int surah,
  required String firstAyahText,
  required String standardBismillah,
}) {
  if (surah == 1 || surah == 9) return null;

  // Check the idgham form first, before the ordinary Al-Fatihah form.
  for (final prefix in [tanzilIdghamBismillah, standardBismillah]) {
    if (firstAyahText.startsWith('$prefix ')) return prefix;
  }
  return null;
}

/// Removes only the exact Bismillah prefix already rendered as a separate
/// opening line. The bundled source and database text remain unchanged.
String tanzilAyahBodyForDisplay(String text, String? openingBismillah) {
  if (openingBismillah == null) return text;
  final prefixWithSeparator = '$openingBismillah ';
  if (!text.startsWith(prefixWithSeparator)) return text;
  return text.substring(prefixWithSeparator.length);
}
