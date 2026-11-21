import '../../quran/data/surah_meta_data.dart';

const _totalAyahs = 6236;

/// The ayah shown for [date]. Steps through the whole Quran in a fixed
/// pattern (7 is coprime with 6236, so no ayah repeats before a full cycle).
/// This only selects a reference. The text always comes from the installed
/// Quran.
({int surah, int ayah}) dailyAyahFor(DateTime date) {
  final days = DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).difference(DateTime.utc(2000, 1, 1)).inDays;
  var index = (days * 7) % _totalAyahs;
  for (final s in surahMetaData) {
    if (index < s.ayahs) return (surah: s.number, ayah: index + 1);
    index -= s.ayahs;
  }
  throw StateError('Surah metadata does not total $_totalAyahs ayahs');
}
