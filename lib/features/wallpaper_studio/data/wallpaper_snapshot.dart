import '../../prayer/data/prayer_calc.dart';
import '../../prayer/data/prayer_settings.dart';
import 'hijri.dart';
import 'wallpaper_settings.dart';

/// One verified ayah, exactly as stored. Nothing here is generated.
class AyahContent {
  const AyahContent({
    required this.surah,
    required this.ayah,
    required this.arabic,
    this.translation,
  });

  final int surah;
  final int ayah;
  final String arabic;
  final String? translation;

  bool get isValid =>
      surah >= 1 && surah <= 114 && ayah >= 1 && arabic.trim().isNotEmpty;
}

String _two(int n) => n.toString().padLeft(2, '0');

/// Everything the wallpaper draws, as one JSON-friendly map. Prayer times come
/// only from [prayerTimesFor], so there is a single calculation in the app.
/// A questionable or missing ayah is left out instead of being shown.
Map<String, Object?> buildWallpaperSnapshot({
  required WallpaperSettings settings,
  required PrayerSettings prayer,
  required DateTime now,
  AyahContent? ayah,
}) {
  final today = DateTime(now.year, now.month, now.day);
  final tomorrow = DateTime(now.year, now.month, now.day + 1);
  final hijri = hijriFromGregorian(now, offsetDays: settings.hijriOffset);

  final times = prayerTimesFor(prayer, today);
  final next = prayerTimesFor(prayer, tomorrow);

  final showAyah = settings.showAyah && ayah != null && ayah.isValid;
  final translation = ayah?.translation?.trim();

  return {
    'v': 1,
    'generatedAt': now.millisecondsSinceEpoch,
    'dateKey': '${today.year}-${_two(today.month)}-${_two(today.day)}',
    'settings': settings.toJson(),
    'gregorian': {
      'year': today.year,
      'month': today.month,
      'day': today.day,
      'weekday': today.weekday,
    },
    'hijri': {
      'year': hijri.year,
      'month': hijri.month,
      'day': hijri.day,
      'monthName': hijri.monthName,
      'monthNameAr': hijri.monthNameAr,
    },
    'prayers': {
      for (final t in times) t.kind.name: t.time.millisecondsSinceEpoch,
    },
    'tomorrowFajr': next.isEmpty
        ? null
        : next.first.time.millisecondsSinceEpoch,
    'ayah': showAyah
        ? {
            'surah': ayah.surah,
            'ayah': ayah.ayah,
            'arabic': ayah.arabic,
            'reference': '${ayah.surah}:${ayah.ayah}',
            'translation':
                settings.showTranslation &&
                    translation != null &&
                    translation.isNotEmpty
                ? translation
                : null,
            'translationLang': settings.translationLang.name,
          }
        : null,
  };
}
