#!/usr/bin/env bash
# Apply only the files changed by this Noor source update.
# Usage: bash apply_noor_update.sh /absolute/path/to/Projects/noor
set -euo pipefail

SOURCE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
TARGET_DIR="${1:-}"
if [[ -z "$TARGET_DIR" ]]; then
  echo "Usage: bash apply_noor_update.sh /absolute/path/to/Projects/noor" >&2
  exit 2
fi
if [[ ! -d "$TARGET_DIR" || ! -f "$TARGET_DIR/pubspec.yaml" ]]; then
  echo "Target must be an existing Noor project containing pubspec.yaml." >&2
  exit 2
fi
if ! grep -Eq '^name:[[:space:]]*noor[[:space:]]*$' "$TARGET_DIR/pubspec.yaml"; then
  echo "Target pubspec.yaml is not the Noor application; refusing to continue." >&2
  exit 2
fi
TARGET_DIR="$(cd -- "$TARGET_DIR" && pwd -P)"

PATCH_FILES=(
  ".gitignore"
  "lib/app/router.dart"
  "lib/features/home/presentation/home_screen.dart"
  "lib/features/more/presentation/more_screen.dart"
  "lib/features/more/presentation/global_search_screen.dart"
  "lib/features/hadith/data/hadith_store.dart"
  "lib/features/hadith/data/hadith_providers.dart"
  "lib/features/hadith/presentation/hadith_list_screen.dart"
  "lib/features/hadith/presentation/hadith_reader_screen.dart"
  "test/features/hadith_store_test.dart"
  "assets/hadith/README.txt"
  "tools/build_bukhari_db.py"
  "tools/confirm_bukhari_source.py"
  "tools/test_build_bukhari_db.py"
  "docs/SAHIH_AL_BUKHARI_OFFLINE.md"
  "tools/fetch_hadeethenc_sources.py"
  "tools/test_fetch_hadeethenc_sources.py"
  "tools/fetch_quranenc_tafseer.py"
  "tools/test_fetch_quranenc_tafseer.py"
  "tools/apply_noor_update.sh"
  "docs/CONTENT_IMPLEMENTATION_STATUS_20261125.md"
  "docs/CONTENT_INTEGRATION.md"
  "docs/CONTENT_SOURCES.md"
  "docs/CONTENT_LICENSES.md"
  "docs/CONTENT_VALIDATION_REPORT.md"
  "docs/NOOR_COMPLETION_AUDIT.md"
  "docs/HADITH_DATABASE_FORMAT.md"
  "docs/IMPLEMENTATION_REPORT_20261125.md"
  "docs/APPLYING_LATEST_SOURCE.md"
)

for rel in "${PATCH_FILES[@]}"; do
  if [[ ! -f "$SOURCE_DIR/$rel" ]]; then
    echo "Update archive is incomplete; missing: $rel" >&2
    exit 3
  fi
done

STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_ROOT="${HOME}/noor-backups/noor-before-bukhari-update-${STAMP}"
mkdir -p "$BACKUP_ROOT"

for rel in "${PATCH_FILES[@]}"; do
  if [[ -f "$TARGET_DIR/$rel" ]]; then
    mkdir -p "$BACKUP_ROOT/$(dirname -- "$rel")"
    cp -a -- "$TARGET_DIR/$rel" "$BACKUP_ROOT/$rel"
  fi
done

for rel in "${PATCH_FILES[@]}"; do
  if [[ "$SOURCE_DIR" == "$TARGET_DIR" ]]; then
    continue
  fi
  mkdir -p "$TARGET_DIR/$(dirname -- "$rel")"
  cp -a -- "$SOURCE_DIR/$rel" "$TARGET_DIR/$rel"
done

printf '\nNoor source update applied.\n'
printf 'Backup: %s\n' "$BACKUP_ROOT"
printf 'Updated files: %s\n' "${#PATCH_FILES[@]}"
printf 'No database, build directory, signing key, or user content was deleted.\n'
