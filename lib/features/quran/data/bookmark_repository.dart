import 'package:sqflite/sqflite.dart';

class Bookmark {
  const Bookmark({
    required this.id,
    required this.surah,
    required this.ayah,
    required this.createdAt,
  });
  final int id;
  final int surah;
  final int ayah;
  final String createdAt;
}

/// Bookmarks are identified by surah + ayah only, never by page or offset.
class BookmarkRepository {
  BookmarkRepository(this._db);
  final Database _db;

  static void _check(int surah, int ayah) {
    if (surah < 1 || surah > 114 || ayah < 1) {
      throw ArgumentError('Invalid ayah reference $surah:$ayah');
    }
  }

  Future<List<Bookmark>> all() async {
    final rows = await _db.query(
      'bookmark',
      orderBy: 'created_at DESC, id DESC',
    );
    return rows
        .map(
          (r) => Bookmark(
            id: r['id']! as int,
            surah: r['surah']! as int,
            ayah: r['ayah']! as int,
            createdAt: r['created_at']! as String,
          ),
        )
        .toList();
  }

  /// Adding an existing bookmark is a no-op.
  Future<void> add(int surah, int ayah) async {
    _check(surah, ayah);
    await _db.insert('bookmark', {
      'surah': surah,
      'ayah': ayah,
      'created_at': DateTime.now().toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<void> remove(int surah, int ayah) async {
    _check(surah, ayah);
    await _db.delete(
      'bookmark',
      where: 'surah = ? AND ayah = ?',
      whereArgs: [surah, ayah],
    );
  }
}
