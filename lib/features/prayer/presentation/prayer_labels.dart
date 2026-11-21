import '../../../core/localization/generated/app_localizations.dart';
import '../data/prayer_calc.dart';

String prayerLabel(AppLocalizations l, PrayerKind k) => switch (k) {
  PrayerKind.fajr => l.prayerFajr,
  PrayerKind.sunrise => l.prayerSunrise,
  PrayerKind.dhuhr => l.prayerDhuhr,
  PrayerKind.asr => l.prayerAsr,
  PrayerKind.maghrib => l.prayerMaghrib,
  PrayerKind.isha => l.prayerIsha,
};
