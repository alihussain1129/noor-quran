#!/usr/bin/env python3
"""Safely stage a reviewed prebuilt Tafseer database into APK assets.

The owner review is read-only. No approval flags are changed here.
"""
import hashlib
import json
import shutil
import sys
from pathlib import Path

SOURCE_ID = "quranenc_urdu_saadi_ur"
REVIEW = Path(f"assets/content/reviews/{SOURCE_ID}.json")
BUILD = Path("build/tafseer_prebuilt")
OUT = Path("assets/prebuilt_tafseer")
NAME = f"{SOURCE_ID}.db"
FLAGS = (
    "ownerPersonallyReviewed",
    "acceptTerms",
    "redistributionAllowed",
    "offlineStorageAllowed",
)


def cleared():
    try:
        review = json.loads(REVIEW.read_text(encoding="utf-8"))
    except Exception:
        return False

    return (
        isinstance(review, dict)
        and all(review.get(flag) is True for flag in FLAGS)
        and bool(review.get("verifiedOn"))
        and "pending" not in str(
            review.get("licenceName", "")
        ).lower()
    )


def main():
    if not cleared():
        print(
            "Refusing: owner licence review is incomplete. "
            "Nothing was copied."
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

        checks = {
            "packId": SOURCE_ID,
            "sourceId": SOURCE_ID,
            "schemaVersion": 1,
            "dbSha256": digest,
            "dbBytes": db_path.stat().st_size,
            "integrityCheck": "ok",
        }

        for key, expected in checks.items():
            if manifest.get(key) != expected:
                print(
                    f"Refusing: manifest {key} mismatch. "
                    f"Expected {expected!r}, got "
                    f"{manifest.get(key)!r}"
                )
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
