# Noor Hadith database contract

Noor's installed local database is `hadith.db`. The reader opens it read-only.
The current minimum schema is:

```sql
CREATE TABLE hadith (
  id TEXT PRIMARY KEY,
  sort REAL NOT NULL,
  book INTEGER,
  hno INTEGER,
  book_source TEXT,
  ar TEXT NOT NULL,
  ar_search TEXT NOT NULL,
  ur TEXT, en TEXT,
  chapter_title TEXT, narrator TEXT, grade TEXT,
  grade_source TEXT, canonical_url TEXT
);
CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);
```

Optional detail columns are `chapter_title`, `narrator`, `grade`, `grade_source` and `canonical_url`; each is displayed only when the selected source actually supplies it. Optional translation columns are `ur TEXT` and `en TEXT`. They are shown only
when the matching metadata flag is exactly `true` and `termsConfirmed` is also
`true`:

- `ur_enabled=true` enables `urduFor(id)`.
- `en_enabled=true` enables `englishFor(id)`.
- `ur_note` / `en_note` may carry a source notice shown with that language.
- `collection`, `imported`, `kind`, `termsConfirmed`, `source`,
  `source_sha256`, and `books_json` retain edition/provenance information.

`kind=verified` and `termsConfirmed=true` are both required before a database
can feed production wallpaper content. A candidate or fixture must remain
ineligible. A missing translation column, metadata flag, or translation row
fails closed and is not inferred from another language.

## Required provenance for a release import

1. Record the exact official source download URL and retrieval date.
2. Preserve the source's edition/version metadata and SHA-256 of each original
   downloaded file.
3. Join language editions only on a stable source-issued identifier. Never
   join by row order, approximate text matching, or guessed book/number pairs.
4. Keep Arabic, Urdu and English source text verbatim.
5. Preserve source-provided references and grades exactly. A grade must retain
   its grader/source when supplied; do not invent a grade or imply that all
   narrations are Sahih.
6. Mark a language enabled only after the actual column is populated and the
   source's republication conditions have been reviewed for that edition.
7. Keep `termsConfirmed=false` until the owner has personally read and accepted
   the applicable source terms. This project file does not make that decision.

## Official HadeethEnc source

The official HadeethEnc download page offers separate Arabic, Urdu and English
SQLite exports. Its published terms require unchanged content, explicit
publisher/source credit, version information retained in the document,
reporting translation notes to HadeethEnc, updating to the latest issued
version, and no inappropriate advertising alongside the content. See
`https://hadeethenc.com/en` and the terms displayed there. The exports are
separate language files; do not assume their schemas or IDs can be merged until
inspected and validated. No HadeethEnc corpus is bundled in this source ZIP.


## Staging the official HadeethEnc editions

`tools/fetch_hadeethenc_sources.py` can download the official Arabic, English
and Urdu SQLite ZIPs into `content-staging/hadeethenc/` after the operator has
read and accepted the terms shown at https://hadeethenc.com/en. The command
requires the explicit `--accept-terms` switch because the official download
page says downloading indicates acceptance. It preserves the original ZIPs,
extracts one SQLite file per language, records SHA-256 values and table/column
counts, and runs SQLite `integrity_check`. It intentionally does not merge
files or change `assets/hadith/hadith.json` / the production `hadith.db`.

Run from the Noor project root:

```bash
python3 tools/fetch_hadeethenc_sources.py --accept-terms
```

Inspect `content-staging/hadeethenc/source-inspection.json` before designing a
join. The editions must be joined only by a stable source-issued identifier.
The HadeethEnc encyclopedia is a translated Hadith encyclopedia and is not
interchangeable with the six complete canonical collections.


## Sahih al-Bukhari Arabic bundle

`tools/build_bukhari_db.py` builds `content-staging/hadith/hadith.db` from the `ara-bukhari` source edition. It preserves Arabic and original identifiers and refuses to overwrite an existing output. The app does not bundle or automatically install this candidate. An approved database must be installed separately; an existing installed database remains available to the Hadith reader and backup service. It remains a candidate until the owner reviews and confirms the source licence with `tools/confirm_bukhari_source.py --accept-unlicense`. See `docs/SAHIH_AL_BUKHARI_OFFLINE.md` for the exact workflow and language/metadata limitations.
