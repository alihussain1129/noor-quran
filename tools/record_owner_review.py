#!/usr/bin/env python3
"""Create an owner-attested content licence review.

This tool does not determine whether a licence grants permission. The owner
must read the provider's actual terms and explicitly attest to each condition.
Existing review files are never overwritten unless --replace-existing is used;
replacement creates a timestamped backup first.
"""
from __future__ import annotations

import argparse
import json
import re
import shutil
from datetime import date, datetime
from pathlib import Path

OUT_DIR = Path("assets/content/reviews")
FORBIDDEN = ("your own words", "todo", "tbd", "placeholder", "pending review")


def write_review(
    source_id, source_name, licence_name, licence_url, attribution,
    update_policy, accepted, out_dir: Path = OUT_DIR, note="",
    owner_personally_reviewed=False, redistribution_allowed=False,
    offline_storage_allowed=False, replace_existing=False,
    category="tafseer",
):
    if category not in ("tafseer", "translation", "quran_audio", "quran_audio_timing"):
        raise SystemExit(
            "Refusing: --category must be tafseer, translation, "
            "quran_audio, or quran_audio_timing."
        )
    if not accepted or not owner_personally_reviewed:
        raise SystemExit(
            "Refusing: personally read the provider terms and explicitly "
            "confirm --accept-terms and --owner-personally-reviewed."
        )
    if not redistribution_allowed or not offline_storage_allowed:
        raise SystemExit(
            "Refusing approval: both redistribution and offline-storage "
            "permissions must be explicitly confirmed."
        )
    if not re.fullmatch(r"[a-z0-9_]{3,60}", source_id or ""):
        raise SystemExit("Refusing: invalid --source-id.")
    for name, value in (
        ("--licence-name", licence_name),
        ("--licence-url", licence_url),
        ("--attribution", attribution),
        ("--update-policy", update_policy),
    ):
        if not (value or "").strip():
            raise SystemExit(f"Refusing: {name} is required.")
    if not licence_url.strip().startswith("https://"):
        raise SystemExit("Refusing: --licence-url must use HTTPS.")
    from urllib.parse import urlparse
    host = urlparse(licence_url.strip()).hostname or ""
    if "." not in host or "..." in licence_url:
        raise SystemExit("Refusing: --licence-url is not a real address.")
    for name, value in (
        ("--licence-name", licence_name),
        ("--attribution", attribution),
        ("--update-policy", update_policy),
    ):
        if not re.search(r"[A-Za-z\u0600-\u06FF]{3,}", value):
            raise SystemExit(f"Refusing: {name} looks like a placeholder.")
    combined = " ".join(
        [licence_name, attribution, update_policy, note]
    ).lower()
    if any(term in combined for term in FORBIDDEN):
        raise SystemExit("Refusing: placeholder or pending wording detected.")

    out_dir.mkdir(parents=True, exist_ok=True)
    path = out_dir / f"{source_id}.json"
    if path.exists():
        if not replace_existing:
            raise SystemExit(
                f"Refusing to overwrite {path}; pass --replace-existing "
                "to create a timestamped backup first."
            )
        stamp = datetime.now().strftime("%Y%m%d-%H%M%S-%f")
        backup = path.with_name(path.name + f".backup-{stamp}")
        shutil.copy2(path, backup)

    payload = {
        "format": "noor-owner-review",
        "v": 1,
        "category": category,
        "sourceId": source_id,
        "sourceName": (source_name or source_id).strip(),
        "licenceName": licence_name.strip(),
        "licenceUrl": licence_url.strip(),
        "attribution": attribution.strip(),
        "updatePolicy": update_policy.strip(),
        "ownerPersonallyReviewed": True,
        "acceptTerms": True,
        "redistributionAllowed": True,
        "offlineStorageAllowed": True,
        "verifiedOn": date.today().isoformat(),
        "note": note.strip() or "Personally reviewed and attested by the project owner.",
    }
    path.write_text(
        json.dumps(payload, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    return path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for key in (
        "source-id", "source-name", "licence-name", "licence-url",
        "attribution", "update-policy", "note",
    ):
        parser.add_argument(f"--{key}", default="")
    parser.add_argument("--accept-terms", action="store_true")
    parser.add_argument("--owner-personally-reviewed", action="store_true")
    parser.add_argument("--redistribution-allowed", action="store_true")
    parser.add_argument("--offline-storage-allowed", action="store_true")
    parser.add_argument("--replace-existing", action="store_true")
    parser.add_argument("--category", default="tafseer",
                        choices=["tafseer", "translation", "quran_audio", "quran_audio_timing"])
    args = parser.parse_args()
    result = write_review(
        args.source_id, args.source_name, args.licence_name, args.licence_url,
        args.attribution, args.update_policy, args.accept_terms,
        note=args.note,
        owner_personally_reviewed=args.owner_personally_reviewed,
        redistribution_allowed=args.redistribution_allowed,
        offline_storage_allowed=args.offline_storage_allowed,
        replace_existing=args.replace_existing,
        category=args.category,
    )
    print(f"Wrote owner-attested review: {result}")


if __name__ == "__main__":
    main()
