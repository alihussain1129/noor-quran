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

## Installing a pack on the phone

1. Check the file first: `dart run tool/validate_tafseer_pack.dart pack.json`.
2. Copy it to the app's import folder:

       adb shell mkdir -p /sdcard/Android/data/com.noor.noor/files/tafseer_import
       adb push pack.json /sdcard/Android/data/com.noor.noor/files/tafseer_import/

3. Open More, Tafseer packs, and tap "Install from import folder".

The installer (`TafseerPackInstaller`) refuses unless the registry shows the
pack's source with a verified licence and both redistribution and offline
storage allowed. Debug builds may install uncleared packs for personal testing
only. Release builds never do. A pack can only use a source that is a tafseer
source, so it cannot borrow another source's clearance.

You record a licence decision in `lib/core/content/registry_reviews.dart`, the
same way the Tanzil review was recorded. The app never marks a source verified
by itself.

Status: no pack is bundled. The Android/data import path has not been checked
on a phone yet.

