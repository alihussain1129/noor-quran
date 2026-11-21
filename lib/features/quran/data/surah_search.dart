import 'surah_meta_model.dart';

final _arabicLetters = RegExp(r'[\u0600-\u06FF]');
final _arabicMarks = RegExp(r'[\u0640\u064B-\u065F\u0670\u06D6-\u06ED]');

/// Lower-cases, drops punctuation/spaces and collapses doubled vowels so that
/// "fatiha" matches "Al-Faatiha".
String foldLatin(String input) {
  final lower = input.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  return lower.replaceAllMapped(RegExp(r'([aeiou])\1+'), (m) => m[1]!);
}

String foldArabic(String input) =>
    input.replaceAll(_arabicMarks, '').replaceAll('\u0671', '\u0627');

bool surahMatches(SurahMeta s, String rawQuery) {
  final query = rawQuery.trim();
  if (query.isEmpty) return true;

  final asNumber = int.tryParse(query);
  if (asNumber != null) return s.number == asNumber;

  if (_arabicLetters.hasMatch(query)) {
    return foldArabic(s.arabic).contains(foldArabic(query));
  }

  final q = foldLatin(query);
  if (q.isEmpty) return false;
  final haystacks = [foldLatin(s.transliteration), foldLatin(s.english)];
  final loose = q.endsWith('h') && q.length > 1
      ? q.substring(0, q.length - 1)
      : null;
  return haystacks.any(
    (h) => h.contains(q) || (loose != null && h.contains(loose)),
  );
}
