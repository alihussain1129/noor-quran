import 'package:sqflite/sqflite.dart';

import 'quran_models.dart';

class QuranRepository {
  QuranRepository(this._db);
  final Database _db;

  Future<List<SurahInfo>> surahs() async {
    final rows = await _db.rawQuery(
      'SELECT surah, COUNT(*) AS n FROM quran_ayah GROUP BY surah ORDER BY surah',
    );
    return rows
        .map(
          (r) =>
              SurahInfo(number: r['surah']! as int, ayahCount: r['n']! as int),
        )
        .toList();
  }

  Future<List<Ayah>> ayahs(int surah) async {
    final rows = await _db.query(
      'quran_ayah',
      where: 'surah = ?',
      whereArgs: [surah],
      orderBy: 'ayah',
    );
    return rows
        .map(
          (r) => Ayah(
            surah: r['surah']! as int,
            number: r['ayah']! as int,
            text: r['text']! as String,
          ),
        )
        .toList();
  }

  /// Returns Al-Fatihah's standard Bismillah. Tanzil also prefixes a
  /// Bismillah to the first-ayah row of every surah except At-Tawbah; the
  /// reader splits that exact per-surah prefix for display.
  Future<String?> bismillah() async {
    final rows = await _db.query(
      'quran_ayah',
      columns: ['text'],
      where: 'surah = 1 AND ayah = 1',
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['text']! as String;
  }
}
