#!/usr/bin/env python3
"""Fetch one complete QuranEnc tafsir edition and export a Noor blocks pack.

The script preserves every source block's text and type. It does not create,
translate, summarize, or repair religious content. It requires a named edition
key and author, checks the official catalogue version, downloads all 114 surahs,
validates the source block references, and refuses to overwrite an output file.

Example:
  python3 tools/fetch_quranenc_tafseer.py --language ur --list
  python3 tools/fetch_quranenc_tafseer.py \
    --language ur --key EXACT_KEY_FROM_LIST --author 'Named author' \
    --output tafseer_blocks_pack.json

Check the current official QuranEnc catalogue for the exact key and edition
metadata before running. A generated pack remains licence-pending in Noor until
the project owner reviews and records the source permissions.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

BASE = "https://quranenc.com/api/v1"
FORMAT = "noor-tafseer-blocks-pack"
VERSION = 1
SURAH_AYAHS = [
    7, 286, 200, 176, 120, 165, 206, 75, 129, 109, 123, 111, 43, 52, 99,
    128, 111, 110, 98, 135, 112, 78, 118, 64, 77, 227, 93, 88, 69, 60,
    34, 30, 73, 54, 45, 83, 182, 88, 75, 85, 54, 53, 89, 59, 37, 35,
    38, 29, 18, 45, 60, 49, 62, 55, 78, 96, 29, 22, 24, 13, 14, 11,
    11, 18, 12, 12, 30, 52, 52, 44, 28, 28, 20, 56, 40, 31, 50, 40,
    46, 42, 29, 19, 36, 25, 22, 17, 19, 26, 30, 20, 15, 21, 11, 8,
    8, 19, 5, 8, 8, 11, 11, 8, 3, 9, 5, 4, 7, 3, 6, 3, 5, 4, 5, 6,
]


def request_json(url: str, timeout: int = 60) -> tuple[Any, bytes]:
    req = urllib.request.Request(
        url,
        headers={"User-Agent": "Noor-content-pack-builder/1.0", "Accept": "application/json"},
    )
    with urllib.request.urlopen(req, timeout=timeout) as response:
        raw = response.read()
    try:
        return json.loads(raw.decode("utf-8")), raw
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise RuntimeError(f"QuranEnc returned invalid JSON from {url}: {exc}") from exc


def unwrap(value: Any) -> Any:
    if isinstance(value, dict):
        for key in ("result", "tafsirs", "data", "blocks"):
            if key in value:
                return value[key]
    return value


def as_int(value: Any, field: str) -> int:
    if isinstance(value, bool):
        raise ValueError(f"{field} must be an integer")
    if isinstance(value, int):
        return value
    if isinstance(value, str) and value.isdigit():
        return int(value)
    raise ValueError(f"{field} has unexpected value {value!r}")


def safe_id(value: str) -> str:
    value = re.sub(r"[^a-z0-9_]+", "_", value.lower()).strip("_")
    if not re.fullmatch(r"[a-z0-9_]{3,60}", value):
        raise ValueError(f"Cannot make a valid Noor id from {value!r}")
    return value


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--language", required=True, help="Source language code, e.g. ur or ar")
    ap.add_argument("--key", default=None, help="Exact tafsir key from QuranEnc's official catalogue")
    ap.add_argument("--author", default=None, help="Named author/committee from the source edition")
    ap.add_argument("--translator", default=None, help="Translator, if named by the source")
    ap.add_argument("--publisher", default="QuranEnc.com", help="Publisher named by source")
    ap.add_argument("--title", default=None, help="Optional exact source title override")
    ap.add_argument("--output", type=Path)
    ap.add_argument("--list", dest="list_only", action="store_true", help="List official editions for the selected language")
    ap.add_argument("--delay", type=float, default=0.15, help="Delay between surah requests")
    args = ap.parse_args()

    if not re.fullmatch(r"[a-z]{2,3}", args.language):
        ap.error("--language must be a 2-3 letter language code")
    if args.delay < 0 or args.delay > 10:
        ap.error("--delay must be between 0 and 10 seconds")
    if not args.list_only and (not args.key or not args.author or not args.output):
        ap.error("--key, --author and --output are required unless --list is used")
    if args.output is not None and args.output.exists():
        ap.error(f"Refusing to overwrite existing file: {args.output}")

    list_url = f"{BASE}/tafsirs/list/{urllib.parse.quote(args.language)}?localization={urllib.parse.quote(args.language)}"
    print(f"Checking official QuranEnc catalogue: {list_url}")
    catalogue_raw, catalogue_bytes = request_json(list_url)
    catalogue = unwrap(catalogue_raw)
    if isinstance(catalogue, dict):
        catalogue = next(
            (catalogue[key] for key in ("tafsirs", "items", "data", "result")
             if isinstance(catalogue.get(key), list)),
            None,
        )
    if not isinstance(catalogue, list):
        raise RuntimeError("Unexpected tafsir catalogue response; no pack was written")
    if args.list_only:
        for item in catalogue:
            if isinstance(item, dict):
                print(f"{item.get('key', '')}\t{item.get('version', '')}\t{item.get('title', '')}\t{item.get('description', '')}")
        return 0

    edition = next((x for x in catalogue if isinstance(x, dict) and x.get("key") == args.key), None)
    if edition is None:
        keys = ", ".join(str(x.get("key")) for x in catalogue if isinstance(x, dict))
        raise RuntimeError(f"Edition key {args.key!r} is not listed for {args.language}. Available keys: {keys}")

    title = args.title or str(edition.get("title") or args.key)
    edition_version = str(edition.get("version") or "unknown")
    last_update = edition.get("last_update")
    print(f"Edition: {title} · version {edition_version}")

    blocks: list[dict[str, Any]] = []
    raw_hash = hashlib.sha256()
    raw_hash.update(catalogue_bytes)
    global_ids: set[int] = set()
    coverage: dict[int, set[int]] = {s: set() for s in range(1, 115)}

    for surah in range(1, 115):
        url = f"{BASE}/tafsir/sura/{urllib.parse.quote(args.key)}/{surah}"
        payload, raw = request_json(url)
        raw_hash.update(b"\n" + raw)
        items = unwrap(payload)
        if isinstance(items, dict):
            # Some API versions wrap arrays in a named field.
            items = items.get("blocks", items.get("data", items.get("result")))
        if not isinstance(items, list):
            raise RuntimeError(f"Surah {surah}: unexpected API response; stopped without writing a pack")
        for item in items:
            if not isinstance(item, dict):
                raise RuntimeError(f"Surah {surah}: malformed block")
            block_id = as_int(item.get("id"), "id")
            block_surah = as_int(item.get("sura", item.get("surah")), "sura")
            start = as_int(item.get("from_aya", item.get("ayahStart", 0)), "from_aya")
            end = as_int(item.get("to_aya", item.get("ayahEnd", 0)), "to_aya")
            block_type = item.get("type")
            text = item.get("text")
            if block_surah != surah:
                raise RuntimeError(f"Block {block_id}: API returned surah {block_surah} while requesting {surah}")
            if start < 0 or end < start or end > SURAH_AYAHS[surah - 1]:
                raise RuntimeError(f"Block {block_id}: invalid ayah range {start}-{end} in surah {surah}")
            if not isinstance(block_type, str) or not isinstance(text, str):
                raise RuntimeError(f"Block {block_id}: type/text missing or malformed")
            if block_id in global_ids:
                raise RuntimeError(f"Duplicate source block id: {block_id}")
            global_ids.add(block_id)
            if start > 0 and end > 0 and text.strip():
                coverage[surah].update(range(start, end + 1))
            blocks.append({
                "id": block_id,
                "surah": block_surah,
                "ayahStart": start,
                "ayahEnd": end,
                "type": block_type,
                "text": text,
            })
        print(f"  surah {surah:03d}/114: {len(items)} source blocks")
        if args.delay:
            time.sleep(args.delay)

    if not blocks:
        raise RuntimeError("The source returned no tafseer blocks")
    missing = [(s, a) for s, total in enumerate(SURAH_AYAHS, 1) for a in range(1, total + 1) if a not in coverage[s]]
    covered = sum(len(v) for v in coverage.values())
    if missing:
        sample = ", ".join(f"{s}:{a}" for s, a in missing[:12])
        raise RuntimeError(
            f"The selected edition does not provide complete per-ayah coverage "
            f"({covered}/6236 ayahs covered; first gaps: {sample}). "
            "No pack was written; do not label this edition complete."
        )

    source_url = f"https://quranenc.com/en/browse/{args.key}"
    source_id = safe_id(f"quranenc_{args.key}_{args.language}")
    pack_id = safe_id(f"quranenc_{args.key}_{args.language}")
    attribution = (
        f"{title}. Author: {args.author}. Publisher/source: {args.publisher} "
        f"(QuranEnc.com). Language: {args.language}. Version: {edition_version}. "
        f"Source: {source_url}"
    )
    pack = {
        "format": FORMAT,
        "v": VERSION,
        "id": pack_id,
        "sourceId": source_id,
        "title": title,
        "author": args.author,
        "translator": args.translator,
        "language": args.language,
        "publisher": args.publisher,
        "edition": edition_version,
        "version": edition_version,
        "sourceUrl": source_url,
        "sourceLastUpdate": str(last_update) if last_update is not None else None,
        "retrievedAtUtc": datetime.now(timezone.utc).isoformat(),
        "attribution": attribution,
        "licenceNote": (
            "QuranEnc conditional republication terms: preserve source text "
            "without modification, addition or deletion; credit QuranEnc.com "
            "and publisher; retain edition/version information; report notes "
            "to the source; update when a newer edition is issued; do not show "
            "inappropriate advertisements. Owner review is still required in Noor."
        ),
        "rawSha256": raw_hash.hexdigest(),
        "blockCount": len(blocks),
        "blocks": blocks,
    }
    assert args.output is not None
    args.output.parent.mkdir(parents=True, exist_ok=True)
    encoded = json.dumps(pack, ensure_ascii=False, separators=(",", ":")) + "\n"
    # Exclusive create prevents accidental replacement, even if a race occurs.
    with args.output.open("x", encoding="utf-8", newline="\n") as f:
        f.write(encoded)
    digest = hashlib.sha256(encoded.encode("utf-8")).hexdigest()
    print(f"Complete coverage: 6236/6236 ayahs; blocks: {len(blocks)}")
    print(f"Wrote: {args.output}")
    print(f"Pack SHA-256: {digest}")
    print("Noor will still keep this source licence-pending until owner review.")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (urllib.error.URLError, TimeoutError, RuntimeError, ValueError, OSError) as exc:
        print(f"STOP: {exc}", file=sys.stderr)
        raise SystemExit(2)
