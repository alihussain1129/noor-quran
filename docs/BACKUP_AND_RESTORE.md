# Noor backup and restore

## Purpose

Noor stores personal data in Android app-private storage. Android normally removes
that data when the application is uninstalled. SQLite persistence while Noor is
installed is not an uninstall-proof backup.

The Backup & restore screen creates a portable, password-protected `.noorbackup`
file using Android's Storage Access Framework. The user chooses where to save it
(for example Downloads, a USB drive, or a document provider). Noor does not upload
the backup to an account or require a cloud service.

## Included data

- The main `noor.db` database, including installed content packs and Quran bookmarks.
- Other SQLite database files in Noor's database directory, including `hadith.db`.
- Supported Flutter SharedPreferences values and Noor's native Android preference stores, including live-wallpaper content, prayer alarm schedules, and selected alarm-tone URIs.
- App settings, reader positions,
  Hadith bookmarks/last-read state, Dhikr counters, and prayer/wallpaper preferences.
- Files under Noor's private files directory, including wallpaper generations and
  app-managed wallpaper images.

Bundled assets are part of the installed application and are not duplicated into
the backup. External files referenced by content URIs or other apps are not copied. A selected
ringtone URI is saved, but Android may require the user to select that tone again
after reinstalling if its provider permission was not retained.

## Encryption format

The Android implementation uses:

- PBKDF2-HMAC-SHA256 with 310,000 iterations.
- A random 16-byte salt.
- AES-256-GCM with a random 12-byte nonce and a 128-bit authentication tag.
- An authenticated header containing the format marker, KDF iteration count,
  salt, and nonce.

The archive inside the encrypted envelope is gzip-compressed JSON. Each database
and app-managed file has a byte length and SHA-256 digest. Import validates the
format, application ID, paths, entry sizes, hashes, SQLite integrity, and foreign
key consistency of the main database before changing live data.

A forgotten password cannot be recovered by Noor. Keep the password separately
from the backup file.

## Restore safety

Before replacing anything, Noor creates a private recovery snapshot containing
the current databases, supported preferences, and app-private files. A restore
marker is written before the live data is changed. If the process is interrupted,
startup checks the marker and restores the pre-restore snapshot before opening
SQLite.

After a successful restore, Noor closes so that the next launch opens the restored
database files and reloads preferences. The pre-restore snapshot is retained in
Noor's private files directory as an additional short-term recovery copy; it is
still removed if Noor is uninstalled. It is not a substitute for the exported
backup.

## User workflow

1. Open **More → Backup & restore**.
2. Choose **Create encrypted backup**, set a password, and select a destination.
3. Keep the `.noorbackup` file somewhere outside Noor's app storage.
4. After reinstalling, use the **Restore it** link on Noor's first-run welcome
   screen, or open **More → Backup & restore**.
5. Select the backup, enter its password, review the contents, and confirm.
6. Reopen Noor after the restore screen closes the app.

## Current limitations and verification

This source implementation is Android-specific for file selection and encryption.
It requires runtime verification on a real Android device. The current source
archive does not include Flutter or Dart executables in the inspection
environment, so Flutter analyzer/tests and an Android build have not been run
here. Do not treat this feature as release-qualified until the Android
create/export/uninstall/reinstall/import drill has passed on a device.

The app does not currently perform scheduled automatic backups. Users must
create and export a backup before uninstalling or changing devices.
