#!/usr/bin/env python3
"""Safely stage a reviewed prebuilt Tafseer database into APK assets.

The owner review is read-only. No approval flags are changed here.
"""
import hashlib
import json
import shutil
import sys
from datetime import date
from pathlib import Path

SOURCE_ID = "quranenc_urdu_saadi_ur"
REVIEW = Path(f"assets/content/reviews/{SOURCE_ID}.json")
BUILD = Path("build/tafseer_prebuilt")
SOURCE_JSON = Path("tools/content_sources/tafseer/quranenc_urdu_saadi.json")
OUT = Path("assets/prebuilt_tafseer")
NAME = f"{SOURCE_ID}.db"
FLAGS = (
    "ownerPersonallyReviewed",
    "acceptTerms",
    "redistributionAllowed",
    "offlineStorageAllowed",
)
EXPECTED_LICENCE_URL = "https://quranenc.com/en/home/api/terms"


def cleared():
    try:
        review = json.loads(REVIEW.read_text(encoding="utf-8"))
        if not isinstance(review, dict):
            return False
        if review.get("format") != "noor-owner-review" or review.get("v") != 1:
            return False
        if review.get("category") != "tafseer":
            return False
        if review.get("sourceId") != SOURCE_ID:
            return False
        if review.get("licenceUrl") != EXPECTED_LICENCE_URL:
            return False
        if not isinstance(review.get("licenceName"), str):
            return False
        if not review["licenceName"].strip() or "pending" in review["licenceName"].lower():
            return False
        if not isinstance(review.get("attribution"), str) or not review["attribution"].strip():
            return False
        if not isinstance(review.get("updatePolicy"), str) or not review["updatePolicy"].strip():
            return False
        if not all(review.get(flag) is True for flag in FLAGS):
            return False
        verified_on = review.get("verifiedOn")
        if not isinstance(verified_on, str):
            return False
        date.fromisoformat(verified_on)
        return True
    except (OSError, ValueError, TypeError, json.JSONDecodeError):
        return False


def main():
    if not cleared():
        print(
            "Refusing: the exact QuranEnc Tafseer owner review is missing, "
            "incomplete, or does not match this source. Nothing was copied."
        )
        return 1

    db_path = BUILD / NAME
    manifest_path = BUILD / (NAME + ".manifest.json")

    if not db_path.is_file() or not manifest_path.is_file():
        print("Refusing: database or manifest is missing.")
        return 1

    try:
        manifest = json.loads(
            manifest_path.read_text(encoding="utf-8")
        )
        digest = hashlib.sha256(db_path.read_bytes()).hexdigest()

        if not SOURCE_JSON.is_file():
            print("Refusing: the reviewed source JSON is missing.")
            return 1
        source_digest = hashlib.sha256(SOURCE_JSON.read_bytes()).hexdigest()

        checks = {
            "packId": SOURCE_ID,
            "sourceId": SOURCE_ID,
            "schemaVersion": 1,
            "sourceFileSha256": source_digest,
            "dbSha256": digest,
            "dbBytes": db_path.stat().st_size,
            "integrityCheck": "ok",
            "blockCount": 7150,
            "uncoveredAyahCount": 0,
        }

        for key, expected in checks.items():
            if manifest.get(key) != expected:
                print(
                    f"Refusing: manifest {key} mismatch. "
                    f"Expected {expected!r}, got "
                    f"{manifest.get(key)!r}"
                )
                return 1

        if type(manifest.get("emptyTextBlocks")) is not int:
            print("Refusing: invalid emptyTextBlocks count.")
            return 1
        if not 0 <= manifest["emptyTextBlocks"] <= manifest["blockCount"]:
            print("Refusing: emptyTextBlocks count is outside the pack.")
            return 1

        if type(manifest.get("blockCount")) is not int:
            print("Refusing: invalid blockCount.")
            return 1

        if manifest["blockCount"] <= 0:
            print("Refusing: empty Tafseer database.")
            return 1

    except Exception as error:
        print(f"Refusing: database/manifest verification failed: {error}")
        return 1

    OUT.mkdir(parents=True, exist_ok=True)

    for source in (db_path, manifest_path):
        destination = OUT / source.name
        shutil.copy2(source, destination)
        if destination.stat().st_size != source.stat().st_size:
            print(f"Refusing: copied file size mismatch: {destination}")
            return 1
        print(f"Copied {destination} ({destination.stat().st_size} bytes)")

    print("Database and manifest verification passed.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
