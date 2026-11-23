# Noor tafseer pack format (v1)

A tafseer pack is one JSON file. Noor never bundles tafseer text. A pack is
only ever installed from a file the owner obtained legally, and only after the
owner has recorded that source's licence in the content registry.

A pack file cannot clear itself. Licence status is never read from the file.

```json
{
  "format": "noor-tafseer-pack",
  "v": 1,
  "id": "short_pack_id",
  "title": "Title of the work",
  "author": "Author",
  "language": "ur",
  "textFormat": "plain",
  "sourceId": "short_source_id",
  "sourceName": "Where the text came from",
  "publisher": "optional",
  "edition": "optional",
  "sourceUrl": "optional",
  "attribution": "optional, exactly as the rights holder requires",
  "entries": [
    { "surah": 1, "ayahStart": 1, "ayahEnd": 7, "body": "text, kept exactly" }
  ]
}
```

Rules checked by `parseTafseerPack`:

- `id` and `sourceId`: 3 to 60 characters, a-z, 0-9 and underscore only.
- `textFormat`: `plain`, `markdown` or `html`.
- Every entry needs whole numbers for `surah`, `ayahStart`, `ayahEnd`, and a
  non-empty `body`. The ayah range must exist in that surah.
- Ranges in one surah must not overlap. A pack may cover only part of the Quran.
- Text is stored exactly as given. Nothing is trimmed, cleaned or corrected.

Check a file without touching the app:

    dart run tool/validate_tafseer_pack.dart path/to/pack.json

Status: the database installer and the packs screen are not built yet. No pack
is bundled. The catalogue is empty on purpose.
