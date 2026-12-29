#!/usr/bin/env python3
"""Fetch 100 licence-checked, premium-style Islamic photographs for offline APK bundling."""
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
("Makkah & Madinah",[
    "Kaaba Makkah Masjid al-Haram professional photography",
    "Masjid an-Nabawi Madinah courtyard photography",
    "Makkah Haram aerial photography",
    "Madinah green dome city photography",
]),
("Historic Islamic Cities",[
    "Historic Cairo Islamic architecture photography",
    "Islamic architecture Istanbul historic streets photography",
    "Fez Morocco medina Islamic architecture photography",
    "Jerusalem old city Islamic architecture photography",
    "Samarkand Registan Islamic architecture photography",
    "Andalusia Islamic architecture Spain photography",
]),
("Grand Mosque Interiors",[
    "grand mosque interior ornate ceiling photography",
    "mosque interior marble columns arches photography",
    "mosque interior muqarnas ceiling photography",
]),
("Courtyards & Architecture",[
    "empty mosque courtyard architectural photography",
    "Islamic architecture courtyard arches photography",
    "mosque courtyard marble reflections photography",
    "Ottoman mosque courtyard photography",
]),
("Islamic Heritage & Geometric Details",[
    "Islamic geometric patterns zellige tilework photography",
    "Islamic architectural details muqarnas photography",
    "Islamic arabesque carved wood photography",
    "historic Islamic tilework photography",
]),
("Night & Cinematic Scenes",[
    "illuminated mosque night photography",
    "Cairo mosque skyline blue hour photography",
    "mosque night view reflections photography",
    "Islamic architecture dramatic evening photography",
    "mosque illuminated after dark photography",
    "mosque at night city lights photography",
    "historic mosque dusk twilight photography",
    "Islamic shrine night illumination photography",
    "Ottoman mosque night skyline photography",
]),
("Gardens & Landscapes",[
    "Persian garden historic courtyard photography",
    "Mughal garden fountains pathways photography",
    "Islamic garden water channel photography",
    "mosque garden landscape photography",
    "desert dunes sunrise landscape photography",
    "mountain valley mist landscape photography",
]),
("Quran & Spiritual Aesthetics",[
    "Quran reading natural light photography",
    "Quran on wooden rehal photography",
    "prayer beads tasbih close up photography",
    "prayer rug quiet spiritual setting photography",
]),
("Ramadan Aesthetics",[
    "Ramadan fanous lantern still life photography",
    "Ramadan lanterns warm light photography",
    "Ramadan in Cairo evening photography",
    "dates and lantern Ramadan still life photography",
    "Ramadan table dates coffee photography",
]),
("Islamic Hospitality & Still Life",[
    "Arabic coffee dallah dates still life photography",
    "traditional dates bowl brass tray photography",
    "Arabic tea glass dates still life photography",
    "antique brass Islamic lantern close up photography",
    "tasbih prayer beads dates still life photography",
]),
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
def get_json(url, retries=6):
    """Retry transient Commons API errors, including HTTP-200 CirrusSearch overloads."""
    last=None
    for attempt in range(retries):
        try:
            payload=json.loads(get_bytes(url).decode("utf-8"))
            error=payload.get("error") if isinstance(payload,dict) else None
            if error:
                code=str(error.get("code",""))
                transient=code in {"cirrussearch-too-busy-error","maxlag","ratelimited","readonly"}
                if transient and attempt < retries-1:
                    delay=min(45,5*(attempt+1))
                    print(f"Commons transient API error ({code}); retrying in {delay}s.",file=sys.stderr)
                    time.sleep(delay)
                    continue
            return payload
        except (ValueError,UnicodeDecodeError) as exc:
            last=exc
            if attempt==retries-1: raise
            time.sleep(min(30,3*(attempt+1)))
    if last: raise last
    return {}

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
        return ["Category:Kaaba","Category:Masjid al-Haram","Category:Mecca","Category:Hajj","Category:Courtyard of al-Haram Mosque","Category:Great Mosque of Mecca in 2020"]
    if "madinah" in value or "medina" in value or "nabawi" in value:
        return ["Category:Al-Masjid an-Nabawi","Category:Medina","Category:Exterior of Masjid an-Nabawi","Category:Interior of Masjid an-Nabawi","Category:Medina Haram Piazza"]
    if "cairo" in value or "istanbul" in value or "fez" in value or "jerusalem" in value or "samarkand" in value or "andalusia" in value or "historic" in value:
        return ["Category:Historic Cairo","Category:Islamic architecture","Category:Old City of Jerusalem","Category:Fez","Category:Samarkand","Category:Alhambra","Category:Istanbul","Category:Ottoman architecture","Category:Mamluk architecture"]
    if "interior" in value or "ceiling" in value or "columns" in value or "muqarnas" in value:
        return ["Category:Interiors of mosques","Category:Interior of mosques","Category:Interior of Islamic buildings","Category:Mosque interiors","Category:Muqarnas","Category:Architectural elements of mosques"]
    if "courtyard" in value or "arches" in value or "ottoman mosque" in value or "reflections" in value:
        return ["Category:Mosque courtyards","Category:Courtyards of mosques","Category:Islamic architecture","Category:Ottoman architecture","Category:Courtyard gardens","Category:Water reflections of mosques"]
    if "geometric" in value or "zellige" in value or "arabesque" in value or "tilework" in value or "carved wood" in value:
        return ["Category:Islamic geometric patterns","Category:Zellige","Category:Arabesque","Category:Islamic art","Category:Muqarnas","Category:Islamic architectural elements","Category:Ottoman tiles"]
    if "night" in value or "evening" in value or "blue hour" in value or "illuminated" in value:
        return ["Category:Night views of mosques","Category:Illuminated mosques","Category:Night photography","Category:Night in Cairo","Category:Views of mosques","Category:Water reflections of mosques"]
    if "garden" in value or "landscape" in value or "desert" in value or "mountain" in value or "mist" in value:
        return ["Category:Islamic gardens","Category:Persian gardens","Category:Mughal gardens","Category:Islamic fountains","Category:Historic gardens","Category:Courtyard gardens","Category:Deserts","Category:Landscapes","Category:Gardens in Iran","Category:Gardens in India","Category:Gardens in Pakistan","Category:Gardens in Turkey","Category:Gardens in Morocco","Category:Gardens in Egypt","Category:Gardens in Spain"]
    if "quran" in value or "rehal" in value or "prayer beads" in value or "tasbih" in value or "prayer rug" in value:
        return ["Category:Qurans","Category:Quran","Category:Prayer beads","Category:Quran reading","Category:Quran recitation","Category:People reading the Quran","Category:Prayer rugs","Category:Muslim prayer"]
    if "ramadan" in value or "fanous" in value or "lantern" in value or "dates" in value or "coffee" in value or "dallah" in value or "tea" in value or "still life" in value or "brass" in value:
        return ["Category:Ramadan","Category:Ramadan lanterns","Category:Lanterns","Category:Fanous","Category:Ramadan decorations","Category:Ramadan in Egypt","Category:Lanterns in Egypt","Category:Islamic lanterns","Category:Dates (fruit)","Category:Arabic coffee","Category:Coffee pots","Category:Tea","Category:Prayer beads"]
    return ["Category:Islamic architecture","Category:Mosques","Category:Masjids","Category:Views of mosques","Category:Architectural elements of mosques"]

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
        payload=get_json(API+"?"+urllib.parse.urlencode(params))
        if "error" in payload:
            print(f"Commons category warning [{category}]: {payload['error'].get('info','unknown API error')}",file=sys.stderr)
            continue
        pages=payload.get("query",{}).get("pages",[])
        if isinstance(pages,list): collected.extend(pages)
        elif isinstance(pages,dict): collected.extend(pages.values())
    # Combine category membership with full-text file search. Categories alone
    # can be dominated by low-resolution, non-photographic or non-commercially
    # reusable files, leaving a curated collection short of its target.
    params={"action":"query","list":"search","srsearch":term,"srnamespace":6,
      "srlimit":500,"srwhat":"text","format":"json","formatversion":2}
    payload=json.loads(get_bytes(API+"?"+urllib.parse.urlencode(params)).decode("utf-8"))
    if "error" in payload:
        print("Commons full-text search warning: "+json.dumps(payload["error"],ensure_ascii=False),file=sys.stderr)
    else:
        hits=payload.get("query",{}).get("search",[])
        titles=[hit.get("title","") for hit in hits if isinstance(hit,dict) and hit.get("title")]
        known={page.get("title") for page in collected}
        titles=[title for title in titles if title not in known]
        for offset in range(0,len(titles),50):
            info_params={"action":"query","titles":"|".join(titles[offset:offset+50]),"prop":"imageinfo",
              "iiprop":"url|size|extmetadata","iiurlwidth":1200,
              "iiextmetadatafilter":"LicenseShortName|Artist|Credit|LicenseUrl",
              "format":"json","formatversion":2}
            info_payload=get_json(API+"?"+urllib.parse.urlencode(info_params))
            if "error" in info_payload:
                print("Commons image metadata warning: "+json.dumps(info_payload["error"],ensure_ascii=False),file=sys.stderr)
                continue
            pages=info_payload.get("query",{}).get("pages",[])
            if isinstance(pages,list): collected.extend(pages)
            elif isinstance(pages,dict): collected.extend(pages.values())
    return collected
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
                if asset and source and item.get("collection") in {name for name,_ in COLLECTIONS} and is_usable_photo(item.get("name","")) and (ROOT/asset).is_file() and source not in seen and asset not in used_assets:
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
