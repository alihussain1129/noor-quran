#!/usr/bin/env python3
"""Owner confirmation for the Arabic Sahih al-Bukhari Unlicense source.

Safe to re-run. Before changing anything it copies the database to a
timestamped backup next to it. All changes run in one transaction and are
checked afterwards; on any failure nothing is changed.
"""
from __future__ import annotations
import argparse
import hashlib
import shutil
import sqlite3
from datetime import datetime, timezone
from pathlib import Path

DEFAULT_DB = Path("content-staging/hadith/hadith.db")
CANDIDATE_LICENCE = "The Unlicense (public-domain dedication); owner review required"
CONFIRMED_LICENCE = "The Unlicense (public-domain dedication); accepted by the app owner"
CONFIRMED_NOTE = "Arabic edition attributed to fawazahmed0/hadith-api; released under The Unlicense"
STALE_NOTE_MARKER = "review The Unlicense before confirmation"
ACCEPTANCE_TEXT = "The Unlicense reviewed and accepted by the app owner"


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def _validate(db: sqlite3.Connection) -> tuple[dict, int]:
    check = db.execute("PRAGMA integrity_check").fetchone()[0]
    if check != "ok":
        raise SystemExit(f"SQLite integrity_check failed: {check}")
    try:
        meta = dict(db.execute("SELECT key,value FROM meta"))
    except sqlite3.DatabaseError as e:
        raise SystemExit(f"Refusing: cannot read meta table ({e})")
    if meta.get("collection") != "Sahih al-Bukhari":
        raise SystemExit("Refusing: database is not identified as Sahih al-Bukhari")
    if meta.get("sourceRepo") != "fawazahmed0/hadith-api" or meta.get("sourceFile") != "ara-bukhari":
        raise SystemExit("Refusing: unrecognized source repository or edition")
    digest = meta.get("source_sha256", "")
    if len(digest) != 64 or any(ch not in "0123456789abcdef" for ch in digest.lower()):
        raise SystemExit("Refusing: source SHA-256 metadata is missing or malformed")
    if meta.get("licence") not in (CANDIDATE_LICENCE, CONFIRMED_LICENCE):
        raise SystemExit("Refusing: expected Unlicense metadata is missing")
    count = db.execute("SELECT COUNT(*) FROM hadith").fetchone()[0]
    if count < 6000:
        raise SystemExit(f"Refusing: unexpectedly small corpus ({count} rows)")
    return meta, count


def _is_final(meta: dict) -> bool:
    return (
        meta.get("termsConfirmed") == "true"
        and meta.get("kind") == "verified"
        and meta.get("licence") == CONFIRMED_LICENCE
        and STALE_NOTE_MARKER not in meta.get("licenceNote", "")
        and bool(meta.get("ownerLicenceAcceptance"))
    )


def confirm(path: Path, accepted: bool) -> int:
    if not accepted:
        raise SystemExit("Refusing: pass --accept-unlicense only after reading the source licence.")
    if not path.is_file():
        raise SystemExit(f"Database not found: {path}")

    # Read-only validation first, so a bad file is never touched or copied.
    ro = sqlite3.connect(f"file:{path.resolve().as_posix()}?mode=ro", uri=True)
    try:
        meta, count = _validate(ro)
    finally:
        ro.close()

    if _is_final(meta):
        print(f"Already confirmed: {count} Sahih al-Bukhari Arabic records. No changes made.")
        return count

    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    backup = path.with_name(f"{path.name}.{stamp}.bak")
    shutil.copy2(path, backup)
    before_hash = sha256_file(path)

    db = sqlite3.connect(path)
    try:
        db.isolation_level = None  # explicit transaction control
        db.execute("BEGIN IMMEDIATE")
        try:
            upsert = "INSERT OR REPLACE INTO meta(key,value) VALUES(?,?)"
            db.execute(upsert, ("termsConfirmed", "true"))
            db.execute(upsert, ("kind", "verified"))
            db.execute(upsert, ("licence", CONFIRMED_LICENCE))
            note = meta.get("licenceNote", "")
            if STALE_NOTE_MARKER in note or not note:
                db.execute(upsert, ("licenceNote", CONFIRMED_NOTE))
            # Keep an earlier acceptance record untouched; write one only if missing.
            if not meta.get("ownerLicenceAcceptance"):
                db.execute(upsert, ("ownerLicenceAcceptance", ACCEPTANCE_TEXT))
            if not meta.get("ownerLicenceAcceptedUtc"):
                db.execute(
                    upsert,
                    ("ownerLicenceAcceptedUtc", datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M:%S")),
                )
            db.execute("COMMIT")
        except BaseException:
            db.execute("ROLLBACK")
            raise
    finally:
        db.close()

    # Verify the result from a fresh connection.
    ro = sqlite3.connect(f"file:{path.resolve().as_posix()}?mode=ro", uri=True)
    try:
        new_meta, new_count = _validate(ro)
    finally:
        ro.close()
    if not _is_final(new_meta) or new_count != count:
        shutil.copy2(backup, path)
        raise SystemExit("Verification failed; the original database was restored from backup.")

    print(f"Confirmed: {count} Arabic records. Urdu and English remain disabled until licensed translations are imported.")
    print(f"Backup of the previous file: {backup}")
    print(f"Hash before: {before_hash}")
    print(f"Hash now:    {sha256_file(path)}  (record this value)")
    return count


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--db", type=Path, default=DEFAULT_DB)
    parser.add_argument("--accept-unlicense", action="store_true")
    args = parser.parse_args()
    confirm(args.db, args.accept_unlicense)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
