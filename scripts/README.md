# Project scripts

This directory contains one reusable read-only check and several retained scripts from earlier development milestones.

## Reusable check

- `check_font_coverage.py` — reports characters in the bundled Uthmani Quran text that are missing from the selected font. It reads the supplied files and does not modify the repository. It requires Python's `fontTools` package; optional arguments select the text and font paths.

## Historical workflows — review before any use

These scripts are preserved as development history. They are not the current release or CI workflow.

| Script | Purpose and limitation |
|---|---|
| `fetch_tanzil.sh` | Earlier Tanzil text download/format check. It assumes the old `~/Projects/noor` workspace and may remove a failed partial download. Recheck the current provider terms and output path before use. |
| `confirm_tanzil.sh` | Earlier owner-review helper. It writes `lib/core/content/registry_reviews.dart` and then invokes `ship.sh full`; do not run without reviewing the exact terms and generated change. |
| `finish_m2.sh` | One-time M2 milestone workflow tied to old source assumptions and `~/Projects/noor`. It formats files, runs checks, stages all changes with `git add -A`, commits, builds, and may install to a connected device. |
| `ship.sh` | Earlier personal ship workflow tied to `~/Projects/noor`. Its full mode stages all changes, commits, builds an APK, and attempts an ADB install. Do not use as a general project command. |

The historical scripts are not invoked by GitHub Actions. Use the commands in the root README and the current `.github/workflows/flutter-ci.yml` workflow for routine verification.

## Rules for future scripts

1. Resolve the repository root from the script location; never assume a developer-specific home directory.
2. Make the default mode read-only or a dry run.
3. Do not stage, commit, push, install, overwrite, or delete files implicitly.
4. Write generated output to an explicit, ignored location and validate it before replacing anything.
5. Keep source/licence review steps explicit; a script must never claim that downloading content proves redistribution permission.
