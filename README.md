# Noor Quran

Noor is an offline-first Islamic companion for Android, built with Flutter and Dart.

**Created and maintained by Ali Hussain.**

[![Flutter CI](https://github.com/alihussain1129/noor-quran/actions/workflows/flutter-ci.yml/badge.svg?branch=feature/live-wallpaper-studio-optimization)](https://github.com/alihussain1129/noor-quran/actions/workflows/flutter-ci.yml)

## Get Noor for Android

The current public download is a **prerelease ARM64 APK**. It is not presented as a stable Play Store release.

- [Download Noor 1.0.0 — Wallpaper Studio (ARM64)](https://github.com/alihussain1129/noor-quran/releases/tag/v1.0.0-wallpaper-studio-20261230)
- [Download APK directly](https://github.com/alihussain1129/noor-quran/releases/download/v1.0.0-wallpaper-studio-20261230/app-release.apk)
- [All GitHub releases](https://github.com/alihussain1129/noor-quran/releases)

Install only if your Android device supports ARM64 APKs. Android may ask you to allow installation from your browser or file manager. Review the release notes before installing.

## Features

- **Quran:** Arabic reading, reading progress, bookmarks, search, translations, and supported tafseer packs.
- **Prayer:** prayer-time calculations, location-aware settings, prayer notifications, Qibla direction, and Hijri calendar tools.
- **Hadith and duas:** offline libraries with source-aware content handling.
- **Ramadan:** reading goals, optional daily worship checklist, and a private fasting journal.
- **Wallpaper Studio:** scheduled wallpaper changes, bundled offline backgrounds, and occasion-aware selection of a single Quran Ayat or Hadith item.
- **Recitation:** audio playback, reciter selection, and word-synchronized highlighting when verified timing data matches the recording and verse.
- **Personal data:** password-protected encrypted backup and restore for supported app data.
- **Optional content sync:** a self-hosted Quran Foundation content-sync gateway. It is not required to read content already installed on the device.

## Offline behavior

Noor keeps supported installed reading content and personal data on the device. Network access is needed for features that fetch or stream remote content, such as online recitation or optional content refresh. Bundled Quran, Hadith, and wallpaper content is available offline as included in the installed build.

Content availability depends on the installed dataset. A source is not approved for redistribution merely because it can be downloaded. Review source terms, attribution, and redistribution permissions before adding or shipping content.

## Project structure

The codebase is organized to support future feature growth without turning shared infrastructure into a dependency of every feature.

- `lib/app/` — application startup, routing, shell, theme, design system, and locale wiring.
- `lib/core/` — shared infrastructure such as storage, database, backup, content, fonts, localization, and sync.
- `lib/features/<feature>/` — feature-owned data, presentation, and other feature-specific code.
- `lib/shared/` — reusable UI pieces that are genuinely shared across features.
- `assets/` — bundled application content, fonts, and wallpaper backgrounds.
- `test/` — automated tests organized around app, core, and feature behavior.
- `android/` — Android platform integration and native services.
- `backend/` — optional self-hosted services that support the app.
- `tool/` — project-level checks, release validation, and Quran metadata generators ([tool guide](tool/README.md)).
- `tools/` — content preparation, source review, import, validation, and staging utilities ([content tools guide](tools/README.md)).
- `scripts/` — retained project shell workflows and historical helpers ([script guide](scripts/README.md)).
- `docs/` — maintained architecture guides, feature documentation, and dated audit evidence.

See the [architecture guide](docs/ARCHITECTURE.md), [documentation index](docs/README.md), and [contribution guide](CONTRIBUTING.md) before adding a feature or changing shared infrastructure.

## Build and test

Requirements: Flutter SDK compatible with the Dart constraint in `pubspec.yaml`, Android SDK, and Java 17.

```bash
flutter pub get
flutter analyze --no-fatal-infos
flutter test --reporter expanded
python3 -m unittest discover -s tools -p 'test_*.py' -v
```

The GitHub Actions workflow runs analysis, Flutter tests, offline content-tool tests, Android compilation, and content staging/validation on normal pushes and pull requests. A signed distributable APK build is separate and requires an explicit manual workflow opt-in. It uses repository Actions secrets for signing. Never commit a keystore, signing properties, passwords, or private API credentials.

## Project status and ownership

Noor Quran is an actively developed personal project created and maintained by **Ali Hussain**. The current release channel and branch status are described in GitHub Releases and Actions; a successful CI run does not replace testing on physical devices.

