#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

REVIEW="assets/content/reviews/quranenc_urdu_saadi_ur.json"
if [[ ! -f "$REVIEW" ]]; then
  echo "No owner review record exists at $REVIEW."
  echo "Do not bundle or stage the Tafseer until its current source terms are reviewed."
  exit 1
fi

python3 - "$REVIEW" <<'PY'
import json
import sys
from pathlib import Path

path = Path(sys.argv[1])
try:
    review = json.loads(path.read_text(encoding="utf-8"))
except Exception as exc:
    raise SystemExit(f"Invalid owner review JSON: {exc}")

expected = {
    "format": "noor-owner-review",
    "v": 1,
    "category": "tafseer",
    "sourceId": "quranenc_urdu_saadi_ur",
}
for key, value in expected.items():
    if review.get(key) != value:
        raise SystemExit(f"Owner review mismatch: {key} must be {value!r}.")

flags = (
    "ownerPersonallyReviewed",
    "acceptTerms",
    "redistributionAllowed",
    "offlineStorageAllowed",
)
if not all(review.get(flag) is True for flag in flags):
    raise SystemExit("The owner review is incomplete; Tafseer staging must remain blocked.")

if not review.get("verifiedOn") or not review.get("licenceUrl", "").startswith("https://"):
    raise SystemExit("The owner review is missing its date or HTTPS source terms URL.")

print(f"Existing owner review found: {review['sourceName']}")
print(f"Recorded on: {review['verifiedOn']}")
print(f"Terms: {review['licenceUrl']}")
print("This helper does not create or change approvals.")
print("Re-check the official terms before every future release.")
PY
