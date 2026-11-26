# Noor — Sahih al-Bukhari offline library

## Agreed reading experience

The Hadith tab is a library/reader, not an installer or wallpaper-only source:

1. Hadith home with collection identity, installed record/book counts, search, continue-reading/bookmarks and the collection's books.
2. Book list with source-issued book names and numbers; chapter names appear only when supplied by the selected edition.
3. Arabic-first reader, right-to-left, preserving the source text and its tashkeel exactly.
4. Urdu/English translations beneath the Arabic only when a separately licensed edition is actually installed and joined by a stable source identifier.
5. Reference panel with collection, source Hadith number, book/in-book number, chapter, narrator, grade and source link where the data source supplies them.
6. Arabic/Urdu search, bookmarks and daily Hadith. Counts are derived from the installed database.

## Current Bukhari data path

`tools/build_bukhari_db.py` downloads the `ara-bukhari` edition from
`fawazahmed0/hadith-api` and creates `content-staging/hadith/hadith.db`. The builder:

- preserves source `hadithnumber` as the displayed ID;
- preserves Arabic text verbatim, including all diacritics;
- stores book and in-book numbering only when the source `reference` contains them;
- stores source book names from the source's own `metadata.sections`;
- creates an Arabic search index without altering the displayed text;
- carries source URL, retrieval time, SHA-256 and edition attribution;
- never fabricates Urdu, English, narrator, chapter titles or external references;
- refuses to overwrite an existing output database;
- writes `kind=candidate` and `termsConfirmed=false` by default.

The source API's published licensing page states that the Arabic records it serves
are identical to the fawazahmed0/hadith-api dataset and that dataset is released
under The Unlicense. The same page says its English translations are copyrighted
and are not included. Noor uses the Arabic source edition directly and does not
copy the API site's proprietary metadata. See:

- https://sahih-al-bukhari.com/api/
- https://github.com/fawazahmed0/hadith-api

Owner confirmation is deliberately separate. After personally reviewing the
Unlicense, run:

```bash
python3 tools/confirm_bukhari_source.py --accept-unlicense
```

The confirmation script validates the database, source identity and minimum
corpus size before setting `termsConfirmed=true` and `kind=verified`. Do not run
this command unless the owner has reviewed and accepted the source terms.

## First-run offline installation

`lib/features/hadith/data/hadith_installer.dart` installs `assets/hadith/hadith.db`
into the app's database folder on first open, only if no `hadith.db` exists. It
writes a temp file, checks it (integrity, owner-confirmed, at least 6000 rows),
then renames it into place. A candidate or damaged file is rejected, and an
existing database is never replaced.

Before building the app:

```bash
python3 tools/build_bukhari_db.py
python3 tools/confirm_bukhari_source.py --accept-unlicense
cp content-staging/hadith/hadith.db assets/hadith/hadith.db
```

The confirm script backs up the database first and is safe to re-run.

## Important coverage and rights limits

- The source edition currently supplies Arabic text and book/in-book references.
  It does not supply a separate narrator field or per-record chapter title in
  the bulk JSON. Noor leaves those fields empty rather than parsing or guessing
  them. The reader displays them when a future source edition supplies them.
- The collection classification is shown as “Sahih by inclusion in
  Sahih al-Bukhari”; this is not represented as an independent grader's
  assessment. A source-specific grading observation is displayed only when
  present in the record.
- No Urdu or English translation is bundled by this importer. The API's English
  translation is explicitly excluded as copyrighted. Urdu must come from a
  separately rights-cleared edition, with translator/publisher credit, and be
  joined by the exact stable source-issued identifier. HadeethEnc's Urdu
  encyclopedia export is not a complete Sahih al-Bukhari translation and must
  not be relabelled as one.
- The existing reader keeps Urdu and English controls disabled until the
  database contains those translation columns and the matching metadata flags.
- This is an offline Arabic Bukhari release, not a claim that every desired
  language edition is complete.

## Validation

Run the offline builder tests:

```bash
python3 tools/test_build_bukhari_db.py
```

The tests use synthetic fixture strings only; they do not ship as Hadith content.
