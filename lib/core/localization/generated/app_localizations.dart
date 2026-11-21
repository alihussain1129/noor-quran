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
