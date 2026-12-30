# Content and maintenance tools

This directory contains content preparation, validation, import, and staging utilities. It is not part of the Flutter application's runtime source.

## Current content workflows

| Tool | Responsibility |
|---|---|
| `build_prebuilt_tafseer.dart` | Builds the verified offline Urdu Tafseer database used by the CI staging workflow. |
| `stage_prebuilt_asset.py` | Validates/stages the generated prebuilt Tafseer asset for build and test workflows. |
| `build_bukhari_db.py` | Builds the local Sahih al-Bukhari Arabic database candidate. |
| `import_bukhari_translation.py` | Imports a separately sourced Bukhari translation when its source and mapping have been reviewed. |
| `confirm_bukhari_source.py` | Validates the explicit source-review confirmation for the Bukhari content workflow. |
| `fetch_hadeethenc_sources.py` | Retrieves the selected HadeethEnc source datasets for review/staging. |
| `fetch_quranenc_tafseer.py` | Retrieves QuranEnc Tafseer source material for preparation. |
| `build_quranenc_assets.py` | Builds app-ready assets from the selected QuranEnc material. |
| `record_owner_review.py` | Writes an owner-attested source review only after the owner has personally checked the actual terms and explicitly confirms the required permissions. |
| `record_saadi_review.sh` | Displays the pending Sa'di source-review requirements; it does not approve the source. |

The matching `test_*.py` files exercise the content builders, importers, review helpers, and staging utilities. They use synthetic fixtures and temporary directories; they do not fetch live sources or modify bundled content. Run the complete offline tool suite from the repository root:

```bash
python3 -m unittest discover -s tools -p 'test_*.py' -v
```

Run the relevant tests when changing a tool. CI runs this suite alongside gateway syntax validation, offline Tafseer staging, Dart analysis, Android Kotlin compilation, and Flutter tests.

## Retained historical patch helpers

- `apply_fix5.py` and `apply_fix7.py` are one-time text-anchor patchers from earlier UI work. They create backups, but their assumptions are tied to the source state at the time they were written. In particular, the English-translation setting added by fix7 already exists in the current source. Do not rerun either patcher without reviewing every anchor and the resulting diff.
- `apply_noor_update.sh` copies a fixed list of files into a separate Noor checkout and backs up existing target files first. It is not a general synchronizer; review its complete file list and compare source/target versions before using it.

These helpers are retained for provenance, not recommended as routine development commands. No tool in this directory should be treated as permission to redistribute third-party content.

## Source material

- `content_sources/` contains input/source material used by content preparation workflows. It is not runtime application code.
- Large Quran, Hadith, and Tafseer files may be required source material. Do not delete or regenerate them merely because of their size.
- Preserve provenance, attribution, exact edition/version, checksums, and licence status alongside imported content.

## Rules for future tools

1. Default to non-destructive validation or dry-run behavior.
2. Require explicit input/output paths and explain whether a tool changes files.
3. Never overwrite an existing content database without a verified backup and an atomic replacement plan.
4. Do not convert a download into a licence approval; source rights require separate human review.
5. Keep tests beside each content transformation and use deterministic fixtures.
