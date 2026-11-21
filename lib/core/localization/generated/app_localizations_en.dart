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

  @override
  String get readerSurahNotFound => 'Surah not found';

  @override
  String get readerReadingSettings => 'Reading settings';

  @override
  String get readerAyahByAyah => 'Ayah by ayah';

  @override
  String get readerContinuous => 'Continuous';

  @override
  String get readerBookmarkRemove => 'Remove bookmark';

  @override
  String readerBookmarkAyah(int number) {
    return 'Bookmark ayah $number';
  }

  @override
  String get readerPlay => 'Play';

  @override
  String get readerBookmark => 'Bookmark';

  @override
  String get readerCopy => 'Copy';

  @override
  String get readerTafseer => 'Tafseer';

  @override
  String get readerPrevAyah => 'Previous ayah';

  @override
  String get readerPrevSurah => 'Previous surah';

  @override
  String get readerNextAyah => 'Next ayah';

  @override
  String get readerNextSurah => 'Next surah';

  @override
  String get readerGoToAyah => 'Go to ayah';

  @override
  String get readerCancel => 'Cancel';

  @override
  String get readerGo => 'Go';

  @override
  String readerEnterNumber(int count) {
    return 'Enter a number from 1 to $count';
  }

  @override
  String readerArabicSize(int size) {
    return 'Arabic size: $size';
  }

  @override
  String readerLineHeight(String height) {
    return 'Line height: $height';
  }

  @override
  String get readerTranslations => 'Translations';

  @override
  String get readerTranslationTitle => 'Translation';

  @override
  String get readerNoTranslation =>
      'No translation is installed yet. Urdu and English translations are added only after each source and licence is verified.';

  @override
  String get readerViewSources => 'View sources';

  @override
  String get readerNoAudio =>
      'Audio is not installed yet. It is added only after a recitation source and its licence are verified.';

  @override
  String get readerNoTafseer =>
      'No tafseer is installed yet. It is added only after each source and its licence are verified.';

  @override
  String readerCopied(String ref) {
    return 'Copied $ref';
  }

  @override
  String get readerJuz => 'Juz';

  @override
  String get readerPage => 'Page';

  @override
  String get readerAyah => 'Ayah';

  @override
  String get typeMakki => 'Makki';

  @override
  String get typeMadani => 'Madani';

  @override
  String tafseerTitle(String ref) {
    return 'Tafseer $ref';
  }

  @override
  String get tafseerCouldNotRead => 'This tafseer could not be read.';

  @override
  String get tafseerNoEntry => 'This tafseer has no entry for this ayah.';

  @override
  String tafseerCovers(int start, int end) {
    return 'Covers ayahs $start-$end';
  }

  @override
  String get sourcesNotClearedRelease =>
      'Reported non-commercial. Not cleared for release.';

  @override
  String get quranSearchAyahs => 'Search ayahs';

  @override
  String get quranSearchHint => 'Search Arabic, name, meaning or number';

  @override
  String get quranClear => 'Clear';

  @override
  String get quranFilterAll => 'All';

  @override
  String get quranFavouriteSurahs => 'Favourite surahs';

  @override
  String get quranSortedAz => 'Sorted A–Z. Tap for Mushaf order';

  @override
  String get quranMushafOrder => 'Mushaf order. Tap for A–Z';

  @override
  String get quranContinueReading => 'Continue reading';

  @override
  String quranContinueSubtitle(String surah, int number) {
    return '$surah · Ayah $number';
  }

  @override
  String quranLastRead(int number) {
    return 'Last read · Ayah $number';
  }

  @override
  String get quranRemoveFavourite => 'Remove from favourites';

  @override
  String get quranAddFavourite => 'Add to favourites';

  @override
  String get quranNoFavourites =>
      'No favourite surahs yet.\nTap the star on any surah to add it.';

  @override
  String get quranNoSurahMatch => 'No surah matches your search.';

  @override
  String get searchHint => 'Search Arabic text or 2:255';

  @override
  String get searchPrompt => 'Type Arabic words, or an ayah like 2:255.';

  @override
  String get searchNoResults => 'No matching ayahs.';

  @override
  String searchShowingFirst(int count) {
    return 'Showing the first $count results. Add more words to narrow down.';
  }

  @override
  String get bookmarksEmpty =>
      'No bookmarks yet. Tap the bookmark icon while reading.';

  @override
  String bookmarksAyahN(int number) {
    return 'Ayah $number';
  }

  @override
  String get itemDhikr => 'Dhikr';

  @override
  String get prayerFajr => 'Fajr';

  @override
  String get prayerSunrise => 'Sunrise';

  @override
  String get prayerDhuhr => 'Dhuhr';

  @override
  String get prayerAsr => 'Asr';

  @override
  String get prayerMaghrib => 'Maghrib';

  @override
  String get prayerIsha => 'Isha';

  @override
  String get prayerLocationNeeded =>
      'Prayer times need your approximate location. It stays on this phone and is never uploaded.';

  @override
  String get prayerUseLocation => 'Use my location';

  @override
  String get prayerUpdateLocation => 'Update location';

  @override
  String get prayerServicesOff =>
      'Location is switched off on this phone. Turn it on, then try again.';

  @override
  String get prayerDenied =>
      'Location permission was refused, so no times can be shown. You can try again.';

  @override
  String get prayerDeniedForever =>
      'Location permission is blocked. Allow it for Noor in the phone\'s app settings, then try again.';

  @override
  String get prayerUnavailable =>
      'Could not get your location. Try again outdoors or with a better signal.';

  @override
  String get prayerMethod => 'Calculation method';

  @override
  String get prayerAsrSetting => 'Asr calculation';

  @override
  String get prayerAsrHanafi => 'Hanafi';

  @override
  String get prayerAsrStandard => 'Standard (Shafi\'i, Maliki, Hanbali)';

  @override
  String get prayerDisclaimer =>
      'Times are calculated on your phone and can differ by a few minutes from your local mosque timetable.';

  @override
  String get nextPrayerSetup =>
      'Tap to allow your approximate location and see today\'s times.';

  @override
  String get qiblaNeedLocation =>
      'Qibla is worked out from your saved location. Set your location in Prayer first.';

  @override
  String get qiblaOpenPrayer => 'Open Prayer';

  @override
  String get qiblaDirection => 'Qibla direction';

  @override
  String get qiblaWaiting => 'Waiting for the compass…';

  @override
  String get qiblaNoSensor =>
      'This phone has no compass sensor, or it is not responding. The bearing is given in degrees from north.';

  @override
  String get qiblaAligned => 'You are facing the Qibla';

  @override
  String get qiblaCalibrate =>
      'If the dial jumps, move the phone in a figure-eight to calibrate it. Keep it away from metal and magnets.';

  @override
  String get qiblaNote =>
      'Compass accuracy varies by phone. Check it against a known Qibla direction, such as your local mosque.';

  @override
  String get qiblaStaticDial =>
      'The dial below does not move. North is at the top and the gold marker shows the Qibla direction from north. Use another phone\'s compass or a known landmark to find north.';

  @override
  String get wallpaperSurah => 'Surah';

  @override
  String get wallpaperAyah => 'Ayah';

  @override
  String get wallpaperBackground => 'Background';

  @override
  String get wallpaperSave => 'Save to gallery';

  @override
  String get wallpaperSaved => 'Saved to your gallery.';

  @override
  String get wallpaperSaveFailed => 'Could not save the image.';

  @override
  String get wallpaperNeedQuran =>
      'The Quran text is not installed, so there is nothing to show yet.';

  @override
  String get wallpaperSet => 'Set as wallpaper';

  @override
  String get wallpaperHome => 'Home screen';

  @override
  String get wallpaperLock => 'Lock screen';

  @override
  String get wallpaperBoth => 'Home and lock screen';

  @override
  String get wallpaperSetDone => 'Wallpaper updated.';

  @override
  String get wallpaperSetFailed => 'Could not set the wallpaper.';

  @override
  String get wallpaperLive => 'Apply as live wallpaper';

  @override
  String get wallpaperLiveFailed => 'Could not open the live wallpaper screen.';
}
