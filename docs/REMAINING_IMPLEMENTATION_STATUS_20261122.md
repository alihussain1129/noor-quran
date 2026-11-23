# Noor implementation status — 2026-11-22

This report describes the uploaded `Noor-current-source.zip` plus the prayer
notification patch in this archive. It does not claim that Android device
behaviour has been verified.

## Implemented in the uploaded source

- Prayer time calculation, location settings, calculation method and Asr madhab.
- Tafseer reader UI and SQLite tables for installed packs.
- Hadith reader UI and wallpaper model support.
- Automatic wallpaper planner/worker, wallpaper generation storage and native
  live-wallpaper schedule reader.
- Existing Quran reader, translations, bookmarks and search.

## Added by this patch

- A prayer notification setting on the Prayer screen.
- A rolling 370-day schedule for Fajr, Dhuhr, Asr, Maghrib and Isha.
- Android AlarmManager scheduling that arms only the next prayer.
- Notifications and advancement to the next scheduled prayer.
- Restoration of the next alarm after device reboot.
- Refresh when Noor starts and when prayer method, madhab or location changes.
- An inexact Android alarm fallback when exact-alarm access is unavailable.
- Unit tests for schedule construction.

## Still not complete

### Hadith content

The uploaded project has `assets/hadith/README.txt`, but no
`assets/hadith/hadith.json`. Therefore the Hadith screen has no bundled
collection to display. The earlier 1,980-record candidate collection is not in
this ZIP and was intentionally gated with `termsChecked: false`. Do not enable
it, merge Arabic and Urdu by ID, or invent missing translations until its
source/version and owner acceptance are resolved.

HadeethEnc publishes conditions for downloading and republishing translations:
preserve text unchanged, attribute HadeethEnc.com, retain version information,
update to the latest version, notify the source about notes/corrections, and
avoid inappropriate advertising. The app must still record the owner's
acceptance and preserve the source version metadata before enabling a dataset.

### Tafseer content/downloads

The reader and tables exist, but there is no pack catalogue, downloader,
installer UI or bundled tafseer. QuranEnc documents tafsir endpoints, but the
publicly visible reuse conditions need to be confirmed for the specific tafsir
edition before Noor stores it offline. No tafseer text has been fabricated or
bundled by this patch.

### Other More-tab entries

Duas/Adhkar, Islamic calendar, Ramadan, audio library and family preferences
remain placeholder rows in the uploaded source.

## Validation

- The uploaded source's latest user-reported run: `flutter analyze` clean and
  321 tests passed before this patch.
- This patch adds three Dart unit tests, but Flutter/Dart are not installed in
  the patch-building environment, so `flutter analyze`, `flutter test` and
  Android Gradle build have not been run here.
- Android manifest XML parses successfully; Kotlin files pass a delimiter and
  syntax-parser check, but Android SDK symbols were unavailable for a real
  Kotlin/Gradle compile.
- No Quran text, Quran correction, or font asset was changed.
- Device testing is still required for notification permission, background
  delivery, app-closed delivery and reboot restoration.
