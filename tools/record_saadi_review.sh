#!/usr/bin/env bash
set -euo pipefail
cd "$HOME/Projects/noor"

cat <<'NOTICE'
Sa'di Tafseer is currently pending rights review.

This helper will not approve the source or generate a licence review.
First read the current official provider terms and establish that they
permit both redistribution and offline storage in this app.

Only after that review should you use tools/record_owner_review.py with:
  --accept-terms
  --owner-personally-reviewed
  --redistribution-allowed
  --offline-storage-allowed

Do not use those flags unless each statement is true.
NOTICE
