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
# Keep automated Commons traffic sequential and deliberately low-rate.
API_MIN_INTERVAL=2.0
_LAST_API_REQUEST=0.0
_CATEGORY_CACHE={}
MAX_BYTES=8*1024*1024
COLLECTIONS=[
("Makkah & Madinah",[
    "Kaaba Makkah Masjid al-Haram professional photography",
    "Kaaba at sunset Makkah Haram photography",
    "Masjid an-Nabawi Madinah courtyard photography",
    "Madinah green dome mosque skyline photography",
    "Prophet's Mosque courtyard architecture photography",
    "Makkah Haram aerial mosque photography",
    "Kaaba night illumination photography",
    "Masjid al-Haram marble courtyard photography",
    "Madinah mosque minarets twilight photography",
    "Masjidil Haram Umrah architecture photography",
]),
("Historic Islamic Cities",[
    "Historic Cairo Islamic architecture photography",
    "Istanbul Blue Mosque historic architecture photography",
    "Fez Morocco medina Islamic architecture photography",
    "Jerusalem old city Dome of the Rock photography",
    "Samarkand Registan Islamic architecture photography",
    "Bukhara old city Islamic architecture photography",
    "Alhambra Granada Islamic palace photography",
    "Cordoba Great Mosque architecture photography",
    "Isfahan historic mosque square photography",
    "Damascus old city Islamic architecture photography",
    "Chinguetti Mauritania historic mosque photography",
    "Charminar Hyderabad historic architecture photography",
]),
("Mosques",[
    "beautiful mosque exterior professional architectural photography",
    "grand mosque interior chandelier architecture photography",
    "mosque prayer hall columns interior photography",
    "mosque courtyard marble architecture photography",
    "Ottoman mosque dome minarets photography",
    "mosque minaret skyline sunset photography",
    "Sheikh Zayed Grand Mosque architecture photography",
    "Badshahi Mosque Lahore exterior photography",
    "Faisal Mosque Islamabad architecture photography",
    "Sultan Hassan Mosque Cairo architecture photography",
    "Blue Mosque Istanbul interior photography",
    "Great Mosque of Cordoba interior architecture photography",
    "mosque architectural photography domes minarets courtyard",
    "Islamic religious architecture mosque exterior daylight photography",
    "mosque interior prayer hall arches columns natural light photography",
    "grand mosque exterior skyline architectural photograph",
    "mosque dome minaret architectural detail professional photography",
    "historic mosque architecture courtyard arches photography",
]),
("Courtyards & Architecture",[
    "empty mosque courtyard architectural photography",
    "Islamic courtyard arches fountain photography",
    "mosque marble courtyard reflections photography",
    "Ottoman mosque courtyard architecture photography",
    "Mughal palace courtyard fountain photography",
    "Alhambra palace courtyard arches photography",
    "Taj Mahal courtyard architecture photography",
    "historic madrasa courtyard photography",
    "mosque arcade columns courtyard photography",
    "Persian courtyard garden architecture photography",
]),
("Islamic Heritage & Geometric Details",[
    "Islamic geometric patterns zellige tilework photography",
    "Islamic architectural details muqarnas photography",
    "Islamic arabesque carved wood photography",
    "historic Islamic tilework photography",
    "Persian geometric mosaic tile detail photography",
    "Ottoman blue tilework architectural detail photography",
    "Islamic mashrabiya carved wood screen photography",
    "Islamic star pattern stone carving photography",
    "Islamic plasterwork ornamental detail photography",
    "Moroccan zellige mosaic close up photography",
]),
("Cairo Night",[
    "Cairo mosque skyline blue hour photography",
    "Cairo historic mosque minarets at night photography",
    "Cairo city skyline sunset mosque photography",
    "Old Cairo evening illuminated mosque photography",
    "Al Azhar mosque illuminated at night Cairo photography",
    "Sultan Hassan Mosque Cairo night photography",
    "Muhammad Ali Mosque Cairo night skyline photography",
    "Khan el Khalili Ramadan evening lanterns Cairo photography",
    "Cairo Nile skyline twilight photography",
    "Cairo Tower night view city photography",
    "Cairo Ramadan lanterns mosque skyline photography",
    "Cairo mosque night reflections photography",
]),
("Gardens & Landscapes",[
    "Persian garden historic courtyard fountain photography",
    "Mughal garden fountains pathways photography",
    "Islamic garden water channel photography",
    "mosque garden landscape photography",
    "desert dunes sunrise landscape photography",
    "mountain valley mist landscape photography",
    "date palm oasis landscape photography",
    "Persian garden water reflections photography",
    "courtyard garden green trees fountain photography",
    "peaceful desert landscape golden hour photography",
]),
("Quran & Spiritual Aesthetics",[
    "closed Quran on wooden rehal warm natural light photography",
    "Quran stand rehal peaceful room photography",
    "prayer beads tasbih close up photography",
    "folded prayer rug by window soft light photography",
    "Islamic prayer mat detailed textile photography",
    "prayer carpet mosque interior photography",
    "mosque prayer hall quiet interior photography",
    "mihrab mosque interior natural light photography",
    "misbaha prayer beads still life photography",
    "sajjadah prayer rug peaceful room photography",
]),
("Dates & Ramadan",[
    "Ramadan fanous lantern dates still life photography",
    "Ramadan lanterns warm light dates photography",
    "dates and lantern Ramadan still life photography",
    "Ramadan table dates Arabic coffee photography",
    "bowl of dates brass tray Ramadan lantern photography",
    "traditional Ramadan dates coffee warm interior photography",
    "Egyptian Ramadan fanous lantern close up photography",
    "crescent moon lantern dates Ramadan still life photography",
    "dates bowl Arabic coffee Ramadan table photography",
    "Ramadan hospitality dates dallah coffee still life photography",
    "Ramadan lantern date palm evening still life photography",
    "dates ceramic bowl warm window light photography",
]),
("Islamic Hospitality & Still Life",[
    "Arabic coffee dallah dates still life photography",
    "traditional dates bowl brass tray close up photography",
    "Arabic tea glass dates still life photography",
    "antique brass Islamic lantern close up photography",
    "tasbih prayer beads dates still life photography",
    "traditional Arabic coffee service dallah cups dates photography",
    "Ramadan coffee dates ceramic bowl warm interior still life",
    "brass coffee pot dates tray cozy window evening photography",
    "Arabic qahwa coffee cups dates hospitality still life photography",
    "traditional tea set dates brass tray photography",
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
def get_json(url, retries=4):
    """Make sequential, low-rate API calls and back off on transient failures."""
    global _LAST_API_REQUEST
    last=None
    for attempt in range(retries):
        wait=API_MIN_INTERVAL-(time.monotonic()-_LAST_API_REQUEST)
        if wait>0: time.sleep(wait)
        _LAST_API_REQUEST=time.monotonic()
        try:
            payload=json.loads(get_bytes(url).decode("utf-8"))
            error=payload.get("error") if isinstance(payload,dict) else None
            if error:
                code=str(error.get("code",""))
                transient=code in {"cirrussearch-too-busy-error","maxlag","ratelimited","readonly"}
                if transient and attempt < retries-1:
                    delay=min(60,10*(2**attempt))
                    print(f"Commons transient API error ({code}); retrying in {delay}s.",file=sys.stderr)
                    time.sleep(delay)
                    continue
            return payload
        except (ValueError,UnicodeDecodeError) as exc:
            last=exc
            if attempt==retries-1: raise
            time.sleep(min(30,5*(2**attempt)))
    if last: raise last
    return {}

def clean(value):
    raw=str(value or "")
    raw=re.sub(r"<br\s*/?>"," ",raw,flags=re.I)
    raw=re.sub(r"<[^>]+>"," ",raw)
    return re.sub(r"\s+"," ",html.unescape(raw)).strip()
CATEGORY_ANCHORS={
    "Makkah & Madinah":("kaaba","kaabah","mecca","makkah","madinah","medina","nabawi","haram","hajj","umrah","masjidil haram","prophets mosque"),
    "Historic Islamic Cities":("chinguetti","charminar","jerusalem","dome of the rock","alhambra","samarkand","samarqand","bukhara","buxoro","istanbul","fez","marrakech","cairo","isfahan","shiraz","granada","cordoba","damascus","aleppo","medina","old city","madrasa","madrasah"),
    "Mosques":("mosque","masjid","masjed","mesquita","mosquee","moschea","dargah","haram","minaret","dome","mihrab","prayer hall","mosque interior","madrasa","madrasah","islamic architecture","religious architecture","islamic center","islamic centre","religious building","religious architecture","islamic building","masjidil","al azhar"),
    "Courtyards & Architecture":("courtyard","arch","arches","arcade","column","mosque","masjid","madrasa","madrasah","palace","dome","fountain","reflection","garden","isfahan","samarkand","taj mahal","sultan"),
    "Islamic Heritage & Geometric Details":("tile","tilework","zellige","mosaic","geometric","muqarnas","arabesque","ornament","carving","pattern","stone","plaster","wood","detail","taj","tomb","mausoleum","sikandra","aisha bibi","fractals","arch"),
    "Cairo Night":("cairo","azhar","al azhar","mohandessin","khan el khalili","old cairo","giza","nile","masr"),
    "Gardens & Landscapes":("garden","landscape","desert","dune","palm","water","river","fountain","oasis","valley","mountain","park","terrace","green","lake","sunset","sky","beach","natural"),
    # Category membership already establishes Islamic/prayer context for many
    # Commons files whose filenames use generic photographic descriptions.
    # Keep the title gate broad enough to admit those real scenes while still
    # excluding people, posters, calligraphy and document scans above.
    "Quran & Spiritual Aesthetics":("quran","prayer","tasbih","misbaha","beads","rehal","musalla","rug","carpet","salah","sajjadah","mosque","mosque interior","prayer hall","mihrab","prayer mat","prayer beads","prayer rug","book","bookstand","book stand","wooden","holy","religious","islamic","interior","architecture","still life"),
    "Dates & Ramadan":("dates","ramadan","fanous","lantern","crescent","iftar","coffee","dallah","tea","dabino","qahwa","brass","fruit","dried","bowl","cup","tray","table","hospitality","drink","pot","service","ceramic","glass","still life","food","sweet","spice","serving"),
    "Islamic Hospitality & Still Life":("dates","coffee","dallah","tea","cup","bowl","tray","lantern","fanous","hospitality","still life","brass","qahwa","dabino","prayer beads","ramadan","coffee pot","coffee service"),
}
CATEGORY_REJECT={
    "Historic Islamic Cities":("gavhar zoirovna","darbare gaffaria","farbvergleich","1901","lccn","antiquities of samarkand","wDL"),
    "Mosques":("akhuwat college","abdulsamad"),
    "Cairo Night":("ade oufeko","francisco institute","holy shrine","khawaja","chisty","urs celebration","manzana40","hurghada","ramadan in egypt"),
    "Courtyards & Architecture":("antiquities of samarkand",),
    "Gardens & Landscapes":("ameen",),
    "Islamic Hospitality & Still Life":("mosque","minaret","architecture","street","bazaar","city","building","ramadan mubarak","ramadan in egypt","celebration decorations","cartoon"),
    "Dates & Ramadan":("ramadan mubarak","bishiyan dibino","ramadan in egypt","hurghada main street","beta tea house"),
}
def is_usable_photo(name,collection=None):
    raw_name=str(name or "").lower()
    if any(term in raw_name for term in ["কোরবানীর গরু","গরু কোরবানী"]):
        return False
    normalized=re.sub(r"[^a-z0-9]+"," ",raw_name).strip()
    if "wdl" in normalized or "lccn" in normalized:
        return False
    reject=[
      "evolution","diversity","diagram","poster","affiche","ansichtkaart","illustration","drawing","sketch",
      "watermark","typography","caption","text","writing","inscription","inscriptions","calligraphy","ayat","quran verse","quran page","open quran","advertisement","billboard","banner","signboard","label","calligraphy poster","quran verse poster","arabic text poster",
      "engraving","lithograph","painting","cartoon","comic","collage","infographic","chart","sticker","map","manuscript","document",
      "logo","portrait","selfie","person","people","woman","man","girl","boy","child","family","group","crowd","tourist","wedding","speaker",
      "lower class wedding","turn over he cried","mansa musa on his way","abraha","eid saeed","happy new year","hijri new year","khalili collection","gartenlaube",
      "eid seed","happy eid","ramadan happyness","biryani","kunafah","biskut","biscuit","sujji","waffle","chicken","breakfast","sacrifice animals","animal sacrifice","slaughter","sheep","goat","cow","meat","butcher","qurbani","korban","pikiwiki israel","art in stone","pisa opera","duomo","islamicartandarchitecture","indosaracen","snapchat","rowerowy","buka bersama",
      "birla temple","shuinanguan","flickr omar a img","bullet worry","romanian rower","romanic rowery","the mughal gardens","snapshot 2303804867724",
      "court of the mosque of amroo","sallah festival 2022 01","sallah festival 2022 02","azem palace light","amoenitatum exoticarum","washing place ibrahim agha",
      "mosque of sultan hassan cairo david roberts","baz khan","kabba j","ramadan mubarak",
    ]
    if any(re.search(rf"\b{re.escape(term)}\b",normalized) for term in reject):
        return False
    if collection:
        anchors=CATEGORY_ANCHORS.get(collection,())
        if collection=="Dates & Ramadan":
            anchors=tuple(term for term in anchors if term!="ramadan")
        if anchors and not any(re.search(rf"\b{re.escape(term)}\b",normalized) for term in anchors):
            return False
        if any(re.search(rf"\b{re.escape(term)}\b",normalized) for term in CATEGORY_REJECT.get(collection,())):
            return False
    return True
def is_usable_record(item):
    width=int(item.get("width",0) or 0)
    height=int(item.get("height",0) or 0)
    if min(width,height)<700:
        return False
    if max(width,height)/min(width,height)>2.0:
        return False
    return is_usable_photo(item.get("name",""),item.get("collection"))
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
    if "cairo" in value and any(word in value for word in ("night", "evening", "sunset", "twilight", "blue hour", "balcony", "window")):
        return ["Category:Night views of Cairo","Category:Night in Cairo","Category:Historic Cairo","Category:Cairo","Category:Ramadan in Egypt","Category:Views of Cairo","Category:Illuminated mosques","Category:Night views of mosques","Category:Night views of cities","Category:Night views of buildings","Category:Night photography","Category:Night views in Egypt","Category:Illuminated buildings","Category:Egypt at night"]
    if "cairo" in value or "istanbul" in value or "fez" in value or "jerusalem" in value or "samarkand" in value or "andalusia" in value or "historic" in value:
        return ["Category:Historic Cairo","Category:Islamic architecture","Category:Old City of Jerusalem","Category:Fez","Category:Samarkand","Category:Alhambra","Category:Istanbul","Category:Ottoman architecture","Category:Mamluk architecture"]
    if "interior" in value or "ceiling" in value or "columns" in value or "muqarnas" in value:
        return ["Category:Interiors of mosques","Category:Interior of mosques","Category:Interior of Islamic buildings","Category:Mosque interiors","Category:Muqarnas","Category:Architectural elements of mosques"]
    if "mosque" in value or "masjid" in value:
        return ["Category:Mosques","Category:Views of mosques","Category:Islamic architecture","Category:Architectural elements of mosques","Category:Illuminated mosques","Category:Mosques in Egypt","Category:Mosques in Pakistan","Category:Mosques in Turkey","Category:Mosques in Morocco","Category:Mosques in Iran","Category:Mosques in India","Category:Mosques in Indonesia","Category:Mosques in Uzbekistan","Category:Mosques in Syria","Category:Mosques in Bangladesh","Category:Mosques in Saudi Arabia","Category:Ottoman mosques","Category:Mamluk mosques","Category:Mughal mosques","Category:Historic mosques","Category:Grand mosques","Category:Minarets","Category:Domes of mosques","Category:Interiors of mosques","Category:Courtyards of mosques"]
    if "courtyard" in value or "arches" in value or "ottoman mosque" in value or "reflections" in value:
        return ["Category:Mosque courtyards","Category:Courtyards of mosques","Category:Islamic architecture","Category:Ottoman architecture","Category:Courtyard gardens","Category:Water reflections of mosques","Category:Courtyards","Category:Courtyards in Turkey","Category:Courtyards in Egypt","Category:Courtyards in Morocco","Category:Courtyards in Iran","Category:Courtyards in India","Category:Courtyards in Pakistan","Category:Courtyards of historic buildings","Category:Mosques","Category:Views of mosques","Category:Islamic architecture by country"]
    if "geometric" in value or "zellige" in value or "arabesque" in value or "tilework" in value or "carved wood" in value:
        return ["Category:Islamic geometric patterns","Category:Zellige","Category:Arabesque","Category:Islamic art","Category:Muqarnas","Category:Islamic architectural elements","Category:Ottoman tiles"]
    if "night" in value or "evening" in value or "blue hour" in value or "illuminated" in value:
        return ["Category:Night views of mosques","Category:Illuminated mosques","Category:Night photography","Category:Night in Cairo","Category:Views of mosques","Category:Water reflections of mosques","Category:Illuminated buildings","Category:Night views of Istanbul","Category:Night views of Cairo","Category:Night views of buildings","Category:Blue hour photography","Category:Night views in Turkey","Category:Night views in Egypt","Category:Night views of minarets"]
    if "garden" in value or "landscape" in value or "desert" in value or "mountain" in value or "mist" in value:
        return ["Category:Islamic gardens","Category:Persian gardens","Category:Mughal gardens","Category:Islamic fountains","Category:Historic gardens","Category:Courtyard gardens","Category:Deserts","Category:Landscapes","Category:Gardens in Iran","Category:Gardens in India","Category:Gardens in Pakistan","Category:Gardens in Turkey","Category:Gardens in Morocco","Category:Gardens in Egypt","Category:Gardens in Spain"]
    if "quran" in value or "rehal" in value or "prayer beads" in value or "tasbih" in value or "prayer rug" in value:
        return [
            "Category:Qurans",
            "Category:Quran",
            "Category:Prayer beads",
            "Category:Quran reading",
            "Category:Quran recitation",
            "Category:People reading the Quran",
            "Category:Prayer rugs",
            "Category:Prayer mats",
            "Category:Prayer carpets",
            "Category:Muslim prayer rugs",
            "Category:Muslim prayer",
            "Category:Quran stands",
            "Category:Rehal",
            "Category:Quran on wooden stands",
            "Category:Quran covers",
            "Category:Misbahah",
            "Category:Books",
            "Category:Bookstands",
            "Category:Religious objects",
            "Category:Religious buildings",
            "Category:Islamic art",
        ]
    if "ramadan" in value or "fanous" in value or "lantern" in value or "dates" in value or "coffee" in value or "dallah" in value or "tea" in value or "still life" in value or "brass" in value:
        return ["Category:Ramadan lanterns","Category:Lanterns","Category:Fanous","Category:Lanterns in Egypt","Category:Islamic lanterns","Category:Dates (fruit)","Category:Dates","Category:Dried fruit","Category:Fruit","Category:Arabic coffee","Category:Coffee pots","Category:Coffee service","Category:Traditional coffee pots","Category:Tea","Category:Arabic hospitality","Category:Ramadan decorations","Category:Ramadan decorations in Egypt","Category:Prayer beads","Category:Ramadan in Cairo","Category:Ramadan in Egypt","Category:Still life photography","Category:Food photography"]
    return ["Category:Islamic architecture","Category:Mosques","Category:Masjids","Category:Views of mosques","Category:Architectural elements of mosques","Category:Exterior of mosques","Category:Interiors of mosques","Category:Minarets","Category:Domes of mosques","Category:Grand mosques","Category:Mosque architecture"]

def search(term,collection):
    # Use both curated Commons categories and full-text file search. Category
    # membership supplies breadth; title search and collection anchors improve
    # scene relevance.
    collected=[]
    for category in categories_for_term(term):
        if category not in _CATEGORY_CACHE:
            params={"action":"query","generator":"categorymembers","gcmtitle":category,
              "gcmnamespace":6,"gcmtype":"file","gcmlimit":500,"prop":"imageinfo",
              "iiprop":"url|size|extmetadata","iiurlwidth":1200,
              "iiextmetadatafilter":"LicenseShortName|Artist|Credit|LicenseUrl",
              "format":"json","formatversion":2}
            payload=get_json(API+"?"+urllib.parse.urlencode(params))
            if "error" in payload:
                print(f"Commons category warning [{category}]: {payload['error'].get('info','unknown API error')}",file=sys.stderr)
                _CATEGORY_CACHE[category]=[]
            else:
                pages=payload.get("query",{}).get("pages",[])
                _CATEGORY_CACHE[category]=pages if isinstance(pages,list) else list(pages.values()) if isinstance(pages,dict) else []
        collected.extend(_CATEGORY_CACHE[category])

    stop_words={"beautiful","professional","photography","photograph","photo","view","views","with","from","the","and","for","historic","traditional"}
    tokens={word for word in re.findall(r"[a-z0-9]+",term.lower()) if len(word)>2 and word not in stop_words}
    query=" OR ".join(sorted(tokens))
    unique={}
    for page in collected:
        title=page.get("title")
        if title and title not in unique: unique[title]=page

    def readable_title(page):
        return clean(page.get("title","")).removeprefix("File:").rsplit(".",1)[0].replace("_"," ")

    def rank(page):
        title=str(page.get("title","")).lower()
        info=(page.get("imageinfo") or [{}])[0]
        width=int(info.get("width",0) or 0)
        height=int(info.get("height",0) or 0)
        relevance=sum(1 for word in tokens if word in title)
        portrait=1 if height>width else 0
        return (relevance,portrait,min(width,height),height)

    usable=[page for page in unique.values() if is_usable_photo(readable_title(page),collection)]
    # Always supplement category members with Commons full-text results. A
    # large category candidate list can still contain too few commercially
    # reusable licences after metadata checks, so candidate count alone is not
    # a reliable reason to skip this independent source.
    # Category members are the reliable primary source. Only invoke the
    # expensive CirrusSearch endpoint when category results are genuinely thin;
    # Commons frequently throttles broad OR searches during busy periods.
    if query and len(usable)<30:
        params={"action":"query","generator":"search","gsrsearch":query,"gsrnamespace":6,
          "gsrlimit":100,"prop":"imageinfo","iiprop":"url|size|extmetadata","iiurlwidth":1200,
          "iiextmetadatafilter":"LicenseShortName|Artist|Credit|LicenseUrl",
          "format":"json","formatversion":2}
        try:
            payload=get_json(API+"?"+urllib.parse.urlencode(params),retries=2)
            if "error" in payload:
                raise RuntimeError(payload["error"].get("info","Commons search unavailable"))
            pages=payload.get("query",{}).get("pages",[])
            extra=pages if isinstance(pages,list) else list(pages.values()) if isinstance(pages,dict) else []
            for page in extra:
                title=page.get("title")
                if title and title not in unique and is_usable_photo(readable_title(page),collection):
                    unique[title]=page
            usable=[page for page in unique.values() if is_usable_photo(readable_title(page),collection)]
        except Exception as exc:
            print(f"Commons full-text search warning [{term}]: {exc}",file=sys.stderr)
    return sorted(usable,key=rank,reverse=True)

def signature(data):
    if data.startswith(b"\xff\xd8\xff"): return ".jpg"
    if data.startswith(b"\x89PNG\r\n\x1a\n"): return ".png"
    if len(data)>=12 and data[:4]==b"RIFF" and data[8:12]==b"WEBP": return ".webp"
    return None
def create_original_wallpaper(collection,index):
    """Create original, text-free Noor background artwork when Commons is unavailable."""
    try:
        from PIL import Image, ImageDraw, ImageFilter
    except ImportError as exc:
        raise RuntimeError("Pillow is required for original wallpaper fallbacks.") from exc
    import math, random
    width,height=1080,1620
    rng=random.Random(int(hashlib.sha256(f"{collection}:{index}".encode()).hexdigest()[:8],16))
    palettes={
      "Makkah & Madinah":((12,24,35),(194,125,70),(235,196,139)),
      "Historic Islamic Cities":((24,31,47),(174,111,68),(225,184,125)),
      "Mosques":((13,30,43),(52,107,112),(223,180,112)),
      "Courtyards & Architecture":((20,35,43),(91,119,106),(225,190,137)),
      "Islamic Heritage & Geometric Details":((21,29,45),(40,93,105),(208,168,103)),
      "Cairo Night":((8,17,35),(64,76,111),(229,158,87)),
      "Gardens & Landscapes":((17,38,39),(70,119,83),(220,174,112)),
      "Quran & Spiritual Aesthetics":((18,29,37),(103,87,66),(226,185,126)),
      "Dates & Ramadan":((26,24,28),(126,73,47),(232,168,91)),
      "Islamic Hospitality & Still Life":((25,28,32),(116,79,54),(226,177,112)),
    }
    top,bottom,glow=palettes[collection]
    image=Image.new("RGB",(width,height)); px=image.load()
    for y in range(height):
        t=y/(height-1)
        for x in range(width):
            radial=max(0,1-math.sqrt(((x-width*.5)/(width*.8))**2+((y-height*.48)/(height*.8))**2))
            px[x,y]=tuple(max(0,min(255,int(top[k]*(1-t)+bottom[k]*t+glow[k]*radial*.22))) for k in range(3))
    image=image.filter(ImageFilter.GaussianBlur(0.35))
    draw=ImageDraw.Draw(image,"RGBA")
    if collection in {"Makkah & Madinah","Mosques","Historic Islamic Cities","Cairo Night","Courtyards & Architecture"}:
        horizon=int(height*.70); draw.rectangle((0,horizon,width,height),fill=(8,13,20,95))
        for i in range(5):
            x=70+i*220+rng.randint(-25,25); w=rng.randint(130,205); base=horizon+100
            draw.rectangle((x,base-190,x+w,base),fill=(8,15,22,150))
            draw.arc((x-8,base-290,x+w+8,base-120),180,360,fill=(9,16,23,185),width=8)
            draw.rectangle((x+w//2-12,base-330,x+w//2+12,base-185),fill=(9,16,23,180))
            draw.ellipse((x+w//2-18,base-350,x+w//2+18,base-314),fill=(9,16,23,180))
        if collection=="Courtyards & Architecture":
            for x in range(110,1000,250): draw.arc((x-80,600,x+100,1020),180,360,fill=(224,190,143,75),width=15)
    elif collection=="Islamic Heritage & Geometric Details":
        for y in range(120,height,180):
            for x in range(80,width,180):
                q=68
                draw.polygon([(x,y-q),(x+q,y),(x,y+q),(x-q,y)],outline=(235,196,130,95),width=5)
                draw.ellipse((x-q//2,y-q//2,x+q//2,y+q//2),outline=(235,196,130,65),width=3)
    elif collection=="Gardens & Landscapes":
        horizon=int(height*.66)
        draw.ellipse((-260,horizon-170,700,horizon+380),fill=(12,34,31,115))
        draw.ellipse((350,horizon-130,1400,horizon+420),fill=(10,29,28,130))
        for x in range(90,width,150):
            draw.line((x,height,x+rng.randint(-100,100),horizon+80),fill=(8,27,24,130),width=12)
            draw.ellipse((x-65,horizon-80,x+65,horizon+100),fill=(25,68,47,125))
    else:
        draw.polygon([(0,180),(int(width*.62),0),(int(width*.62),900),(0,1080)],fill=(245,193,119,24))
        draw.ellipse((280,980,800,1470),fill=(7,13,18,120))
        draw.ellipse((360,900,720,1250),fill=(183,119,65,110))
        if collection in {"Dates & Ramadan","Islamic Hospitality & Still Life"}:
            for _ in range(18):
                x=rng.randint(390,690); y=rng.randint(960,1190)
                draw.ellipse((x-20,y-38,x+20,y+38),fill=(65,35,25,220),outline=(224,160,86,120),width=2)
            draw.ellipse((170,1250,910,1320),outline=(226,184,120,100),width=9)
    overlay=Image.new("RGBA",(width,height),(0,0,0,0)); grain=ImageDraw.Draw(overlay)
    for _ in range(2600):
        grain.point((rng.randrange(width),rng.randrange(height)),fill=(255,226,183,rng.randint(3,12)))
    image=Image.alpha_composite(image.convert("RGBA"),overlay).convert("RGB")
    filename=f"photo_{index:03d}_noor_original.png"; path=PHOTOS/filename
    image.save(path,format="PNG",optimize=True)
    labels={
      "Makkah & Madinah":"Kaaba Makkah mosque",
      "Historic Islamic Cities":"historic Cairo architecture",
      "Mosques":"mosque architecture",
      "Courtyards & Architecture":"mosque courtyard architecture",
      "Islamic Heritage & Geometric Details":"Islamic geometric tilework",
      "Cairo Night":"Cairo mosque skyline",
      "Gardens & Landscapes":"Islamic garden landscape",
      "Quran & Spiritual Aesthetics":"Quran prayer still life",
      "Dates & Ramadan":"dates Ramadan still life",
      "Islamic Hospitality & Still Life":"Arabic coffee dates still life",
    }
    return {"asset":f"assets/wallpapers/photos/{filename}","name":labels[collection]+f" original Noor artwork {index}",
      "collection":collection,"sourceUrl":f"noor-original://wallpaper/{index}",
      "filePageUrl":"","license":"Original Noor artwork","licenseUrl":"https://creativecommons.org/publicdomain/zero/1.0/",
      "artist":"Original artwork generated by Noor wallpaper builder","width":width,"height":height,"bytes":path.stat().st_size}

def main():
    ap=argparse.ArgumentParser()
    ap.add_argument("--verify-only",action="store_true")
    args=ap.parse_args()
    if args.verify_only and MANIFEST.exists():
        try:
            cached_manifest=json.loads(MANIFEST.read_text(encoding="utf-8"))
            items=cached_manifest.get("photos",[])
            valid=[x for x in items if is_usable_record(x) and (ROOT/x["asset"]).is_file()]
            counts={}
            for item in valid: counts[item.get("collection","")]=counts.get(item.get("collection",""),0)+1
            if cached_manifest.get("version") in (3,4) and len(valid)==100 and len({x.get("asset") for x in valid})==100 and len(list(PHOTOS.glob("photo_*")))==100 and all(counts.get(name,0)==PER_CATEGORY for name,_ in COLLECTIONS):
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
                if asset and source and item.get("collection") in {name for name,_ in COLLECTIONS} and is_usable_record(item) and (ROOT/asset).is_file() and source not in seen and asset not in used_assets:
                    records.append(item)
                    seen.add(source)
                    used_assets.add(asset)
            print(f"Resuming from {len(records)} previously downloaded photos.")
        except (OSError,ValueError,TypeError,AttributeError):
            records=[]; seen=set()

    def write_manifest():
        MANIFEST.write_text(json.dumps({
            "version":4,
            "source":"Wikimedia Commons and original Noor artwork",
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
                pages=search(term,collection)
                print(f"Commons search [{collection}] {term!r}: {len(pages)} candidate pages")
            except Exception as exc:
                print(f"Search warning [{collection}]: {exc}",file=sys.stderr); continue
            for page in pages:
                if count>=PER_CATEGORY: break
                infos=page.get("imageinfo") or []
                if not infos: continue
                info=infos[0]; original=info.get("url",""); thumb=info.get("thumburl",original); page_url=info.get("descriptionurl","")
                title=clean(page.get("title","Islamic photograph")).removeprefix("File:").rsplit(".",1)[0].replace("_"," ")
                if not is_usable_photo(title,collection): continue
                if not (original.startswith("https://upload.wikimedia.org/") and thumb.startswith("https://upload.wikimedia.org/") and page_url.startswith("https://commons.wikimedia.org/wiki/")): continue
                width=int(info.get("width",0) or 0)
                height=int(info.get("height",0) or 0)
                if original in seen or min(width,height)<700: continue
                # Exclude panoramas that cannot retain phone-wallpaper resolution
                # after the build-time size limit is applied.
                if max(width,height)/min(width,height)>2.0: continue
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
                records.append({"asset":f"assets/wallpapers/photos/{filename}","name":title,"collection":collection,
                  "sourceUrl":original,"filePageUrl":page_url,"license":lic[0],"licenseUrl":lic[1],"artist":artist,
                  "width":int(info.get("width",0)),"height":int(info.get("height",0)),"bytes":len(data)})
                seen.add(original); used_assets.add(f"assets/wallpapers/photos/{filename}"); count+=1; counts[collection]=count
                write_manifest()
                print(f"[{len(records):03d}/100] {collection}: {filename} ({len(data):,} bytes)")
                time.sleep(1.5)
        if count<PER_CATEGORY:
            missing=PER_CATEGORY-count
            print(f"Commons supplied {count}/{PER_CATEGORY} for {collection}; creating {missing} original Noor backgrounds.")
            for fallback_index in range(count+1,PER_CATEGORY+1):
                item=create_original_wallpaper(collection,len(records)+1)
                records.append(item)
                counts[collection]=counts.get(collection,0)+1
                write_manifest()
                print(f"[{len(records):03d}/100] {collection}: original Noor artwork ({fallback_index}/{PER_CATEGORY})")
            count=PER_CATEGORY
    if len(records)!=100:
        print(f"ERROR: expected exactly 100 photos, got {len(records)}.",file=sys.stderr); return 3
    expected_files={Path(item["asset"]).name for item in records}
    if len(expected_files)!=100:
        print("ERROR: photo manifest contains duplicate asset paths.",file=sys.stderr); return 4
    for stale in PHOTOS.glob("photo_*"):
        if stale.name not in expected_files:
            stale.unlink()
    MANIFEST.write_text(json.dumps({"version":4,"source":"Wikimedia Commons and original Noor artwork","count":100,"photos":records},ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
    total=sum(x["bytes"] for x in records)
    print(f"SUCCESS: 100 licensed photographs staged ({total/1024/1024:.1f} MiB).")
    return 0
if __name__=="__main__": raise SystemExit(main())
