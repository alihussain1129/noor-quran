# Content integration status

Quran Arabic and two complete QuranEnc translation editions are bundled. The
reader already supports per-ayah translations, source credits and expandable
footnotes. The Arabic source is kept verbatim with its Tanzil notice in
`assets/quran/NOTICE.txt`.

Hadith: the installed database reader supports Arabic and now supports Urdu and
English when the database contains the matching columns and explicitly enables
them in source metadata. Search covers Arabic and any enabled translation
columns. The reader and wallpaper content library preserve translation text and
source attribution. The source ZIP still has no Hadith JSON/database; no real
Hadith content can be shown until a reviewed dataset is installed. Follow
`docs/HADITH_DATABASE_FORMAT.md`. The official HadeethEnc site provides
separate Arabic, Urdu and English SQLite exports; do not join them until their
source IDs, schemas and editions have been verified.

Tafseer: pack format, installer, validator, reader, search and management UI
exist. `tools/fetch_quranenc_tafseer.py` now lists official QuranEnc editions
and can export a complete 114-surah/6,236-ayah-coverage edition into Noor's
blocks-pack format without modifying source text. It refuses partial coverage
and output overwrite. The exporter was tested with synthetic fixture data; no
actual tafseer was downloaded in this environment. Bayan-ul-Quran and
Tafhim-ul-Quran are not bundled, and their exact redistribution permissions
remain unverified.

Duas: pack format/installer and screens exist; no Dua pack is bundled.

Safe flow: obtain from a permitted source; record exact edition/version and
terms; validate schema, references and coverage; checksum; stage to temporary
storage; verify; install transactionally; update the content registry only
after successful validation; retain recoverable prior data; and display counts
from the actual installed database. Never invent missing translation,
reference, grade, or commentary content.

## Unified search update — 2026-11-25

The Home header and More screen now expose one global search route. It queries
Quran Arabic, installed Quran translations and footnotes, installed Tafseer,
enabled Hadith language columns, and installed Dua packs. A result opens its
surah/ayah, Tafseer pack, Hadith reader, or Dua category. This searches only
what is installed locally; it does not supply missing datasets. Dart/Flutter
runtime verification is pending on the development machine.

HadeethEnc source staging is available through
`tools/fetch_hadeethenc_sources.py`. It requires the operator to pass
`--accept-terms`, retains original source archives, checks SQLite integrity,
and emits a schema/hash report. It deliberately does not merge or install the
separate Arabic/Urdu/English databases.
