import '../../quran/data/surah_meta_data.dart';
import 'wallpaper_planner.dart';

/// A pointer to every ayah of the Quran, in order. These are references only.
/// The text always comes from the installed Quran when it is drawn.
List<ContentRef> allAyahRefs() => [
  for (final s in surahMetaData)
    for (var a = 1; a <= s.ayahs; a++)
      ContentRef(ContentKind.ayah, '${s.number}:$a'),
];

/// Reads an ayah reference like '2:255'. Returns null for anything that is
/// not a real ayah of the Quran.
({int surah, int ayah})? parseAyahRef(ContentRef ref) {
  if (ref.kind != ContentKind.ayah) return null;
  final parts = ref.id.split(':');
  if (parts.length != 2) return null;
  final surah = int.tryParse(parts[0]);
  final ayah = int.tryParse(parts[1]);
  if (surah == null || ayah == null) return null;
  if (surah < 1 || surah > surahMetaData.length) return null;
  final meta = surahMetaData[surah - 1];
  if (meta.number != surah || ayah < 1 || ayah > meta.ayahs) return null;
  return (surah: surah, ayah: ayah);
}
