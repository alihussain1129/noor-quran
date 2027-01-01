import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/database/app_database.dart';
import 'package:noor/features/quran/audio/quran_audio_controller.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  test('copies legacy Ayah timings into the offline cache for offline playback',
      () async {
    final db = await AppDatabase.open(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
      singleInstance: false,
    );
    final now = DateTime.utc(2026, 12, 31).toIso8601String();
    await db.insert('quran_audio_download', {
      'reciter_id': 'mp3quran:123',
      'surah': 1,
      'reciter_name': 'Mishary Alafasy',
      'status': 'downloaded',
      'created_at': now,
      'updated_at': now,
    });
    for (var ayah = 1; ayah <= 7; ayah++) {
      await db.insert('quran_audio_verse_timing', {
        'reciter_id': 'mp3quran:123',
        'surah': 1,
        'ayah': ayah,
        'start_ms': (ayah - 1) * 1000,
        'end_ms': ayah * 1000,
      });
    }

    final ready = await QuranAudioController.instance.prepareOfflineTiming(
      surah: 1,
      localPath: '',
      db: db,
    );

    expect(ready, isTrue);
    final cached = await db.query(
      'quran_audio_timing_cache',
      where: 'reciter_id = ? AND surah = ? AND kind = ?',
      whereArgs: ['mp3quran:123', 1, 'ayah'],
    );
    expect(cached, hasLength(1));
    expect(cached.single['payload_json'], contains('"ayah":7'));

    await db.close();
  });
}
