import 'package:shared_preferences/shared_preferences.dart';

/// Bookmarks and reading position. Kept in app preferences because the
/// Hadith database is read-only. Keyed by collection so a test fixture never
/// mixes with real data.
class HadithUserState {
  HadithUserState(this._prefs, this.collection);

  final SharedPreferences _prefs;
  final String collection;

  static Future<HadithUserState> open(String collection) async =>
      HadithUserState(await SharedPreferences.getInstance(), collection);

  String get _bookmarkKey => 'hadith.bookmarks.$collection';
  String get _lastKey => 'hadith.lastRead.$collection';

  /// Newest first.
  List<String> get bookmarks =>
      List.unmodifiable(_prefs.getStringList(_bookmarkKey) ?? const <String>[]);

  bool isBookmarked(String id) => bookmarks.contains(id);

  /// Returns true when the hadith is bookmarked after the call.
  Future<bool> toggleBookmark(String id) async {
    final list = [...bookmarks];
    final had = list.remove(id);
    if (!had) list.insert(0, id);
    await _prefs.setStringList(_bookmarkKey, list);
    return !had;
  }

  String? get lastRead => _prefs.getString(_lastKey);

  Future<void> setLastRead(String id) => _prefs.setString(_lastKey, id);
}
