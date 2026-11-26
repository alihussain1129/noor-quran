#!/usr/bin/env python3
"""Join a translation into Noor's Bukhari database by exact hadith number.

Nothing is guessed: a translation row is stored only when its source
hadithnumber equals an existing record id. Rows that do not match are counted
and left out. The owner must state the licence basis; the tool refuses
without it, and writes that text next to the translation for the app to show.

Example (Urdu, source in fawazahmed0/hadith-api format):
  python3 tools/import_bukhari_translation.py --lang ur \
      --source content-staging/urd-bukhari-source.json \
      --attribution "Translator name, publisher" \
      --licence-note "Where and why this may be redistributed" \
      --accept-licence
"""
from __future__ import annotations
import argparse, json, shutil, sqlite3
from datetime import datetime, timezone
from pathlib import Path

DEFAULT_DB = Path("content-staging/hadith/hadith.db")


def import_translation(db_path: Path, source: Path, lang: str, attribution: str,
                       licence_note: str, accepted: bool, min_match: float = 0.9) -> dict:
    if lang not in ("ur", "en"):
        raise SystemExit("--lang must be ur or en")
    if not accepted:
        raise SystemExit("Refusing: pass --accept-licence only after confirming you may ship this translation.")
    if not attribution.strip() or not licence_note.strip():
        raise SystemExit("Refusing: --attribution and --licence-note are required.")
    if not db_path.is_file() or not source.is_file():
        raise SystemExit("Database or source file not found.")
    data = json.loads(source.read_text(encoding="utf-8"))
    items = data.get("hadiths") if isinstance(data, dict) else None
    if not isinstance(items, list):
        raise SystemExit("Unrecognized source: expected an object with a 'hadiths' list.")
    translations: dict[str, str] = {}
    for it in items:
        if not isinstance(it, dict):
            continue
        num, text = it.get("hadithnumber"), it.get("text")
        if num is None or not isinstance(text, str) or not text.strip():
            continue
        translations[str(num).strip()] = text.strip()

    db = sqlite3.connect(db_path)
    try:
        ids = [r[0] for r in db.execute("SELECT id FROM hadith")]
        matched = [i for i in ids if i in translations]
        ratio = len(matched) / len(ids) if ids else 0
        if ratio < min_match:
            raise SystemExit(f"Refusing: only {len(matched)} of {len(ids)} records match ({ratio:.0%}); "
                             "the source does not look like the same edition numbering.")
        stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
        backup = db_path.with_name(f"{db_path.name}.{stamp}.bak")
        shutil.copy2(db_path, backup)
        db.isolation_level = None
        db.execute("BEGIN IMMEDIATE")
        try:
            db.executemany(f"UPDATE hadith SET {lang}=? WHERE id=?",
                           [(translations[i], i) for i in matched])
            up = "INSERT OR REPLACE INTO meta(key,value) VALUES(?,?)"
            db.execute(up, (f"{lang}_enabled", "true"))
            db.execute(up, (f"{lang}_attribution", attribution.strip()))
            db.execute(up, (f"{lang}_licence_note", licence_note.strip()))
            db.execute(up, (f"{lang}_imported_utc", datetime.now(timezone.utc).isoformat()))
            db.execute("COMMIT")
        except BaseException:
            db.execute("ROLLBACK"); raise
    finally:
        db.close()
    return {"records": len(ids), "matched": len(matched), "unmatched": len(ids) - len(matched), "backup": str(backup)}


def main() -> int:
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument("--db", type=Path, default=DEFAULT_DB)
    a.add_argument("--source", type=Path, required=True)
    a.add_argument("--lang", required=True)
    a.add_argument("--attribution", default="")
    a.add_argument("--licence-note", default="")
    a.add_argument("--accept-licence", action="store_true")
    n = a.parse_args()
    r = import_translation(n.db, n.source, n.lang, n.attribution, n.licence_note, n.accept_licence)
    print(f"Imported {r['matched']} of {r['records']} ({r['unmatched']} had no match). Backup: {r['backup']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
