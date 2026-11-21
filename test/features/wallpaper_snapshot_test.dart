import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/prayer/data/prayer_settings.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_settings.dart';
import 'package:noor/features/wallpaper_studio/data/wallpaper_snapshot.dart';

const _arabic = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ';
final _now = DateTime(2026, 11, 21, 15, 30);
const _lahore = PrayerSettings(latitude: 31.5204, longitude: 74.3587);

Map<String, Object?> _snap({
  WallpaperSettings settings = const WallpaperSettings(),
  PrayerSettings prayer = _lahore,
  AyahContent? ayah,
}) => buildWallpaperSnapshot(
  settings: settings,
  prayer: prayer,
  now: _now,
  ayah: ayah,
);

void main() {
  test('the Arabic is copied exactly, with its reference', () {
    final s = _snap(
      ayah: const AyahContent(
        surah: 1,
        ayah: 1,
        arabic: _arabic,
        translation: 'In the name of Allah',
      ),
    );
    final a = s['ayah']! as Map<String, Object?>;
    expect(a['arabic'], _arabic);
    expect(a['reference'], '1:1');
    expect(a['translation'], 'In the name of Allah');
  });

  test('a missing, empty or mis-numbered ayah is hidden, not shown', () {
    expect(_snap()['ayah'], isNull);
    for (final bad in const [
      AyahContent(surah: 2, ayah: 1, arabic: '   '),
      AyahContent(surah: 0, ayah: 1, arabic: _arabic),
      AyahContent(surah: 115, ayah: 1, arabic: _arabic),
      AyahContent(surah: 2, ayah: 0, arabic: _arabic),
    ]) {
      expect(_snap(ayah: bad)['ayah'], isNull);
    }
  });

  test(
    'turning the ayah off removes it; turning translation off keeps Arabic',
    () {
      const ayah = AyahContent(
        surah: 112,
        ayah: 1,
        arabic: _arabic,
        translation: 'text',
      );
      expect(
        _snap(
          settings: const WallpaperSettings(showAyah: false),
          ayah: ayah,
        )['ayah'],
        isNull,
      );
      final a =
          _snap(
                settings: const WallpaperSettings(showTranslation: false),
                ayah: ayah,
              )['ayah']!
              as Map<String, Object?>;
      expect(a['arabic'], _arabic);
      expect(a['translation'], isNull);
    },
  );

  test('prayer times come from the existing calculation, in order', () {
    final p = _snap()['prayers']! as Map<String, Object?>;
    expect(
      p.keys,
      containsAll(['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha']),
    );
    int t(String k) => p[k]! as int;
    expect(t('fajr') < t('sunrise'), isTrue);
    expect(t('sunrise') < t('dhuhr'), isTrue);
    expect(t('dhuhr') < t('asr'), isTrue);
    expect(t('asr') < t('maghrib'), isTrue);
    expect(t('maghrib') < t('isha'), isTrue);
    expect(_snap()['tomorrowFajr']! as int, greaterThan(t('isha')));
  });

  test('without a saved location there are no prayer times', () {
    final s = _snap(prayer: const PrayerSettings());
    expect(s['prayers'], isEmpty);
    expect(s['tomorrowFajr'], isNull);
  });

  test('dates follow the Hijri offset setting', () {
    final a = _snap()['hijri']! as Map<String, Object?>;
    final b =
        _snap(settings: const WallpaperSettings(hijriOffset: 1))['hijri']!
            as Map<String, Object?>;
    expect(_snap()['dateKey'], '2026-11-21');
    expect(a['day'] != b['day'] || a['month'] != b['month'], isTrue);
  });
}
