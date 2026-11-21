/// The ayah text exactly as stored. Tanzil prefixes the Bismillah to the first
/// ayah of every surah except Al-Fatihah (where it is the ayah itself) and
/// At-Tawbah (which has none). Only that exact prefix is removed. If the stored
/// text does not start with it, the stored text is returned untouched.
String wallpaperAyahText({
  required int surah,
  required int ayah,
  required String stored,
  required String? bismillah,
}) {
  if (ayah != 1 || surah == 1 || surah == 9 || bismillah == null) {
    return stored;
  }
  final prefix = bismillah.trim();
  if (prefix.isEmpty || !stored.startsWith(prefix)) return stored;
  final rest = stored.substring(prefix.length).trim();
  return rest.isEmpty ? stored : rest;
}
