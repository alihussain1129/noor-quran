# Noor implementation report — 2026-11-25 latest source ZIP

## Source and preservation

- Input: `Noor-latest-20261125-205514.zip`
- Input SHA-256: `5485c815069893a156b83fcb2aedc2e5b3a77ddc8f7e8bda24a522089c0de15b`
- Work was performed on an extracted copy. The uploaded original archive was not modified.
- A separate byte-for-byte backup of the input ZIP was retained at `/mnt/data/Noor-implemented-20261125.original-backup.zip`; all edits were made only in an extracted working copy.
- No app database, user data, signing key, release guard, package ID, or Android application ID was reset or regenerated.

## Implemented

1. **Unified offline search**
   - Added a Home search shortcut and a More-screen entry.
   - Added a single search view across installed Quran Arabic/translations/footnotes, Tafseer, enabled Hadith languages and Dua packs.
   - Search results navigate to the matching surah/ayah, Tafseer pack, Hadith reader or Dua category.
   - Searches use parameterized SQL and escape SQL LIKE wildcards; missing optional Hadith data does not prevent other libraries from being queried.

2. **HadeethEnc source staging**
   - Added `tools/fetch_hadeethenc_sources.py`, which requires an explicit terms-acceptance flag, retains original official ZIPs, safely extracts a single SQLite file per language, checks SQLite integrity, hashes source files and inventories tables/columns/row counts.
   - Added three offline tests for extraction, multi-database rejection and no-overwrite behaviour.
   - Added `tools/apply_noor_update.sh` to safely apply this update to an existing Noor checkout after backing up every replaced file.

3. **Quran integrity and attribution**
   - Verified 6,236 unique Arabic ayah references across all 114 surahs.
   - Verified both QuranEnc translation packs contain exactly those 6,236 references and match the SHA-256 values in their manifest.
   - Added the Tanzil copyright/terms notice as `assets/quran/NOTICE.txt` without editing the Arabic Quran text file.
   - Registered the notice in `pubspec.yaml`.

4. **QuranEnc Tafseer pack export**
   - Added `tools/fetch_quranenc_tafseer.py`.
   - `--list` reads the current official catalogue for a language.
   - The exporter fetches the selected edition's 114 surah responses, preserves block text and type, validates source IDs and ayah ranges, and refuses to write unless the data covers all 6,236 ayahs.
   - It records the source key, edition/version, retrieval timestamp, source URL, attribution, licence note and SHA-256.
   - It refuses to overwrite an existing output file. Noor's own pack installer still leaves the licence pending until reviewed.

5. **Hadith language support**
   - Added the English tab to the existing Hadith reader.
   - English is enabled only when `termsConfirmed=true`, `en_enabled=true`, and an `en` database column exists. Urdu follows the same rule for `ur`.
   - Hadith search now searches Arabic and only the Urdu/English columns explicitly enabled by source metadata.
   - The production Hadith library used by wallpaper features now carries enabled Urdu/English translations and their source attribution metadata. It does not invent grades.
   - Added HadeethEnc.com to the source registry as pending; no dataset is automatically approved.

6. **Documentation and tests**
   - Added `docs/HADITH_DATABASE_FORMAT.md` and `docs/CONTENT_IMPLEMENTATION_STATUS_20261125.md`.
   - Updated content integration, source, licence and validation documents.
   - Added six offline Python unit tests for the Tafseer exporter and a synthetic full-coverage pack-generation check.
   - Updated Hadith reader/store/search/database-source tests for the new English and multilingual behaviour.

## Verification performed

- Quran Arabic: 6,236 unique ayahs, 114 surahs; sequence matches generated surah metadata.
- Urdu Junagarhi: 6,236 rows; SHA-256 matches manifest.
- English Noor International Center: 6,236 rows; SHA-256 matches manifest.
- `python3 -m unittest tools.test_fetch_hadeethenc_sources tools.test_fetch_quranenc_tafseer -v`: 9 passed.
- `python3 -m py_compile tools/fetch_hadeethenc_sources.py tools/test_fetch_hadeethenc_sources.py tools/fetch_quranenc_tafseer.py tools/test_fetch_quranenc_tafseer.py`: passed.
- Synthetic exporter fixture: 6,236 synthetic blocks exported and validated. This tests the tool, not Quran/Tafseer source content.
- `pubspec.yaml` parsed as valid YAML.
- A delimiter scan was performed on edited Dart files. This is not a substitute for the Dart analyzer.
- Global-search SQL was validated against an in-memory SQLite fixture using the app migration table shapes. This is not a Flutter widget or runtime test.
- The update application script was tested against a temporary Noor-shaped target and confirmed to back up replaced files before copying.

## Not completed — do not claim otherwise

- **No actual Tafseer corpus was downloaded or bundled.** The requested Bayan-ul-Quran and Tafhim-ul-Quran editions remain absent, and their exact redistribution rights are not verified. QuranEnc's official catalogue does list other Tafseer editions; use the exporter with an exact key from its live catalogue and validate the specific edition before installing it.
- **No actual Hadith corpus was downloaded or bundled.** The official HadeethEnc page provides separate Arabic, Urdu and English SQLite downloads, but the files could not be fetched in this environment. Their schemas, common IDs, version alignment and completeness must be checked before merging. The English reader/search path is implemented but remains dormant until a correctly built database is installed.
- The six Kutub al-Sittah are not bundled as complete collections.
- No Dua corpus is bundled.
- Global cross-library search is implemented for installed content only; its Dart/Flutter runtime remains unverified in this environment.
- No audio/recitation corpus is bundled.
- Flutter and Dart are not installed in this execution environment. `flutter analyze`, `flutter test`, Android APK build and physical-device verification were not run. Run these on the user's Pop!_OS Flutter environment before merging/releasing.

## Tafseer import steps on the development machine

1. From the Noor project root, run `python3 tools/fetch_quranenc_tafseer.py --language ur --list` and inspect the live official catalogue. The official Urdu Tafsir al-Sa'di page is `https://quranenc.com/en/browse/urdu_saadi`; confirm the exact catalogue key/version before export.
2. Choose the exact edition key and use the author/publisher exactly as shown by the source. Export to a new filename; the tool will refuse to overwrite.
3. Review QuranEnc's current terms and the exact edition metadata. Do not change the text or footnotes.
4. Copy the generated JSON to Noor's Android `tafseer_blocks_import` folder and use the existing Tafseer Packs import screen.
5. Record the source/licence review in Noor's content registry. Release builds continue to reject packs that are not verified for redistribution and offline storage.

No APK was built in this pass, as requested.


## Follow-up: Sahih al-Bukhari reader and database path

After the user applied the previous 19-file update, their local `flutter analyze`
reported four undefined `HadithRow.ur` / `.en` getters. Root cause: the previous
apply script copied the global-search screen but omitted its matching updated
`hadith_store.dart`. The follow-up apply script now includes the store model and
all related Hadith files, so the screen and model are kept in sync.

Added in this follow-up source update:

- Source-aware optional Hadith fields: chapter title, narrator, grade, grade
  source and canonical URL. They are queried only if the installed database has
  those columns, preserving compatibility with older SQLite databases.
- The reader's reference panel now displays those fields only when present,
  alongside collection/book/number and Arabic-source attribution.
- The Sahih al-Bukhari list shows source-supplied chapter titles when available.
- `tools/build_bukhari_db.py` builds an offline SQLite candidate from the
  `ara-bukhari` edition, preserving Arabic and source identifiers and refusing
  to overwrite an existing database. It writes to `content-staging/hadith/hadith.db`.
- `tools/confirm_bukhari_source.py` requires explicit `--accept-unlicense`,
  validates the source metadata, SQLite integrity and minimum row count, and
  only then marks the database verified.
- The Hadith provider copies the bundled DB into app data on first launch only
  when no DB exists; existing app databases are never overwritten.
- Added offline builder/confirmation tests and the full Bukhari source/format
  guide. Synthetic fixtures are used only in tests and are not Hadith content.

Verification in this environment: 3 HadeethEnc staging tests, 6 QuranEnc
Tafseer exporter tests and 5 Bukhari builder/confirmation tests passed. The
29-file apply script was tested against a temporary Noor-shaped project and
confirmed to back up the old Hadith store before replacing it while preserving
an unrelated user file. Flutter/Dart are not installed here, so this does not
claim Dart analysis or Flutter tests pass.

Content limits: this importer provides Arabic only. The `ara-bukhari` bulk
edition does not separately provide narrator or chapter-title fields, so those
remain blank unless a future source supplies them. The authenticity label is
collection-level (“Sahih by inclusion in Sahih al-Bukhari”), not a fabricated
independent grader's assessment. Urdu is still pending a rights-cleared edition
and stable-ID alignment. The user's HadeethEnc staging is a separate
encyclopedia dataset, not a full Bukhari translation.
