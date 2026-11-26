# Noor content implementation status — 2026-11-25 source archive

## Verified in this archive

- Quran Arabic: `assets/quran/quran-uthmani.txt` contains 6,236 unique
  `(surah, ayah)` records across 114 surahs. It is kept verbatim. The required
  Tanzil notice is provided separately at `assets/quran/NOTICE.txt`.
- Urdu translation: QuranEnc Junagarhi, version 1.1.3, 6,236 rows, including
  source footnotes. The exact title/translator/publisher are in the pack's
  `meta` object.
- English translation: QuranEnc / Noor International Center, version 1.1.2,
  6,236 rows, including source footnotes. Do not label this edition as Saheeh
  International; the pack metadata names Noor International Center.
- The manifest SHA-256 values match both translation JSON files.
- Existing Quran reader providers already support per-ayah translation text,
  source credits and expandable footnotes.

## Implemented in this pass

- Added an official QuranEnc tafseer export utility:
  `tools/fetch_quranenc_tafseer.py`. It lists official editions by language,
  fetches all 114 surah responses, preserves source block text and type,
  checks source block IDs and ayah ranges, requires coverage of all 6,236
  ayahs before writing, writes the existing Noor blocks-pack format, records
  source/version/retrieval/checksum metadata, and refuses to overwrite output.
  The pack still enters Noor as licence-pending until reviewed in the app.
- Added an English Hadith reader tab. It is enabled only when the installed
  database sets `termsConfirmed=true` and `en_enabled=true` and contains an
  `en` column. Existing Arabic-only and Urdu-only databases continue to work.
- Extended Hadith search to search Arabic plus only those Urdu/English columns
  that are both present and explicitly enabled by source metadata.
- Verified production Hadith databases now expose enabled Urdu/English rows to
  the existing wallpaper library, preserving source attribution metadata and
  never inventing grade values.
- Added the official HadeethEnc source to the content registry as pending.
- Added a unified offline search screen reachable from the Home search icon and More settings. It searches installed Quran Arabic, all installed Quran translations and footnotes, installed Tafseer packs, the enabled Hadith languages, and installed Dua packs. Results open the relevant reader/location. Optional libraries are independently searched so an absent Hadith pack does not block Quran results.
- Added the Hadith database contract and the separate Tanzil notice.

## Still not complete / must not be misrepresented

- Tafseer: no requested Bayan-ul-Quran or Tafhim-ul-Quran corpus is bundled.
  No redistribution permission for those exact editions has been established.
  The QuranEnc fetcher is a source-preserving import tool, not a bundled
  Tafseer dataset. It must be run against an exact key from the official
  catalogue, and only an edition with complete coverage passes its default
  validation.
- Hadith: there is no `assets/hadith/hadith.json` and no installed Hadith DB
  in this source archive. The official HadeethEnc site offers Arabic, Urdu and
  English SQLite exports, but they are separate downloads; their schema,
  shared IDs, completeness and grade/reference fields must be inspected before
  any merge. The English tab is now wired for a correctly built database but
  no real English Hadith corpus is supplied here.
- The six Kutub al-Sittah are not bundled as complete collections.
- Duas: parser/installer/screens exist, but no Dua corpus is bundled.
- Global cross-library search is implemented for content already installed on the device; it cannot return content that is not installed.
- Audio/recitation corpus is not bundled.

## Validation performed in this environment

- Quran source: 6,236 unique ayah records; 114 surahs.
- Urdu and English QuranEnc JSON: each contains 6,236 rows; SHA-256 matches
  the current manifest.
- `tools/fetch_quranenc_tafseer.py`: Python bytecode compilation passed.
  Its exporter was exercised with a synthetic, non-religious 6,236-block
  fixture and produced a structurally complete Noor pack. No actual QuranEnc
  tafseer was downloaded in this environment because outbound DNS/network
  access was unavailable.
- Flutter and Dart are not installed in this environment. Therefore no
  `flutter analyze`, Flutter tests, Android build or device test is claimed.

## Sahih al-Bukhari follow-up source tooling

- `tools/build_bukhari_db.py` now builds the Arabic `ara-bukhari` source into
  `content-staging/hadith/hadith.db`; it preserves source identifiers and Arabic text,
  adds source/book metadata and optional detail columns, and refuses to
  overwrite an existing DB.
- The generated DB is deliberately a candidate until the owner reviews the
  Unlicense and runs `tools/confirm_bukhari_source.py --accept-unlicense`.
- The app copies the bundled DB into its application database folder on first
  launch only if no existing DB is present. Existing user databases are not
  overwritten.
- The Bukhari reader now displays chapter, narrator, grade/source and canonical
  link fields only when the selected source supplies them.
- This source archive does not yet contain the generated database. The builder
  supplies Arabic only; Urdu/English translations remain pending a
  rights-cleared edition and stable source-ID match. The bulk Arabic edition
  does not separately provide chapter titles or narrator fields.
