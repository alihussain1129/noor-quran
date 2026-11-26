#!/usr/bin/env python3
"""Build Noor's offline Sahih al-Bukhari Arabic database.

The source Arabic edition is the ara-bukhari edition of fawazahmed0/hadith-api.
The output remains a candidate (termsConfirmed=false) until the owner reviews
and accepts the source licence with confirm_bukhari_source.py.

No Urdu/English translation is synthesized or joined by row order. Optional
chapter/narrator fields are imported only when present in the source record.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import sqlite3
import tempfile
import urllib.request
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

SOURCE_URL = (
    "https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@1/editions/ara-bukhari"
)
DEFAULT_OUTPUT = Path("content-staging/hadith/hadith.db")
STRIP = [
    (0x064B, 0x065F), (0x0670, 0x0670), (0x0640, 0x0640),
    (0x06D6, 0x06ED), (0x200B, 0x200F), (0x202A, 0x202E),
    (0x2066, 0x2069), (0xFEFF, 0xFEFF),
]
FOLD = {0x0623: 0x0627, 0x0625: 0x0627, 0x0622: 0x0627,
        0x0671: 0x0627, 0x0649: 0x064A}


def normalize_arabic(text: str) -> str:
    out: list[str] = []
    for char in text:
        code = ord(char)
        if any(start <= code <= end for start, end in STRIP):
            continue
        out.append(chr(FOLD.get(code, code)))
    return " ".join("".join(out).split())


def _optional_int(value: Any) -> int | None:
    if value is None or value == "":
        return None
    try:
        return int(value)
    except (TypeError, ValueError):
        return None


def build_database(raw: bytes, source_url: str, output: Path) -> dict[str, Any]:
    if output.exists():
        raise FileExistsError(f"STOP: {output} already exists; it will not be overwritten")
    data = json.loads(raw)
    if not isinstance(data, dict) or not isinstance(data.get("hadiths"), list):
        raise ValueError("Source JSON does not contain a hadiths array")
    items = data["hadiths"]
    if not items:
        raise ValueError("Source contains no hadith records")

    output.parent.mkdir(parents=True, exist_ok=True)
    fd, temp_name = tempfile.mkstemp(prefix=f".{output.name}.", suffix=".tmp", dir=output.parent)
    os.close(fd)
    temp = Path(temp_name)
    inserted = 0
    skipped_empty = 0
    seen: set[str] = set()
    db: sqlite3.Connection | None = None
    try:
        db = sqlite3.connect(temp)
        db.execute("PRAGMA journal_mode=DELETE")
        db.execute("""CREATE TABLE hadith (
            id TEXT PRIMARY KEY,
            sort REAL NOT NULL,
            book INTEGER,
            hno INTEGER,
            book_source TEXT,
            ar TEXT NOT NULL,
            ar_search TEXT NOT NULL,
            ur TEXT,
            en TEXT,
            chapter_title TEXT,
            narrator TEXT,
            grade TEXT,
            grade_source TEXT,
            canonical_url TEXT
        )""")
        db.execute("CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT NOT NULL)")

        for index, item in enumerate(items, start=1):
            if not isinstance(item, dict):
                raise ValueError(f"Record {index} is not an object")
            source_id = item.get("hadithnumber")
            if source_id is None or str(source_id).strip() == "":
                raise ValueError(f"Record {index} has no source hadithnumber")
            record_id = str(source_id).strip()
            if record_id in seen:
                raise ValueError(f"Duplicate source hadithnumber: {record_id}")
            seen.add(record_id)
            arabic = item.get("text")
            if not isinstance(arabic, str) or not arabic.strip():
                skipped_empty += 1
                continue
            arabic = arabic.strip()
            reference = item.get("reference") or {}
            if not isinstance(reference, dict):
                reference = {}
            # Source references containing zero are placeholders, not
            # valid book or in-book Hadith numbers. Preserve the record and
            # its original source ID, but leave invalid placement unassigned.
            raw_book = _optional_int(reference.get("book"))
            raw_hadith = _optional_int(reference.get("hadith"))
            book = raw_book if raw_book is not None and raw_book > 0 else None
            hadith_in_book = (
                raw_hadith
                if book is not None and raw_hadith is not None and raw_hadith > 0
                else None
            )
            book_source = "reference" if book is not None else None
            chapter = item.get("chapter_title") or item.get("chapterTitle") or item.get("chapter")
            narrator = item.get("narrator")
            grade = item.get("grade")
            grade_source = item.get("grade_source") or item.get("grader")
            # Sahih is a collection-level classification, not a fabricated
            # independent grader's observation.
            if not grade:
                grade = "Sahih"
                grade_source = "By inclusion in Sahih al-Bukhari; no separate grader supplied"
            db.execute(
                "INSERT INTO hadith VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
                (
                    record_id, float(index), book, hadith_in_book, book_source,
                    arabic, normalize_arabic(arabic), None, None,
                    str(chapter).strip() if chapter else None,
                    str(narrator).strip() if narrator else None,
                    str(grade).strip() if grade else None,
                    str(grade_source).strip() if grade_source else None,
                    item.get("canonical_url") or item.get("canonical"),
                ),
            )
            inserted += 1

        metadata = data.get("metadata") or {}
        sections = metadata.get("sections") if isinstance(metadata, dict) else {}
        if not isinstance(sections, dict):
            sections = {}
        meta = {
            "collection": "Sahih al-Bukhari",
            "imported": str(inserted),
            "kind": "candidate",
            "termsConfirmed": "false",
            "sourceRepo": "fawazahmed0/hadith-api",
            "sourceFile": "ara-bukhari",
            "sourceVersion": "1",
            "source": source_url,
            "source_sha256": hashlib.sha256(raw).hexdigest(),
            "retrievedUtc": datetime.now(timezone.utc).isoformat(),
            "licence": "The Unlicense (public-domain dedication); owner review required",
            "licenceNote": "Arabic edition attributed to fawazahmed0/hadith-api; review The Unlicense before confirmation",
            "authenticityNote": "Sahih by inclusion in Sahih al-Bukhari; no independent grading claim",
            "numbering": "Source hadithnumber preserved as id; book and in-book number only from source reference",
            "bookPlacement": "positive source book reference only; zero or missing book is unplaced",
            "ur_enabled": "false",
            "en_enabled": "false",
            "ur_attribution": "",
            "en_attribution": "",
            "books_json": json.dumps(
                {str(k): v for k, v in sections.items() if str(k) != "0" and v},
                ensure_ascii=False,
            ),
        }
        for key, value in meta.items():
            db.execute("INSERT INTO meta(key,value) VALUES(?,?)", (key, str(value)))
        db.execute("CREATE INDEX hadith_book_sort ON hadith(book, sort)")
        db.execute("CREATE INDEX hadith_sort ON hadith(sort)")
        db.commit()
        integrity = db.execute("PRAGMA integrity_check").fetchone()[0]
        db.close()
        db = None
        if integrity != "ok":
            raise ValueError(f"SQLite integrity_check failed: {integrity}")
        if inserted == 0:
            raise ValueError("No non-empty Arabic hadith records were imported")
        if output.exists():
            raise FileExistsError(f"STOP: {output} appeared during build; not overwritten")
        temp.replace(output)
    except Exception:
        if db is not None:
            try:
                db.close()
            except sqlite3.Error:
                pass
        try:
            temp.unlink(missing_ok=True)
        except OSError:
            pass
        raise
    return {
        "output": str(output),
        "records": inserted,
        "empty_records_skipped": skipped_empty,
        "source_sha256": hashlib.sha256(raw).hexdigest(),
        "termsConfirmed": False,
        "kind": "candidate",
    }


def download_source() -> tuple[str, bytes]:
    errors = []
    for suffix in (".min.json", ".json"):
        url = SOURCE_URL + suffix
        try:
            request = urllib.request.Request(url, headers={"User-Agent": "Noor-Islamic-App/1.0"})
            with urllib.request.urlopen(request, timeout=120) as response:
                return url, response.read()
        except Exception as exc:  # network fallback only
            errors.append(f"{suffix}: {exc}")
    raise RuntimeError("Could not download ara-bukhari: " + "; ".join(errors))


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    parser.add_argument("--input-json", type=Path, help="Use an already downloaded source JSON")
    args = parser.parse_args()
    if args.input_json:
        raw = args.input_json.read_bytes()
        source = str(args.input_json.resolve())
    else:
        source, raw = download_source()
    result = build_database(raw, source, args.output)
    print(json.dumps(result, ensure_ascii=False, indent=2))
    print("Candidate only: termsConfirmed=false. Review the source licence, then run confirm_bukhari_source.py --accept-unlicense.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
