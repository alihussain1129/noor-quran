/// Surah metadata as published by Tanzil (see surah_meta_data.dart).
class SurahMeta {
  const SurahMeta({
    required this.number,
    required this.arabic,
    required this.transliteration,
    required this.english,
    required this.ayahs,
    required this.medinan,
    required this.revelationOrder,
  });

  final int number;
  final String arabic;
  final String transliteration;
  final String english;
  final int ayahs;

  /// Tanzil's classification. false = Meccan (Makki), true = Medinan (Madani).
  final bool medinan;
  final int revelationOrder;
}
