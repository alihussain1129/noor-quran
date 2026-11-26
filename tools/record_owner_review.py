#!/usr/bin/env python3
"""Record YOUR licence review for a tafseer source, so Noor may bundle it.

Run this only after you have read the provider's terms yourself. It writes
assets/content/reviews/<source-id>.json, which the app reads at first run.
Without that file, a bundled tafseer pack is skipped (not installed).

Example (use the exact source id inside your pack file):
  python3 tools/record_owner_review.py \
    --source-id quranenc_urdu_saadi \
    --source-name "QuranEnc - Urdu Tafsir al-Sa'di" \
    --licence-name "QuranEnc conditional republication terms" \
    --licence-url https://quranenc.com/ \
    --attribution "Exactly the attribution the rights holder requires" \
    --update-policy "Keep content unchanged; keep current with the latest edition" \
    --accept-terms
"""
from __future__ import annotations
import argparse, json, re
from datetime import date
from pathlib import Path

OUT_DIR = Path("assets/content/reviews")


def write_review(source_id, source_name, licence_name, licence_url, attribution,
                 update_policy, accepted, out_dir: Path = OUT_DIR, note=""):
    if not accepted:
        raise SystemExit("Refusing: pass --accept-terms only after you have read the provider's terms.")
    if not re.fullmatch(r"[a-z0-9_]{3,60}", source_id or ""):
        raise SystemExit("Refusing: --source-id must be 3-60 chars of a-z, 0-9, underscore.")
    for name, value in (("--licence-name", licence_name), ("--attribution", attribution)):
        if not (value or "").strip():
            raise SystemExit(f"Refusing: {name} is required.")
    out_dir.mkdir(parents=True, exist_ok=True)
    path = out_dir / f"{source_id}.json"
    path.write_text(json.dumps({
        "format": "noor-owner-review", "v": 1, "category": "tafseer",
        "sourceId": source_id, "sourceName": source_name.strip() or source_id,
        "licenceName": licence_name.strip(), "licenceUrl": licence_url.strip(),
        "attribution": attribution.strip(), "updatePolicy": update_policy.strip(),
        "redistributionAllowed": True, "offlineStorageAllowed": True,
        "verifiedOn": date.today().isoformat(),
        "note": note.strip() or "Reviewed and accepted by the project owner.",
    }, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return path


def main() -> int:
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    for k in ("source-id", "source-name", "licence-name", "licence-url", "attribution", "update-policy", "note"):
        a.add_argument(f"--{k}", default="")
    a.add_argument("--accept-terms", action="store_true")
    n = a.parse_args()
    p = write_review(n.source_id, n.source_name, n.licence_name, n.licence_url,
                     n.attribution, n.update_policy, n.accept_terms, note=n.note)
    print(f"Wrote {p}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
