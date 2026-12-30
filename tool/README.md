# Project-level tools

This directory contains repository-level validation, release checks, and generators for Quran metadata. These tools are not part of the Flutter app at runtime.

## Contents

| File | Purpose |
|---|---|
| `gen_quran_structure.py` | Validates `data/quran-data.xml` and generates the Quran juz/page start-position source file. |
| `gen_surah_meta.py` | Validates the same source and generates the Surah metadata source file. |
| `validate_tafseer_pack.dart` | Read-only validation of a supplied Tafseer pack JSON file. It does not approve its licence. |
| `pre_push.sh` | Checks tracked secrets/backups, runs Dart analysis, Flutter tests, and offline content-tool tests. It does not stage, commit, or push changes. |
| `check_release_assets.sh` | Blocks a release while unreviewed plain-text translation files remain in the bundled translations directory. |
| `release_check.sh` | Runs the release asset guard, Dart analysis, Flutter tests, and offline content-tool tests, then reports whether the release checks passed. |
| `release_build_check.sh` | Performs a local Android release build and checks the APK contents/signature. Its `--local` mode is debug-signed and must never be distributed. |

## Quran metadata generators

The two Python generators read `tool/data/quran-data.xml`. They validate the expected structure before writing generated Dart source. If validation fails, they stop without writing output.

Run them from the repository root:

```bash
python3 tool/gen_quran_structure.py
python3 tool/gen_surah_meta.py
```

Treat the XML as source data: preserve its provenance and checksum, and review source terms before replacing it. After regeneration, inspect the diff and run analysis and tests.

## Validation commands

From the repository root:

```bash
tool/pre_push.sh
tool/release_check.sh
dart run tool/validate_tafseer_pack.dart path/to/pack.json
```

The release asset check is intentionally conservative. A translation file being present locally does not establish permission to bundle or redistribute it.

## Signing and distributable builds

Never commit `android/key.properties`, keystores, passwords, or signing credentials. Keep signing material outside the repository or in the protected GitHub Actions secrets used by the release workflow.

`tool/release_build_check.sh --local` is for a local debug-signed test build only. It is not a distributable release. The distributable ARM64 APK is built and signature-verified by `.github/workflows/flutter-ci.yml` using protected signing secrets.

## Boundaries

- Use `tool/` for project-level checks and source-metadata generators.
- Use `tools/` for content preparation, import, source-review, and staging workflows.
- Use `scripts/` for the retained project shell workflows documented in [scripts/README.md](../scripts/README.md).
- Do not put application runtime code or bundled content in this directory.
- Keep checks non-destructive; inspect any proposed generated-file changes before accepting them.
