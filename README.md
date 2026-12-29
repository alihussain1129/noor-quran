# Noor Quran

Noor is an offline-first Islamic companion for Android, built with Flutter and Dart.

**Created and maintained by Ali Hussain.**

## Features

- Quran reader with Arabic text, reading progress, bookmarks, search, and supported translation and tafseer packs.
- Prayer-time calculations, location-aware settings, prayer notifications, Qibla direction, and Hijri calendar tools.
- Ramadan tools, including reading goals, optional daily worship checklist, and a private fasting journal.
- Hadith and dua libraries with source-aware content handling.
- Wallpaper Studio with scheduled wallpaper changes, bundled offline backgrounds, and occasion-aware Quran Ayat or Hadith selection.
- Quran recitation playback with reciter selection and word-synchronized highlighting when verified timing data matches the recording and verse.
- Password-protected encrypted backup and restore for supported app data.
- Optional self-hosted Quran Foundation content-sync gateway; the gateway is not required for reading content already installed on the device.

## Offline behavior

Noor keeps supported installed reading content and personal data on the device. Network access is needed for features that fetch or stream remote content, such as online recitation or optional content refresh. Wallpaper backgrounds included in the app are available offline.

Content availability depends on the installed dataset. Noor does not treat a source as approved for redistribution merely because it can be downloaded. Review the source, attribution, and terms before adding or redistributing content.

## Build and test

Requirements: Flutter SDK compatible with the Dart constraint in `pubspec.yaml`, Android SDK, and Java 17.

```bash
flutter pub get
flutter analyze --no-fatal-infos
flutter test --reporter expanded
flutter build apk --release --target-platform android-arm64
```

The GitHub Actions workflow runs analysis, tests, Android compilation, wallpaper validation, and release packaging. The distributable release job uses repository Actions secrets for signing; never commit a keystore, signing properties, passwords, or private API credentials.

## Documentation

- [Backup and restore](docs/BACKUP_AND_RESTORE.md)
- [Offline-first content contract](docs/OFFLINE_FIRST_CONTENT_CONTRACT.md)
- [Content sources](docs/CONTENT_SOURCES.md)
- [Content licensing review](docs/CONTENT_LICENSES.md)
- [Occasion-aware wallpaper and Ramadan behavior](docs/OCCASION_WALLPAPER_AND_RAMADAN_PLAN.md)
- [Wallpaper library](docs/AUTOMATIC_WALLPAPER_LIBRARY.md)
- [Self-hosted Quran Foundation sync gateway](backend/quran-foundation-sync-gateway/README.md)

Historical audit reports are retained under `docs/`. They describe the state at the date shown in each report; use current CI results and current source code for present build status.

## Project ownership

Noor Quran is a personal project created and maintained by **Ali Hussain**.
