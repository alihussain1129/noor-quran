import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/storage/prefs.dart';
import 'package:noor/features/home/data/daily_ayah.dart';
import 'package:noor/features/quran/data/quran_models.dart';
import 'package:noor/features/quran/data/quran_providers.dart';
import 'package:noor/features/quran/data/translation_providers.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_content.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _day = DateTime(2026, 11, 21);

Future<ProviderContainer> _container({
  required Future<List<Ayah>> Function(int surah) ayahs,
}) async {
  SharedPreferences.setMockInitialValues({
    'prayer.lat': 31.5204,
    'prayer.lon': 74.3587,
  });
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [
      sharedPrefsProvider.overrideWithValue(prefs),
      surahAyahsProvider.overrideWith((ref, surah) => ayahs(surah)),
      bismillahProvider.overrideWith((ref) async => 'BISM'),
      translationPacksProvider.overrideWith((ref) async => <TranslationPack>[]),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test(
    'the stored Arabic and the right reference reach the snapshot',
    () async {
      final pick = dailyAyahFor(_day);
      final c = await _container(
        ayahs: (surah) async => [
          Ayah(surah: surah, number: pick.ayah, text: 'STORED'),
        ],
      );
      final s = await c.read(wallpaperSnapshotProvider(_day).future);
      final a = s['ayah']! as Map<String, Object?>;
      expect(a['arabic'], 'STORED');
      expect(a['reference'], '${pick.surah}:${pick.ayah}');
      expect(a['translation'], isNull);
      expect((s['prayers']! as Map).length, 6);
    },
  );

  test('an ayah that is not in the Quran data is hidden', () async {
    final c = await _container(ayahs: (surah) async => const <Ayah>[]);
    final s = await c.read(wallpaperSnapshotProvider(_day).future);
    expect(s['ayah'], isNull);
  });

  test('a loading error hides the ayah and keeps the rest', () async {
    final c = await _container(ayahs: (surah) async => throw StateError('x'));
    final s = await c.read(wallpaperSnapshotProvider(_day).future);
    expect(s['ayah'], isNull);
    expect(s['dateKey'], '2026-11-21');
    expect((s['prayers']! as Map).length, 6);
  });
}
