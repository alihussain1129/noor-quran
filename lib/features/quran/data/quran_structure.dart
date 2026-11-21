import 'quran_structure_data.dart';

int _key(int surah, int ayah) => surah * 1000 + ayah;

/// How many entries of [starts] are <= [key] (binary search).
int _countAtOrBefore(List<int> starts, int key) {
  var lo = 0;
  var hi = starts.length;
  while (lo < hi) {
    final mid = (lo + hi) >> 1;
    if (starts[mid] <= key) {
      lo = mid + 1;
    } else {
      hi = mid;
    }
  }
  return lo;
}

/// Juz (1..30) containing the ayah, from Tanzil metadata.
int juzOf(int surah, int ayah) =>
    _countAtOrBefore(juzStartKeys, _key(surah, ayah));

/// Page (1..604) containing the ayah, using Tanzil's page numbering.
int pageOf(int surah, int ayah) =>
    _countAtOrBefore(pageStartKeys, _key(surah, ayah));
