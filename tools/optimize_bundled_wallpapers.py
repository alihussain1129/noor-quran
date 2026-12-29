#!/usr/bin/env python3
"""Losslessly track and compact bundled wallpaper photos as high-quality WebP."""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parents[1]
PHOTOS = ROOT / "assets" / "wallpapers" / "photos"
MANIFEST = ROOT / "assets" / "wallpapers" / "manifest.json"
MAX_SIZE = (1080, 1920)
QUALITY = 82


def optimize() -> int:
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    records = manifest.get("photos")
    if not isinstance(records, list) or len(records) != 100:
        raise RuntimeError("Expected exactly 100 bundled wallpaper records.")

    converted: list[tuple[Path, Path]] = []
    seen: set[str] = set()
    for item in records:
        old_path = ROOT / item["asset"]
        if not old_path.is_file():
            raise FileNotFoundError(old_path)
        new_path = old_path.with_suffix(".webp")
        if str(new_path) in seen:
            raise RuntimeError(f"Duplicate optimized wallpaper path: {new_path}")
        seen.add(str(new_path))

        if old_path.suffix.lower() != ".webp":
            with Image.open(old_path) as source:
                image = ImageOps.exif_transpose(source)
                image.thumbnail(MAX_SIZE, Image.Resampling.LANCZOS)
                if image.mode not in ("RGB", "RGBA"):
                    image = image.convert("RGBA" if "A" in image.getbands() else "RGB")
                temporary = new_path.with_name(new_path.name + ".tmp")
                image.save(
                    temporary,
                    format="WEBP",
                    quality=QUALITY,
                    method=6,
                    exact=True,
                )
            with Image.open(temporary) as check:
                if check.format != "WEBP" or check.width < 700 or check.height < 700:
                    temporary.unlink(missing_ok=True)
                    raise RuntimeError(f"Optimized image failed validation: {old_path}")
                item["width"] = check.width
                item["height"] = check.height
            temporary.replace(new_path)
            converted.append((old_path, new_path))
        else:
            with Image.open(old_path) as check:
                if check.format != "WEBP":
                    raise RuntimeError(f"Invalid WebP asset: {old_path}")
                item["width"] = check.width
                item["height"] = check.height

        item["asset"] = new_path.relative_to(ROOT).as_posix()
        item["bytes"] = new_path.stat().st_size

    # Update the manifest only after all 100 output files have been validated.
    manifest["count"] = len(records)
    MANIFEST.write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    for old_path, new_path in converted:
        if old_path != new_path:
            old_path.unlink(missing_ok=True)

    total = sum(item["bytes"] for item in records)
    print(
        f"Optimized 100 offline wallpapers: {total / 1024 / 1024:.1f} MiB "
        f"(WebP quality {QUALITY}, max {MAX_SIZE[0]}x{MAX_SIZE[1]})."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(optimize())
