#!/usr/bin/env bash
cd ~/Projects/noor || { echo "STOP: project folder not found"; exit 1; }
OUT=assets/quran/quran-uthmani.txt
URL="https://tanzil.net/pub/download/index.php?quranType=uthmani&outType=txt-2&agree=true"

if [ ! -s "$OUT" ]; then
  echo "== Downloading from tanzil.net =="
  curl -fL --max-time 60 -o "$OUT" "$URL" || {
    rm -f "$OUT"
    echo
    echo "STOP: download failed. Do it by hand:"
    echo "  1. Open https://tanzil.net/download in the browser"
    echo "  2. Quran Text Type: Uthmani | Output: Text (with aya numbers) | tick the agreement"
    echo "  3. Save the file, then run:"
    echo "     cp ~/Downloads/quran-uthmani.txt ~/Projects/noor/$OUT"
    echo "  4. Run this script again."
    exit 1
  }
fi

echo "== Checking the file =="
python3 - "$OUT" <<'PY'
import sys, re, hashlib
p = sys.argv[1]
raw = open(p, "rb").read()
text = raw.decode("utf-8")
lines = text.splitlines()
data = [l for l in lines if l.strip() and not l.startswith("#")]
header = [l for l in lines if l.startswith("#")]
bad = [l for l in data if not re.match(r"^\d{1,3}\|\d{1,3}\|.+$", l)]

problems = []
if len(data) != 6236: problems.append(f"expected 6236 verse lines, found {len(data)}")
if bad: problems.append(f"{len(bad)} lines do not match surah|ayah|text, first: {bad[0][:60]!r}")
if not data[0].startswith("1|1|"): problems.append("first line is not 1|1|")
if not data[-1].startswith("114|6|"): problems.append("last line is not 114|6|")
if not any("Creative Commons" in h for h in header): problems.append("no 'Creative Commons' text in the file header")

print("verse lines :", len(data))
print("sha256      :", hashlib.sha256(raw).hexdigest())
print("first line  :", data[0][:70])
print("last line   :", data[-1][:70])
print()
print("---- LICENCE HEADER FROM THE FILE ITSELF ----")
print("\n".join(header))
print("---------------------------------------------")
if problems:
    print("\nSTOP:", "; ".join(problems)); sys.exit(1)
print("\nFile format OK.")
PY
