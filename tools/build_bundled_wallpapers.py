#!/usr/bin/env python3
"""Fetch 100 licence-checked Wikimedia Commons photographs for offline APK bundling."""
from __future__ import annotations
import argparse, hashlib, html, json, re, sys, time, urllib.error, urllib.parse, urllib.request
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/"assets"/"wallpapers"
PHOTOS=OUT/"photos"
MANIFEST=OUT/"manifest.json"
API="https://commons.wikimedia.org/w/api.php"
UA="NoorQuranOfflineWallpaperBuilder/1.0 (https://github.com/alihussain1129/noor-quran)"
PER_CATEGORY=10
MAX_BYTES=8*1024*1024
COLLECTIONS=[
("Makkah",["Kaaba Makkah Masjid al-Haram photograph","Makkah Grand Mosque aerial photograph","Mecca Kaaba courtyard night"]),
("Madinah",["Al-Masjid an-Nabawi Madinah photograph","Prophet Mosque green dome Medina photography","Masjid Nabawi courtyard umbrellas"]),
("Mosques",["beautiful mosque exterior photography","mosque interior prayer hall photography","mosque minaret courtyard photograph"]),
("Ramadan",["Ramadan fanous lantern mosque photograph","Ramadan mosque illumination photography","Ramadan crescent lanterns photograph"]),
("Eid-ul-Fitr",["Eid al-Fitr mosque celebration photography","Eid prayer mosque congregation photograph","Eid decorations lantern mosque"]),
("Eid-ul-Adha",["Eid al-Adha mosque prayer photography","Eid ul Adha Islamic celebration mosque"]),
("Islamic Architecture",["Islamic architecture geometric arches photography","Islamic architecture courtyard tilework","Ottoman Islamic architecture mosque details"]),
("Islamic Gardens",["Islamic garden courtyard fountain photography","mosque garden flowers arch photography","Islamic garden water channel","Persian garden historic courtyard photography","Mughal garden fountains pathways photography","historic gardens in Islamic countries photography"]),
("Nature & Landscapes",["desert dunes sunrise landscape photography","mountain valley sunrise nature photography","green garden forest lake landscape"]),
("Quran & Lanterns",["Quran book open prayer beads lantern photograph","Quran and lantern Ramadan still life photography","Islamic prayer beads Quran photograph"]),
]
def get_bytes(url, timeout=45):
    req=urllib.request.Request(url,headers={"User-Agent":UA,"Accept":"*/*"})
    last=None
    for attempt in range(6):
        try:
            with urllib.request.urlopen(req,timeout=timeout) as res:
                data=res.read(MAX_BYTES+1)
                if len(data)>MAX_BYTES: raise ValueError("image exceeds 8 MiB")
                return data
        except urllib.error.HTTPError as exc:
            last=exc
            if exc.code not in (429, 500, 502, 503, 504) or attempt==5:
                break
            retry_after=int(exc.headers.get("Retry-After","0") or 0)
            time.sleep(min(30,max(5,retry_after,5*(attempt+1))))
        except (urllib.error.URLError,TimeoutError,OSError) as exc:
            last=exc
            if attempt==5: break
            time.sleep(2.5*(attempt+1))
    raise RuntimeError(f"request failed: {last}")
def clean(value):
    raw=str(value or "")
    raw=re.sub(r"<br\s*/?>"," ",raw,flags=re.I)
    raw=re.sub(r"<[^>]+>"," ",raw)
    return re.sub(r"\s+"," ",html.unescape(raw)).strip()
def is_usable_photo(name):
    raw_name=str(name or "").lower()
    if any(term in raw_name for term in ["কোরবানীর গরু","গরু কোরবানী"]):
        return False
    normalized=re.sub(r"[^a-z0-9]+"," ",raw_name).strip()
    reject=[
      "evolution","diversity","diagram","poster","affiche","ansichtkaart","illustration","drawing","sketch",
      "engraving","cartoon","comic","collage","infographic","chart","sticker",
      "logo","lower class wedding","turn over he cried","mansa musa on his way","abraha","eid saeed","happy new year","hijri new year","khalili collection","gartenlaube",
      "eid seed","happy eid","ramadan happyness","biryani","kunafah","biskut",
      "biscuit","sujji","waffle","chicken","breakfast","food","meal","snack",
      "dessert","cuisine","sacrifice animals","animal sacrifice","slaughter","sheep","goat","cow","meat","butcher","qurbani","korban","pikiwiki israel","art in stone","pisa opera","duomo","islamicartandarchitecture","indosaracen","snapchat","rowerowy","iftar","buka bersama","breakfast fast",
      "birla temple","shuinanguan","flickr omar a img","bullet worry",
      "romanian rower","romanic rowery","the mughal gardens","snapshot 2303804867724",
      "court of the mosque of amroo","sallah festival 2022 01","sallah festival 2022 02",
      "azem palace light","amoenitatum exoticarum","washing place ibrahim agha",
      "mosque of sultan hassan cairo david roberts",
    ]
    return not any(term in normalized for term in reject)
def licence(meta):
    label=clean((meta.get("LicenseShortName") or {}).get("value"))
    url=clean((meta.get("LicenseUrl") or {}).get("value"))
    low=label.lower()
    if low in {"public domain","public domain mark","cc0","cc0 1.0","cc0 1.0 universal"}:
        return (label,url or "https://creativecommons.org/publicdomain/zero/1.0/")
    if "creativecommons.org/licenses/" not in url.lower(): return None
    if any(x in low for x in ("noncommercial","non-commercial","no derivatives","no-derivatives")): return None
    if not any(x in low for x in ("cc by","cc-by","cc by-sa","cc-by-sa")): return None
    if re.search(r"/(by|by-sa)/(2\.0|2\.5|3\.0|4\.0)(/|$)",url.lower()) is None: return None
    return label,url
def categories_for_term(term):
    value=term.lower()
    if "makkah" in value or "kaaba" in value or "mecca" in value:
        return ["Category:Kaaba","Category:Masjid al-Haram","Category:Mecca","Category:Hajj","Category:Abraj Al Bait Towers","Category:Courtyard of al-Haram Mosque","Category:Great Mosque of Mecca in 2020"]
    if "madinah" in value or "medina" in value or "nabawi" in value or "prophet mosque" in value:
        return ["Category:Al-Masjid an-Nabawi","Category:Medina","Category:Exterior of Masjid an-Nabawi","Category:Interior of Masjid an-Nabawi","Category:Medina Haram Piazza","Category:Minarets of Al-Masjid an-Nabawi"]
    if "quran" in value or "prayer beads" in value:
        return ["Category:Qurans","Category:Quran","Category:Prayer beads","Category:Islamic lanterns","Category:Ramadan lanterns","Category:Lanterns","Category:Quran reading","Category:Quran recitation","Category:People reading the Quran","Category:Prayer rugs","Category:Ramadan decorations","Category:Muslim prayer"]
    if "ramadan" in value or "fanous" in value or "lantern" in value:
        return ["Category:Ramadan","Category:Ramadan lanterns","Category:Lanterns","Category:Fanous","Category:Ramadan decorations","Category:Ramadan in Egypt","Category:Lanterns in Egypt","Category:Islamic lanterns","Category:Festive Ramadan lighting Venloer Straße","Category:Ramadan decorations in Jerusalem","Category:Mahya"]
    if "eid al-fitr" in value or "eid prayer" in value:
        return ["Category:Eid al-Fitr","Category:Eid","Category:Eid prayers","Category:Eid al-Fitr decorations","Category:Laylat al-Jaiza","Category:Eid al-Fitr open houses"]
    if "eid al-adha" in value or "eid ul adha" in value:
        return ["Category:Eid al-Adha","Category:Eid","Category:Hajj","Category:Eid al-Adha in Egypt","Category:Eid al-Adha 1447 AH","Category:Eid prayers","Category:Qurbani in Bangladesh","Category:Qurbani in Pakistan","Category:Muslim holidays","Category:Eidgah","Category:Kurban Bayramı","Category:Muslims praying","Category:Muslim prayer","Category:Congregational prayer in Islam","Category:People praying in mosques","Category:Muslim festivals","Category:Prayer in Islam"]
    if "islamic architecture" in value or "ottoman" in value or "tilework" in value:
        return ["Category:Islamic architecture","Category:Ottoman architecture","Category:Islamic architectural elements","Category:Islamic buildings","Category:Mughal architecture","Category:Safavid architecture","Category:Umayyad architecture","Category:Indo-Islamic architecture","Category:Qajar architecture"]
    if "islamic garden" in value or "mosque garden" in value:
        return ["Category:Islamic gardens","Category:Persian gardens","Category:Mughal gardens","Category:Islamic fountains","Category:Islamic pavilions","Category:Safavid gardens","Category:Qajar gardens","Category:Putrajaya Botanical Garden - Islamic garden","Category:Garten der vier Ströme","Category:Gardens in mosques","Category:Botanical gardens","Category:Historic gardens","Category:Gardens in Iran","Category:Gardens in India","Category:Gardens in Pakistan","Category:Gardens in Turkey","Category:Gardens in Uzbekistan","Category:Gardens in Morocco","Category:Gardens in Egypt","Category:Gardens in Spain","Category:Gardens in Afghanistan","Category:Gardens in Bangladesh","Category:Courtyard gardens","Category:Persian gardens in Iran","Category:Mughal gardens in India"]
    if "desert" in value or "landscape" in value or "mountain" in value or "forest" in value:
        return ["Category:Deserts","Category:Landscapes"]
    return ["Category:Mosques","Category:Masjids","Category:Views of mosques","Category:Architectural elements of mosques","Category:Water reflections of mosques","Category:Aerial photographs of mosques","Category:Black and white photographs of mosques","Category:Featured pictures of mosques","Category:Quality images of mosques"]

def search(term):
    # Category members avoid the Commons full-text search service, which can
    # temporarily return cirrussearch-too-busy-error during high traffic.
    collected=[]
    for category in categories_for_term(term):
        params={"action":"query","generator":"categorymembers","gcmtitle":category,
          "gcmnamespace":6,"gcmtype":"file","gcmlimit":500,"prop":"imageinfo",
          "iiprop":"url|size|extmetadata","iiurlwidth":1200,
          "iiextmetadatafilter":"LicenseShortName|Artist|Credit|LicenseUrl",
          "format":"json","formatversion":2}
        payload=json.loads(get_bytes(API+"?"+urllib.parse.urlencode(params)).decode("utf-8"))
        if "error" in payload:
            print(f"Commons category warning [{category}]: {payload['error'].get('info','unknown API error')}",file=sys.stderr)
            continue
        pages=payload.get("query",{}).get("pages",[])
        if isinstance(pages,list): collected.extend(pages)
        elif isinstance(pages,dict): collected.extend(pages.values())
    # Fall back to text search only when category membership returned nothing.
    if collected: return collected
    params={"action":"query","list":"search","srsearch":term,"srnamespace":6,
      "srlimit":35,"srwhat":"text","format":"json","formatversion":2}
    payload=json.loads(get_bytes(API+"?"+urllib.parse.urlencode(params)).decode("utf-8"))
    if "error" in payload:
        raise RuntimeError("Commons search API error: "+json.dumps(payload["error"],ensure_ascii=False))
    hits=payload.get("query",{}).get("search",[])
    titles=[hit.get("title","") for hit in hits if isinstance(hit,dict) and hit.get("title")]
    if not titles: return []
    info_params={"action":"query","titles":"|".join(titles),"prop":"imageinfo",
      "iiprop":"url|size|extmetadata","iiurlwidth":1200,
      "iiextmetadatafilter":"LicenseShortName|Artist|Credit|LicenseUrl",
      "format":"json","formatversion":2}
    info_payload=json.loads(get_bytes(API+"?"+urllib.parse.urlencode(info_params)).decode("utf-8"))
    if "error" in info_payload:
        raise RuntimeError("Commons image metadata API error: "+json.dumps(info_payload["error"],ensure_ascii=False))
    pages=info_payload.get("query",{}).get("pages",[])
    return pages if isinstance(pages,list) else list(pages.values()) if isinstance(pages,dict) else []
def signature(data):
    if data.startswith(b"\xff\xd8\xff"): return ".jpg"
    if data.startswith(b"\x89PNG\r\n\x1a\n"): return ".png"
    if len(data)>=12 and data[:4]==b"RIFF" and data[8:12]==b"WEBP": return ".webp"
    return None
def main():
    ap=argparse.ArgumentParser()
    ap.add_argument("--verify-only",action="store_true")
    args=ap.parse_args()
    if args.verify_only and MANIFEST.exists():
        try:
            items=json.loads(MANIFEST.read_text(encoding="utf-8")).get("photos",[])
            valid=[x for x in items if is_usable_photo(x.get("name","")) and (ROOT/x["asset"]).is_file()]
            counts={}
            for item in valid: counts[item.get("collection","")]=counts.get(item.get("collection",""),0)+1
            if len(valid)==100 and len({x.get("asset") for x in valid})==100 and len(list(PHOTOS.glob("photo_*")))==100 and all(counts.get(name,0)==PER_CATEGORY for name,_ in COLLECTIONS):
                print("Verified 100 curated photographic wallpapers from cache."); return 0
        except (OSError,ValueError,KeyError,TypeError): pass
    PHOTOS.mkdir(parents=True,exist_ok=True)
    seen=set()
    used_assets=set()
    records=[]
    if MANIFEST.exists():
        try:
            previous=json.loads(MANIFEST.read_text(encoding="utf-8"))
            for item in previous.get("photos",[]):
                asset=item.get("asset","")
                source=item.get("sourceUrl","")
                if asset and source and is_usable_photo(item.get("name","")) and (ROOT/asset).is_file() and source not in seen and asset not in used_assets:
                    records.append(item)
                    seen.add(source)
                    used_assets.add(asset)
            print(f"Resuming from {len(records)} previously downloaded photos.")
        except (OSError,ValueError,TypeError,AttributeError):
            records=[]; seen=set()

    def write_manifest():
        MANIFEST.write_text(json.dumps({
            "version":1,
            "source":"Wikimedia Commons",
            "count":len(records),
            "photos":records,
        },ensure_ascii=False,indent=2)+"\n",encoding="utf-8")

    counts={}
    for item in records:
        counts[item["collection"]]=counts.get(item["collection"],0)+1

    for collection,terms in COLLECTIONS:
        count=counts.get(collection,0)
        if count>=PER_CATEGORY:
            continue
        for term in terms:
            if count>=PER_CATEGORY: break
            try:
                pages=search(term)
                print(f"Commons search [{collection}] {term!r}: {len(pages)} candidate pages")
            except Exception as exc:
                print(f"Search warning [{collection}]: {exc}",file=sys.stderr); continue
            for page in pages:
                if count>=PER_CATEGORY: break
                infos=page.get("imageinfo") or []
                if not infos: continue
                info=infos[0]; original=info.get("url",""); thumb=info.get("thumburl",original); page_url=info.get("descriptionurl","")
                if not (original.startswith("https://upload.wikimedia.org/") and thumb.startswith("https://upload.wikimedia.org/") and page_url.startswith("https://commons.wikimedia.org/wiki/")): continue
                if original in seen or min(int(info.get("width",0)),int(info.get("height",0)))<700: continue
                meta=info.get("extmetadata") or {}; lic=licence(meta)
                if lic is None: continue
                try: data=get_bytes(thumb)
                except Exception as exc:
                    print(f"Download warning [{collection}]: {exc}",file=sys.stderr); continue
                ext=signature(data)
                if ext is None: continue
                n=len(records)+1; suffix=hashlib.sha256(original.encode("utf-8")).hexdigest()[:10]; filename=f"photo_{n:03d}_{suffix}{ext}"
                (PHOTOS/filename).write_bytes(data)
                artist=clean((meta.get("Artist") or {}).get("value")) or clean((meta.get("Credit") or {}).get("value")) or "Not credited on file page"
                title=clean(page.get("title","Islamic photograph")).removeprefix("File:").rsplit(".",1)[0].replace("_"," ")
                if not is_usable_photo(title):
                    (PHOTOS/filename).unlink(missing_ok=True)
                    continue
                records.append({"asset":f"assets/wallpapers/photos/{filename}","name":title,"collection":collection,
                  "sourceUrl":original,"filePageUrl":page_url,"license":lic[0],"licenseUrl":lic[1],"artist":artist,
                  "width":int(info.get("width",0)),"height":int(info.get("height",0)),"bytes":len(data)})
                seen.add(original); used_assets.add(f"assets/wallpapers/photos/{filename}"); count+=1; counts[collection]=count
                write_manifest()
                print(f"[{len(records):03d}/100] {collection}: {filename} ({len(data):,} bytes)")
                time.sleep(1.5)
        if count<PER_CATEGORY:
            print(f"ERROR: {collection} produced {count}/{PER_CATEGORY} licensed photos.",file=sys.stderr); return 2
    if len(records)!=100:
        print(f"ERROR: expected exactly 100 photos, got {len(records)}.",file=sys.stderr); return 3
    expected_files={Path(item["asset"]).name for item in records}
    if len(expected_files)!=100:
        print("ERROR: photo manifest contains duplicate asset paths.",file=sys.stderr); return 4
    for stale in PHOTOS.glob("photo_*"):
        if stale.name not in expected_files:
            stale.unlink()
    MANIFEST.write_text(json.dumps({"version":1,"source":"Wikimedia Commons","count":100,"photos":records},ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
    total=sum(x["bytes"] for x in records)
    print(f"SUCCESS: 100 licensed photographs staged ({total/1024/1024:.1f} MiB).")
    return 0
if __name__=="__main__": raise SystemExit(main())
