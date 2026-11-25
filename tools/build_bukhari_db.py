#!/usr/bin/env python3
"""Builds build/hadith/hadith.db (Sahih al-Bukhari, Arabic only) for HadithStore.
termsConfirmed=false and kind=candidate: the app shows nothing until YOU change
them after checking the source. norm() mirrors normalizeArabicForSearch."""
import hashlib, json, os, sqlite3, sys, urllib.request
BASE = "https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@1/editions/ara-bukhari"
OUT = "build/hadith/hadith.db"
STRIP = [(0x064B,0x065F),(0x0670,0x0670),(0x0640,0x0640),(0x06D6,0x06ED),
         (0x200B,0x200F),(0x202A,0x202E),(0x2066,0x2069),(0xFEFF,0xFEFF)]
FOLD = {0x0623:0x0627,0x0625:0x0627,0x0622:0x0627,0x0671:0x0627,0x0649:0x064A}
def norm(s):
    out = []
    for ch in s:
        c = ord(ch)
        if any(a <= c <= b for a, b in STRIP): continue
        out.append(chr(FOLD.get(c, c)))
    return " ".join("".join(out).split())

def fetch():
    for ext in (".min.json", ".json"):
        try:
            with urllib.request.urlopen(BASE + ext, timeout=120) as r:
                return BASE + ext, r.read()
        except Exception as e:
            print("fetch failed:", ext, e)
    sys.exit("STOP: could not download ara-bukhari")

url, raw = fetch()
items = json.loads(raw)["hadiths"]
if os.path.exists(OUT): sys.exit("STOP: " + OUT + " exists")
db = sqlite3.connect(OUT)
db.execute("CREATE TABLE hadith(id TEXT PRIMARY KEY, sort REAL NOT NULL, book INTEGER, "
           "hno INTEGER, book_source TEXT, ar TEXT NOT NULL, ar_search TEXT NOT NULL)")
db.execute("CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT NOT NULL)")
n = skipped = 0
try:
    for i, h in enumerate(items, 1):
        ar = (h.get("text") or "").strip()
        if not ar:
            skipped += 1; continue
        ref = h.get("reference") or {}
        book, hno = ref.get("book"), ref.get("hadith")
        db.execute("INSERT INTO hadith VALUES(?,?,?,?,?,?,?)",
                   (str(h["hadithnumber"]), float(i),
                    int(book) if book else None, int(hno) if hno else None,
                    "reference" if book else None, ar, norm(ar)))
        n += 1
except sqlite3.IntegrityError as e:
    db.close(); os.remove(OUT); sys.exit("STOP: duplicate hadith number: %s" % e)
meta = {"collection": "Sahih al-Bukhari", "imported": str(n),
        "kind": "candidate", "termsConfirmed": "false", "source": url,
        "source_sha256": hashlib.sha256(raw).hexdigest(),
        "note": "Arabic only. Provenance of the Arabic edition not yet confirmed."}
secs = json.loads(raw)["metadata"].get("sections", {})
meta["books_json"] = json.dumps({k: v for k, v in secs.items() if k != "0" and v}, ensure_ascii=False)
for k, v in meta.items(): db.execute("INSERT INTO meta VALUES(?,?)", (k, v))
db.commit(); db.close()
print("rows:", n, "skipped empty:", skipped)
