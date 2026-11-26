# Content validation report — 2026-11-25

Environment lacks Flutter/Dart, so runtime validation was not executed.

- Quran Arabic: file is present. Full Ayah-count/text integrity checks were not run in this environment.
- Urdu Junagarhi translation pack: present.
- English QuranEnc / Noor International Center translation pack: present.
- Hadith corpus: missing from supplied ZIP; cannot validate count, numbering, grades, book/chapter hierarchy, or translation coverage.
- Tafseer: no corpus; cannot validate Ayah mapping, edition/page/volume coverage.
- Duas: no corpus; cannot validate Arabic/translations/references.
- Licenses: source terms for each exact dataset require confirmation before redistribution.

No incomplete dataset should be represented as complete in app UI or release notes.


## Follow-up validation — latest ZIP (2026-11-25)

- Quran Arabic: 6,236 unique references, all 114 surahs; ordered references
  match the app's generated surah metadata.
- QuranEnc Urdu Junagarhi v1.1.3: 6,236 rows; manifest SHA-256 matches.
- QuranEnc English / Noor International Center v1.1.2: 6,236 rows; manifest
  SHA-256 matches. The English edition must not be renamed Saheeh International.
- The QuranEnc Tafseer exporter passed Python compilation, six offline helper
  tests, and a synthetic 6,236-block pack-generation test. This validates the
  exporter mechanics only, not the religious source data.
- No real Tafseer or Hadith corpus was downloaded because outbound network/DNS
  access was unavailable in the build environment. The actual content remains
  absent from this ZIP.
- Flutter/Dart are not installed in this environment, so Dart analysis,
  Flutter tests, Android build and device verification remain unrun.

## Follow-up source tooling and search — 2026-11-25

- Added HadeethEnc staging utility and three offline tests: 9 Python tests now
  pass across both QuranEnc exporter and HadeethEnc staging suites.
- HadeethEnc downloader tests verify single-SQLite extraction, reject archives
  containing multiple SQLite databases, and refuse to overwrite an existing
  extracted database.
- Global-search SQL was executed against an in-memory SQLite fixture using
  the application's table shapes; SQL syntax and bind counts passed.
- The safe update script was exercised against a temporary Noor-shaped project;
  it backed up an existing modified target file before copying the update.
- No actual HadeethEnc SQLite ZIP or Tafseer text was fetched: outbound DNS is
  unavailable in this environment. No Hadith/Tafseer/Dua dataset is bundled by
  this update.
- Flutter and Dart are still unavailable here; the new global-search Dart UI
  and route have not been analyzed or run in Flutter.
