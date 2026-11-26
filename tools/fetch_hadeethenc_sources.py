#!/usr/bin/env python3
"""Download official HadeethEnc SQLite editions for local schema review.

This tool does NOT merge editions or enable them in Noor. Downloading the
files indicates acceptance of HadeethEnc's published terms, so the caller
must explicitly pass --accept-terms after reading those terms on the official
site. Original ZIPs and extracted SQLite files are retained in a staging
folder; nothing is copied into assets/hadith or the production database.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import sqlite3
import sys
import urllib.error
import urllib.request
import zipfile
from datetime import datetime, timezone
from pathlib import Path, PurePosixPath

BASE = "https://new.hadeethenc.com/mos/browse/download"
LANGUAGES = ("ar", "en", "ur")
TERMS_URL = "https://hadeethenc.com/en"


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def safe_extract_sqlite(archive: Path, destination: Path) -> list[Path]:
    destination.mkdir(parents=True, exist_ok=True)
    extracted: list[Path] = []
    with zipfile.ZipFile(archive) as zf:
        candidates = [i for i in zf.infolist() if not i.is_dir() and i.filename.lower().endswith(('.sqlite', '.db'))]
        if len(candidates) != 1:
            raise RuntimeError(f"{archive.name}: expected exactly one SQLite file, found {len(candidates)}")
        info = candidates[0]
        name = PurePosixPath(info.filename).name
        if not name or name in {'.', '..'}:
            raise RuntimeError(f"Unsafe SQLite filename in {archive.name}")
        target = destination / name
        if target.exists():
            raise FileExistsError(f"Refusing to overwrite {target}")
        with zf.open(info) as src, target.open('xb') as dst:
            while True:
                chunk = src.read(1024 * 1024)
                if not chunk:
                    break
                dst.write(chunk)
        extracted.append(target)
    return extracted


def inspect_sqlite(path: Path) -> dict:
    uri = f"file:{path.resolve().as_posix()}?mode=ro"
    with sqlite3.connect(uri, uri=True) as db:
        integrity = db.execute("PRAGMA integrity_check").fetchone()[0]
        tables = {}
        names = [r[0] for r in db.execute("SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name")]
        for table in names:
            safe = table.replace('"', '""')
            columns = [r[1] for r in db.execute(f'PRAGMA table_info("{safe}")')]
            count = db.execute(f'SELECT COUNT(*) FROM "{safe}"').fetchone()[0]
            tables[table] = {"columns": columns, "rows": count}
        return {"file": path.name, "sha256": sha256(path), "integrity_check": integrity, "tables": tables}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--accept-terms', action='store_true', help='Confirm you have read and accept HadeethEnc terms')
    parser.add_argument('--output', type=Path, default=Path('content-staging/hadeethenc'))
    args = parser.parse_args()
    if not args.accept_terms:
        parser.error(f"Read {TERMS_URL}; downloading indicates acceptance. Re-run with --accept-terms only if you accept.")
    if args.output.exists() and any(args.output.iterdir()):
        parser.error(f"Refusing to reuse non-empty staging folder: {args.output}")
    args.output.mkdir(parents=True, exist_ok=True)
    report = {
        "source": "HadeethEnc.com",
        "terms_url": TERMS_URL,
        "download_page": "https://new.hadeethenc.com/mos/home",
        "retrieved_at_utc": datetime.now(timezone.utc).isoformat(),
        "terms_acceptance_confirmed_by_command_line": True,
        "warning": "Separate language editions are staged only. Do not merge by row order or enable in Noor until stable IDs, versions, references, grades and rights metadata are validated.",
        "editions": {},
    }
    for language in LANGUAGES:
        url = f"{BASE}/{language}/sqlite"
        archive = args.output / f"hadeethenc-{language}.zip"
        if archive.exists():
            raise FileExistsError(f"Refusing to overwrite {archive}")
        request = urllib.request.Request(url, headers={"User-Agent": "Noor-content-stager/1.0"})
        print(f"Downloading {language.upper()} from {url}")
        with urllib.request.urlopen(request, timeout=120) as response, archive.open('xb') as out:
            while True:
                chunk = response.read(1024 * 1024)
                if not chunk:
                    break
                out.write(chunk)
        if not zipfile.is_zipfile(archive):
            raise RuntimeError(f"{archive} is not a valid ZIP; original response retained for inspection")
        sqlite_files = safe_extract_sqlite(archive, args.output / language)
        report["editions"][language] = {
            "download_url": url,
            "archive": archive.name,
            "archive_sha256": sha256(archive),
            "sqlite": [inspect_sqlite(f) for f in sqlite_files],
        }
    report_path = args.output / 'source-inspection.json'
    with report_path.open('x', encoding='utf-8') as stream:
        json.dump(report, stream, ensure_ascii=False, indent=2)
        stream.write('\n')
    print(f"Staged source files and schema report: {args.output}")
    print("Noor production database was not changed. Review the report before writing an importer.")
    return 0


if __name__ == '__main__':
    try:
        raise SystemExit(main())
    except (OSError, urllib.error.URLError, zipfile.BadZipFile, RuntimeError, sqlite3.Error) as exc:
        print(f"STOP: {exc}", file=sys.stderr)
        raise SystemExit(2)
