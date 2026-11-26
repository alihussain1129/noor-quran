# Noor source audit and backup/restore implementation

**Inspected source archive:** `Noor-backup-restore-source-20261125-222329.zip`  
**Archive SHA-256:** `30b45f04b995c775330be6190a841a6f68775a894d85b79db1036ef08084686d`  
**Inventory:** 403 archive entries; 177 files under `lib/`; 109 test files.  
**Project state:** source snapshot only; no `.git` directory was included.

## Audit findings before changes

1. `lib/core/database/app_database.dart` opens the main `noor.db` in the app's private SQLite database directory. The current migration list ends at schema version 9.
2. `lib/features/hadith/data/hadith_providers.dart` installs and opens a separate `hadith.db` in the same private database directory.
3. Personal app state is distributed across `SharedPreferences` and SQLite. Examples include Quran bookmarks, reading state, Hadith bookmarks/last-read state, Dhikr counters, theme/language settings, prayer preferences, and wallpaper settings.
4. Android native code also uses separate preference stores: `noor_wallpaper`, `noor_prayer_alarm_store`, and `noor_alarm`.
5. Wallpaper files and generation data live below the app-private files directory.
6. The inspected source had no backup/restore service, UI, import/export flow, or recovery-on-startup implementation.
7. The Android manifest did not declare explicit backup rules for these data categories. Android uninstall removes app-private databases, preferences and files; local persistence alone does not protect them.

## Implemented in this update

- Added a versioned Noor backup archive with per-entry SHA-256 checks, bounded paths and size limits.
- Added password-protected Android export/import using the Storage Access Framework. The user chooses the destination/source; no cloud account is required.
- Encryption uses PBKDF2-HMAC-SHA256 (310,000 iterations), a random 16-byte salt, AES-256-GCM, a random 12-byte nonce, and a 128-bit authentication tag. The header is authenticated as additional data.
- Backup includes `noor.db`, other `.db` files (including `hadith.db` when present), supported Flutter `SharedPreferences`, the native wallpaper/alarm preference stores, and files under Noor's private files directory.
- Restore validates archive identity, paths, sizes, hashes, SQLite integrity, main-database foreign keys and supported schema version before changing live data.
- Restore makes a private pre-restore recovery snapshot of databases, preferences and app-private files. A marker is written before replacement. Startup restores that snapshot before opening SQLite if an earlier restore was interrupted.
- Restore closes the app database and the optional read-only Hadith database before replacing database files, then asks the user to reopen Noor.
- Added **More → Backup & restore**, a restore link on the first-run welcome screen, and a last-backup reminder.
- Added startup cleanup for abandoned plaintext temporary backup/decryption files. Interrupted restore recovery runs before the main database is opened.
- Added documentation and archive codec tests.

## Files changed

- `lib/core/backup/backup_archive.dart` (new)
- `lib/core/backup/noor_backup_service.dart` (new)
- `lib/features/more/presentation/backup_restore_screen.dart` (new)
- `test/core/backup/backup_archive_test.dart` (new)
- `android/app/src/main/kotlin/com/noor/noor/MainActivity.kt`
- `lib/main.dart`
- `lib/app/router.dart`
- `lib/features/more/presentation/more_screen.dart`
- `lib/features/more/presentation/welcome_screen.dart`
- `lib/features/hadith/data/hadith_store.dart`
- `README.md`
- `docs/BACKUP_AND_RESTORE.md`

## Verification performed in this environment

- Original ZIP integrity: passed.
- Existing Python unit tests: 15 passed (`test_build_bukhari_db`, `test_fetch_hadeethenc_sources`, `test_fetch_quranenc_tafseer`).
- Android XML parsing: passed.
- Kotlin source parser check: no Kotlin syntax/`expecting` errors were reported. Full compilation was not possible because Android SDK and Flutter embedding dependencies are not installed in this environment.
- Flutter/Dart executables are not installed here. `flutter analyze`, Flutter tests (including the new archive tests), and Android Gradle builds were **not run**.
- No APK was built.

## Important limitations before release

1. The backup/restore UI and native file-picker/encryption bridge are Android-specific in this update. Other Flutter desktop platforms show the feature as unavailable.
2. Backups are manual. Noor does not schedule or upload backups automatically. The user must export the `.noorbackup` file to storage outside Noor before uninstalling or changing devices.
3. A forgotten password cannot be recovered.
4. External content-URI files are not copied. A selected ringtone URI is restored as a setting, but Android may require the user to choose that tone again if provider access was not retained.
5. The archive has explicit size limits (64 MiB per entry, 128 MiB combined source data, 256 MiB expanded archive). Large user-generated content beyond those limits is rejected rather than partially backed up.
6. Device-level verification is still required: create backup, confirm the saved file is encrypted, uninstall/reinstall, restore, then verify bookmarks, last-read state, settings, Hadith state, Dhikr counters, prayer alarms, and wallpaper generations.
7. This source snapshot does not include Git history. The update ZIP is a complete source snapshot based on the uploaded archive, not a Git commit or a replacement for the user's local working tree.

