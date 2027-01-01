/// Canonical word-timing endpoints for the built-in Quran reciters.
const _misharyTimingBase =
    'https://api.mp3quran.net/v4/recitations/mishary-alafasy/r1/surahs';
const _luhaidanTimingBase =
    'https://cdn.jsdelivr.net/gh/its3li/quran-word-timings@v1.0.0/data/muhammad-al-luhaidan/timings';

String quranWordTimingUrlFor(int surah, {required bool luhaidan}) {
  if (surah < 1 || surah > 114) {
    throw RangeError.range(surah, 1, 114, 'surah');
  }
  final chapter = surah.toString().padLeft(3, '0');
  if (luhaidan) return '$_luhaidanTimingBase/$chapter.json';
  return '$_misharyTimingBase/$surah/word-timings?all=true';
}
