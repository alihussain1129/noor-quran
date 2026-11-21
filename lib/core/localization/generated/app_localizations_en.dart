// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Noor';

  @override
  String get tagline => 'Your Daily Light.';

  @override
  String get tabHome => 'Home';

  @override
  String get tabPrayer => 'Prayer';

  @override
  String get tabWallpaper => 'Wallpaper';

  @override
  String get tabQuran => 'Quran';

  @override
  String get tabMore => 'More';

  @override
  String get wallpaperStudio => 'Wallpaper Studio';

  @override
  String get salam => 'Assalamu alaikum';

  @override
  String get greetingMorning => 'Good morning';

  @override
  String get greetingAfternoon => 'Good afternoon';

  @override
  String get greetingEvening => 'Good evening';

  @override
  String get nextPrayerTitle => 'Next prayer';

  @override
  String get nextPrayerNote =>
      'Prayer times are calculated on your device. Setup arrives in a later update.';

  @override
  String get dailyVerseTitle => 'Daily verse';

  @override
  String get dailyVerseNote =>
      'Quran text is added only after its source and licence are verified.';

  @override
  String get quickAccess => 'Quick access';

  @override
  String get appearance => 'Appearance';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get language => 'Language';

  @override
  String get languageSystem => 'System';

  @override
  String get sections => 'Sections';

  @override
  String get notBuiltYet => 'Not built yet';

  @override
  String plannedFor(String milestone) {
    return 'Planned for $milestone';
  }

  @override
  String get itemHadith => 'Hadith';

  @override
  String get itemDuas => 'Duas & Adhkar';

  @override
  String get itemQibla => 'Qibla';

  @override
  String get itemCalendar => 'Islamic calendar';

  @override
  String get itemRamadan => 'Ramadan';

  @override
  String get itemAudio => 'Audio library';

  @override
  String get itemBookmarks => 'Bookmarks';

  @override
  String get itemFamily => 'Family preferences';

  @override
  String get itemSources => 'Content sources & licences';

  @override
  String get aboutTitle => 'About Noor';

  @override
  String get aboutBody =>
      'Noor is a private, offline-first Islamic companion. It needs no account and does not upload your location or reading history.';

  @override
  String get aboutFonts =>
      'Fonts: Manrope, Noto Naskh Arabic and Noto Nastaliq Urdu, licensed under the SIL Open Font License 1.1.';

  @override
  String get sourcesIntro =>
      'Every source is listed here with its licence status. Religious content is added only after its source and licence are verified.';

  @override
  String get statusUnverified => 'Unverified';

  @override
  String get statusLicencePending => 'Licence pending';

  @override
  String get statusVerified => 'Verified';

  @override
  String get statusRejected => 'Rejected';

  @override
  String get redistributionLabel => 'Redistribution';

  @override
  String get offlineLabel => 'Offline storage';

  @override
  String get permissionYes => 'Allowed';

  @override
  String get permissionNo => 'Not allowed';

  @override
  String get permissionUnknown => 'Unknown';

  @override
  String get noLicenceRecord => 'No licence record';

  @override
  String get canBundleNo => 'Not cleared for bundling';

  @override
  String get canBundleYes => 'Cleared for bundling';

  @override
  String get quranReaderTitle => 'Quran';

  @override
  String get surahWord => 'Surah';

  @override
  String get versesWord => 'verses';

  @override
  String get quranNotInstalled =>
      'The Quran text is not installed yet. It is added only after its source licence is verified.';

  @override
  String get quranCredit =>
      'Quran text: Tanzil Project, licensed CC BY 3.0. The text is unchanged. Source and updates: tanzil.net';
}
