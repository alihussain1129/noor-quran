import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';
import 'app_localizations_ur.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
    Locale('ur'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'Noor'**
  String get appName;

  /// No description provided for @tagline.
  ///
  /// In en, this message translates to:
  /// **'Your Daily Light.'**
  String get tagline;

  /// No description provided for @tabHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get tabHome;

  /// No description provided for @tabPrayer.
  ///
  /// In en, this message translates to:
  /// **'Prayer'**
  String get tabPrayer;

  /// No description provided for @tabWallpaper.
  ///
  /// In en, this message translates to:
  /// **'Wallpaper'**
  String get tabWallpaper;

  /// No description provided for @tabQuran.
  ///
  /// In en, this message translates to:
  /// **'Quran'**
  String get tabQuran;

  /// No description provided for @tabMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get tabMore;

  /// No description provided for @wallpaperStudio.
  ///
  /// In en, this message translates to:
  /// **'Wallpaper Studio'**
  String get wallpaperStudio;

  /// No description provided for @salam.
  ///
  /// In en, this message translates to:
  /// **'Assalamu alaikum'**
  String get salam;

  /// No description provided for @greetingMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get greetingMorning;

  /// No description provided for @greetingAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get greetingAfternoon;

  /// No description provided for @greetingEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get greetingEvening;

  /// No description provided for @nextPrayerTitle.
  ///
  /// In en, this message translates to:
  /// **'Next prayer'**
  String get nextPrayerTitle;

  /// No description provided for @nextPrayerNote.
  ///
  /// In en, this message translates to:
  /// **'Prayer times are calculated on your device. Setup arrives in a later update.'**
  String get nextPrayerNote;

  /// No description provided for @dailyVerseTitle.
  ///
  /// In en, this message translates to:
  /// **'Daily verse'**
  String get dailyVerseTitle;

  /// No description provided for @dailyVerseNote.
  ///
  /// In en, this message translates to:
  /// **'Quran text is added only after its source and licence are verified.'**
  String get dailyVerseNote;

  /// No description provided for @quickAccess.
  ///
  /// In en, this message translates to:
  /// **'Quick access'**
  String get quickAccess;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get languageSystem;

  /// No description provided for @sections.
  ///
  /// In en, this message translates to:
  /// **'Sections'**
  String get sections;

  /// No description provided for @notBuiltYet.
  ///
  /// In en, this message translates to:
  /// **'Not built yet'**
  String get notBuiltYet;

  /// No description provided for @plannedFor.
  ///
  /// In en, this message translates to:
  /// **'Planned for {milestone}'**
  String plannedFor(String milestone);

  /// No description provided for @itemHadith.
  ///
  /// In en, this message translates to:
  /// **'Hadith'**
  String get itemHadith;

  /// No description provided for @itemDuas.
  ///
  /// In en, this message translates to:
  /// **'Duas & Adhkar'**
  String get itemDuas;

  /// No description provided for @itemQibla.
  ///
  /// In en, this message translates to:
  /// **'Qibla'**
  String get itemQibla;

  /// No description provided for @itemCalendar.
  ///
  /// In en, this message translates to:
  /// **'Islamic calendar'**
  String get itemCalendar;

  /// No description provided for @itemRamadan.
  ///
  /// In en, this message translates to:
  /// **'Ramadan'**
  String get itemRamadan;

  /// No description provided for @itemAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio library'**
  String get itemAudio;

  /// No description provided for @itemBookmarks.
  ///
  /// In en, this message translates to:
  /// **'Bookmarks'**
  String get itemBookmarks;

  /// No description provided for @itemFamily.
  ///
  /// In en, this message translates to:
  /// **'Family preferences'**
  String get itemFamily;

  /// No description provided for @itemSources.
  ///
  /// In en, this message translates to:
  /// **'Content sources & licences'**
  String get itemSources;

  /// No description provided for @aboutTitle.
  ///
  /// In en, this message translates to:
  /// **'About Noor'**
  String get aboutTitle;

  /// No description provided for @aboutBody.
  ///
  /// In en, this message translates to:
  /// **'Noor is a private, offline-first Islamic companion. It needs no account and does not upload your location or reading history.'**
  String get aboutBody;

  /// No description provided for @aboutFonts.
  ///
  /// In en, this message translates to:
  /// **'Fonts: Manrope, Noto Naskh Arabic and Noto Nastaliq Urdu, licensed under the SIL Open Font License 1.1.'**
  String get aboutFonts;

  /// No description provided for @sourcesIntro.
  ///
  /// In en, this message translates to:
  /// **'Every source is listed here with its licence status. Religious content is added only after its source and licence are verified.'**
  String get sourcesIntro;

  /// No description provided for @statusUnverified.
  ///
  /// In en, this message translates to:
  /// **'Unverified'**
  String get statusUnverified;

  /// No description provided for @statusLicencePending.
  ///
  /// In en, this message translates to:
  /// **'Licence pending'**
  String get statusLicencePending;

  /// No description provided for @statusVerified.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get statusVerified;

  /// No description provided for @statusRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get statusRejected;

  /// No description provided for @redistributionLabel.
  ///
  /// In en, this message translates to:
  /// **'Redistribution'**
  String get redistributionLabel;

  /// No description provided for @offlineLabel.
  ///
  /// In en, this message translates to:
  /// **'Offline storage'**
  String get offlineLabel;

  /// No description provided for @permissionYes.
  ///
  /// In en, this message translates to:
  /// **'Allowed'**
  String get permissionYes;

  /// No description provided for @permissionNo.
  ///
  /// In en, this message translates to:
  /// **'Not allowed'**
  String get permissionNo;

  /// No description provided for @permissionUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get permissionUnknown;

  /// No description provided for @noLicenceRecord.
  ///
  /// In en, this message translates to:
  /// **'No licence record'**
  String get noLicenceRecord;

  /// No description provided for @canBundleNo.
  ///
  /// In en, this message translates to:
  /// **'Not cleared for bundling'**
  String get canBundleNo;

  /// No description provided for @canBundleYes.
  ///
  /// In en, this message translates to:
  /// **'Cleared for bundling'**
  String get canBundleYes;

  /// No description provided for @quranReaderTitle.
  ///
  /// In en, this message translates to:
  /// **'Quran'**
  String get quranReaderTitle;

  /// No description provided for @surahWord.
  ///
  /// In en, this message translates to:
  /// **'Surah'**
  String get surahWord;

  /// No description provided for @versesWord.
  ///
  /// In en, this message translates to:
  /// **'verses'**
  String get versesWord;

  /// No description provided for @quranNotInstalled.
  ///
  /// In en, this message translates to:
  /// **'The Quran text is not installed yet. It is added only after its source licence is verified.'**
  String get quranNotInstalled;

  /// No description provided for @quranCredit.
  ///
  /// In en, this message translates to:
  /// **'Quran text: Tanzil Project, licensed CC BY 3.0. The text is unchanged. Source and updates: tanzil.net'**
  String get quranCredit;

  /// No description provided for @readerSurahNotFound.
  ///
  /// In en, this message translates to:
  /// **'Surah not found'**
  String get readerSurahNotFound;

  /// No description provided for @readerReadingSettings.
  ///
  /// In en, this message translates to:
  /// **'Reading settings'**
  String get readerReadingSettings;

  /// No description provided for @readerAyahByAyah.
  ///
  /// In en, this message translates to:
  /// **'Ayah by ayah'**
  String get readerAyahByAyah;

  /// No description provided for @readerContinuous.
  ///
  /// In en, this message translates to:
  /// **'Continuous'**
  String get readerContinuous;

  /// No description provided for @readerBookmarkRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove bookmark'**
  String get readerBookmarkRemove;

  /// No description provided for @readerBookmarkAyah.
  ///
  /// In en, this message translates to:
  /// **'Bookmark ayah {number}'**
  String readerBookmarkAyah(int number);

  /// No description provided for @readerPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get readerPlay;

  /// No description provided for @readerBookmark.
  ///
  /// In en, this message translates to:
  /// **'Bookmark'**
  String get readerBookmark;

  /// No description provided for @readerCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get readerCopy;

  /// No description provided for @readerTafseer.
  ///
  /// In en, this message translates to:
  /// **'Tafseer'**
  String get readerTafseer;

  /// No description provided for @readerPrevAyah.
  ///
  /// In en, this message translates to:
  /// **'Previous ayah'**
  String get readerPrevAyah;

  /// No description provided for @readerPrevSurah.
  ///
  /// In en, this message translates to:
  /// **'Previous surah'**
  String get readerPrevSurah;

  /// No description provided for @readerNextAyah.
  ///
  /// In en, this message translates to:
  /// **'Next ayah'**
  String get readerNextAyah;

  /// No description provided for @readerNextSurah.
  ///
  /// In en, this message translates to:
  /// **'Next surah'**
  String get readerNextSurah;

  /// No description provided for @readerGoToAyah.
  ///
  /// In en, this message translates to:
  /// **'Go to ayah'**
  String get readerGoToAyah;

  /// No description provided for @readerCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get readerCancel;

  /// No description provided for @readerGo.
  ///
  /// In en, this message translates to:
  /// **'Go'**
  String get readerGo;

  /// No description provided for @readerEnterNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter a number from 1 to {count}'**
  String readerEnterNumber(int count);

  /// No description provided for @readerArabicSize.
  ///
  /// In en, this message translates to:
  /// **'Arabic size: {size}'**
  String readerArabicSize(int size);

  /// No description provided for @readerLineHeight.
  ///
  /// In en, this message translates to:
  /// **'Line height: {height}'**
  String readerLineHeight(String height);

  /// No description provided for @readerTranslations.
  ///
  /// In en, this message translates to:
  /// **'Translations'**
  String get readerTranslations;

  /// No description provided for @readerTranslationTitle.
  ///
  /// In en, this message translates to:
  /// **'Translation'**
  String get readerTranslationTitle;

  /// No description provided for @readerNoTranslation.
  ///
  /// In en, this message translates to:
  /// **'No translation is installed yet. Urdu and English translations are added only after each source and licence is verified.'**
  String get readerNoTranslation;

  /// No description provided for @readerViewSources.
  ///
  /// In en, this message translates to:
  /// **'View sources'**
  String get readerViewSources;

  /// No description provided for @readerNoAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio is not installed yet. It is added only after a recitation source and its licence are verified.'**
  String get readerNoAudio;

  /// No description provided for @readerNoTafseer.
  ///
  /// In en, this message translates to:
  /// **'No tafseer is installed yet. It is added only after each source and its licence are verified.'**
  String get readerNoTafseer;

  /// No description provided for @readerCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied {ref}'**
  String readerCopied(String ref);

  /// No description provided for @readerJuz.
  ///
  /// In en, this message translates to:
  /// **'Juz'**
  String get readerJuz;

  /// No description provided for @readerPage.
  ///
  /// In en, this message translates to:
  /// **'Page'**
  String get readerPage;

  /// No description provided for @readerAyah.
  ///
  /// In en, this message translates to:
  /// **'Ayah'**
  String get readerAyah;

  /// No description provided for @typeMakki.
  ///
  /// In en, this message translates to:
  /// **'Makki'**
  String get typeMakki;

  /// No description provided for @typeMadani.
  ///
  /// In en, this message translates to:
  /// **'Madani'**
  String get typeMadani;

  /// No description provided for @tafseerTitle.
  ///
  /// In en, this message translates to:
  /// **'Tafseer {ref}'**
  String tafseerTitle(String ref);

  /// No description provided for @tafseerCouldNotRead.
  ///
  /// In en, this message translates to:
  /// **'This tafseer could not be read.'**
  String get tafseerCouldNotRead;

  /// No description provided for @tafseerNoEntry.
  ///
  /// In en, this message translates to:
  /// **'This tafseer has no entry for this ayah.'**
  String get tafseerNoEntry;

  /// No description provided for @tafseerCovers.
  ///
  /// In en, this message translates to:
  /// **'Covers ayahs {start}-{end}'**
  String tafseerCovers(int start, int end);

  /// No description provided for @sourcesNotClearedRelease.
  ///
  /// In en, this message translates to:
  /// **'Reported non-commercial. Not cleared for release.'**
  String get sourcesNotClearedRelease;

  /// No description provided for @quranSearchAyahs.
  ///
  /// In en, this message translates to:
  /// **'Search ayahs'**
  String get quranSearchAyahs;

  /// No description provided for @quranSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search Arabic, name, meaning or number'**
  String get quranSearchHint;

  /// No description provided for @quranClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get quranClear;

  /// No description provided for @quranFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get quranFilterAll;

  /// No description provided for @quranFavouriteSurahs.
  ///
  /// In en, this message translates to:
  /// **'Favourite surahs'**
  String get quranFavouriteSurahs;

  /// No description provided for @quranSortedAz.
  ///
  /// In en, this message translates to:
  /// **'Sorted A–Z. Tap for Mushaf order'**
  String get quranSortedAz;

  /// No description provided for @quranMushafOrder.
  ///
  /// In en, this message translates to:
  /// **'Mushaf order. Tap for A–Z'**
  String get quranMushafOrder;

  /// No description provided for @quranContinueReading.
  ///
  /// In en, this message translates to:
  /// **'Continue reading'**
  String get quranContinueReading;

  /// No description provided for @quranContinueSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{surah} · Ayah {number}'**
  String quranContinueSubtitle(String surah, int number);

  /// No description provided for @quranLastRead.
  ///
  /// In en, this message translates to:
  /// **'Last read · Ayah {number}'**
  String quranLastRead(int number);

  /// No description provided for @quranRemoveFavourite.
  ///
  /// In en, this message translates to:
  /// **'Remove from favourites'**
  String get quranRemoveFavourite;

  /// No description provided for @quranAddFavourite.
  ///
  /// In en, this message translates to:
  /// **'Add to favourites'**
  String get quranAddFavourite;

  /// No description provided for @quranNoFavourites.
  ///
  /// In en, this message translates to:
  /// **'No favourite surahs yet.\nTap the star on any surah to add it.'**
  String get quranNoFavourites;

  /// No description provided for @quranNoSurahMatch.
  ///
  /// In en, this message translates to:
  /// **'No surah matches your search.'**
  String get quranNoSurahMatch;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search Arabic text or 2:255'**
  String get searchHint;

  /// No description provided for @searchPrompt.
  ///
  /// In en, this message translates to:
  /// **'Type Arabic words, or an ayah like 2:255.'**
  String get searchPrompt;

  /// No description provided for @searchNoResults.
  ///
  /// In en, this message translates to:
  /// **'No matching ayahs.'**
  String get searchNoResults;

  /// No description provided for @searchShowingFirst.
  ///
  /// In en, this message translates to:
  /// **'Showing the first {count} results. Add more words to narrow down.'**
  String searchShowingFirst(int count);

  /// No description provided for @bookmarksEmpty.
  ///
  /// In en, this message translates to:
  /// **'No bookmarks yet. Tap the bookmark icon while reading.'**
  String get bookmarksEmpty;

  /// No description provided for @bookmarksAyahN.
  ///
  /// In en, this message translates to:
  /// **'Ayah {number}'**
  String bookmarksAyahN(int number);

  /// No description provided for @itemDhikr.
  ///
  /// In en, this message translates to:
  /// **'Dhikr'**
  String get itemDhikr;

  /// No description provided for @prayerFajr.
  ///
  /// In en, this message translates to:
  /// **'Fajr'**
  String get prayerFajr;

  /// No description provided for @prayerSunrise.
  ///
  /// In en, this message translates to:
  /// **'Sunrise'**
  String get prayerSunrise;

  /// No description provided for @prayerDhuhr.
  ///
  /// In en, this message translates to:
  /// **'Dhuhr'**
  String get prayerDhuhr;

  /// No description provided for @prayerAsr.
  ///
  /// In en, this message translates to:
  /// **'Asr'**
  String get prayerAsr;

  /// No description provided for @prayerMaghrib.
  ///
  /// In en, this message translates to:
  /// **'Maghrib'**
  String get prayerMaghrib;

  /// No description provided for @prayerIsha.
  ///
  /// In en, this message translates to:
  /// **'Isha'**
  String get prayerIsha;

  /// No description provided for @prayerLocationNeeded.
  ///
  /// In en, this message translates to:
  /// **'Prayer times need your approximate location. It stays on this phone and is never uploaded.'**
  String get prayerLocationNeeded;

  /// No description provided for @prayerUseLocation.
  ///
  /// In en, this message translates to:
  /// **'Use my location'**
  String get prayerUseLocation;

  /// No description provided for @prayerUpdateLocation.
  ///
  /// In en, this message translates to:
  /// **'Update location'**
  String get prayerUpdateLocation;

  /// No description provided for @prayerServicesOff.
  ///
  /// In en, this message translates to:
  /// **'Location is switched off on this phone. Turn it on, then try again.'**
  String get prayerServicesOff;

  /// No description provided for @prayerDenied.
  ///
  /// In en, this message translates to:
  /// **'Location permission was refused, so no times can be shown. You can try again.'**
  String get prayerDenied;

  /// No description provided for @prayerDeniedForever.
  ///
  /// In en, this message translates to:
  /// **'Location permission is blocked. Allow it for Noor in the phone\'s app settings, then try again.'**
  String get prayerDeniedForever;

  /// No description provided for @prayerUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not get your location. Try again outdoors or with a better signal.'**
  String get prayerUnavailable;

  /// No description provided for @prayerMethod.
  ///
  /// In en, this message translates to:
  /// **'Calculation method'**
  String get prayerMethod;

  /// No description provided for @prayerAsrSetting.
  ///
  /// In en, this message translates to:
  /// **'Asr calculation'**
  String get prayerAsrSetting;

  /// No description provided for @prayerAsrHanafi.
  ///
  /// In en, this message translates to:
  /// **'Hanafi'**
  String get prayerAsrHanafi;

  /// No description provided for @prayerAsrStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard (Shafi\'i, Maliki, Hanbali)'**
  String get prayerAsrStandard;

  /// No description provided for @prayerDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Times are calculated on your phone and can differ by a few minutes from your local mosque timetable.'**
  String get prayerDisclaimer;

  /// No description provided for @nextPrayerSetup.
  ///
  /// In en, this message translates to:
  /// **'Tap to allow your approximate location and see today\'s times.'**
  String get nextPrayerSetup;

  /// No description provided for @qiblaNeedLocation.
  ///
  /// In en, this message translates to:
  /// **'Qibla is worked out from your saved location. Set your location in Prayer first.'**
  String get qiblaNeedLocation;

  /// No description provided for @qiblaOpenPrayer.
  ///
  /// In en, this message translates to:
  /// **'Open Prayer'**
  String get qiblaOpenPrayer;

  /// No description provided for @qiblaDirection.
  ///
  /// In en, this message translates to:
  /// **'Qibla direction'**
  String get qiblaDirection;

  /// No description provided for @qiblaWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the compass…'**
  String get qiblaWaiting;

  /// No description provided for @qiblaNoSensor.
  ///
  /// In en, this message translates to:
  /// **'This phone has no compass sensor, or it is not responding. The bearing is given in degrees from north.'**
  String get qiblaNoSensor;

  /// No description provided for @qiblaAligned.
  ///
  /// In en, this message translates to:
  /// **'You are facing the Qibla'**
  String get qiblaAligned;

  /// No description provided for @qiblaCalibrate.
  ///
  /// In en, this message translates to:
  /// **'If the dial jumps, move the phone in a figure-eight to calibrate it. Keep it away from metal and magnets.'**
  String get qiblaCalibrate;

  /// No description provided for @qiblaNote.
  ///
  /// In en, this message translates to:
  /// **'Compass accuracy varies by phone. Check it against a known Qibla direction, such as your local mosque.'**
  String get qiblaNote;

  /// No description provided for @qiblaStaticDial.
  ///
  /// In en, this message translates to:
  /// **'The dial below does not move. North is at the top and the gold marker shows the Qibla direction from north. Use another phone\'s compass or a known landmark to find north.'**
  String get qiblaStaticDial;

  /// No description provided for @wallpaperSurah.
  ///
  /// In en, this message translates to:
  /// **'Surah'**
  String get wallpaperSurah;

  /// No description provided for @wallpaperAyah.
  ///
  /// In en, this message translates to:
  /// **'Ayah'**
  String get wallpaperAyah;

  /// No description provided for @wallpaperBackground.
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get wallpaperBackground;

  /// No description provided for @wallpaperSave.
  ///
  /// In en, this message translates to:
  /// **'Save to gallery'**
  String get wallpaperSave;

  /// No description provided for @wallpaperSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved to your gallery.'**
  String get wallpaperSaved;

  /// No description provided for @wallpaperSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the image.'**
  String get wallpaperSaveFailed;

  /// No description provided for @wallpaperNeedQuran.
  ///
  /// In en, this message translates to:
  /// **'The Quran text is not installed, so there is nothing to show yet.'**
  String get wallpaperNeedQuran;

  /// No description provided for @wallpaperSet.
  ///
  /// In en, this message translates to:
  /// **'Set as wallpaper'**
  String get wallpaperSet;

  /// No description provided for @wallpaperHome.
  ///
  /// In en, this message translates to:
  /// **'Home screen'**
  String get wallpaperHome;

  /// No description provided for @wallpaperLock.
  ///
  /// In en, this message translates to:
  /// **'Lock screen'**
  String get wallpaperLock;

  /// No description provided for @wallpaperBoth.
  ///
  /// In en, this message translates to:
  /// **'Home and lock screen'**
  String get wallpaperBoth;

  /// No description provided for @wallpaperSetDone.
  ///
  /// In en, this message translates to:
  /// **'Wallpaper updated.'**
  String get wallpaperSetDone;

  /// No description provided for @wallpaperSetFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not set the wallpaper.'**
  String get wallpaperSetFailed;

  /// No description provided for @wallpaperLive.
  ///
  /// In en, this message translates to:
  /// **'Apply as live wallpaper'**
  String get wallpaperLive;

  /// No description provided for @wallpaperLiveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the live wallpaper screen.'**
  String get wallpaperLiveFailed;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en', 'ur'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
    case 'ur':
      return AppLocalizationsUr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
