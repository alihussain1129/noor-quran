#!/usr/bin/env python3
"""Turn the downloaded QuranEnc SQLite files into app assets.

Text and footnotes are copied exactly as QuranEnc gives them. The version
comes from QuranEnc's own API listing. Run from ~/Projects/noor.
"""
import datetime, hashlib, json, os, pathlib, re, sqlite3, subprocess, sys

SRC = pathlib.Path(os.path.expanduser('~/noor_data/quranenc'))
OUT = pathlib.Path('assets/content/quranenc')
PACKS = [
    # key, language, translator, title as shown on quranenc.com
    ('urdu_junagarhi', 'ur', 'Muhammad Junagarhi',
     'Urdu Translation - Muhammad Junagarhi'),
    ('english_saheeh', 'en', 'Noor International Center',
     'English Translation - Noor International Center'),
]
PUBLISHER = 'QuranEnc.com (Encyclopedia of the Noble Quran)'

def api_list(lang):
    url = 'https://quranenc.com/api/v1/translations/list/' + lang
    raw = subprocess.run(['curl', '-sSfL', url], check=True,
                         capture_output=True).stdout
    (SRC / ('list_%s.json' % lang)).write_bytes(raw)
    return json.loads(raw)['translations']

def tanzil_en():
    p = pathlib.Path('assets/content/translations/en.sahih.txt')
    d = {}
    if p.exists():
        for line in p.read_text(encoding='utf-8').splitlines():
            if line and not line.startswith('#'):
                s, a, t = line.split('|', 2)
                d[(int(s), int(a))] = t
    return d

OUT.mkdir(parents=True, exist_ok=True)
manifest = []
for key, lang, translator, title in PACKS:
    entry = next((e for e in api_list(lang) if e.get('key') == key), None)
    if not entry or not entry.get('version'):
        sys.exit('STOP: no version for %s in the QuranEnc listing' % key)
    c = sqlite3.connect(SRC / (key + '.sqlite'))
    rows = [[s, a, t, f] for s, a, t, f in c.execute(
        'select sura, aya, translation, footnotes from translations '
        'order by sura, aya')]
    c.close()
    if len(rows) != 6236:
        sys.exit('STOP: %s has %d rows' % (key, len(rows)))
    meta = {
        'id': 'quranenc.' + key,
        'key': key,
        'source_id': 'quranenc_' + key,
        'language': lang,
        'direction': entry.get('direction') or ('rtl' if lang == 'ur' else 'ltr'),
        'title': entry.get('title') or title,
        'translator': translator,
        'publisher': PUBLISHER,
        'version': str(entry['version']),
        'source_url': 'https://quranenc.com/en/browse/' + key,
        'terms_url': 'https://quranenc.com/en/browse/' + key,
        'download_url': 'https://quranenc.com/downloads/sqlite/%s.zip' % key,
        'retrieved_on': datetime.date.today().isoformat(),
        'zip_sha256': hashlib.sha256((SRC / (key + '.zip')).read_bytes()).hexdigest(),
        'api_entry': entry,
    }
    data = json.dumps({'meta': meta, 'rows': rows}, ensure_ascii=False,
                      separators=(',', ':')).encode('utf-8')
    name = key + '.json'
    (OUT / name).write_bytes(data)
    manifest.append({'id': meta['id'], 'file': name,
                     'sha256': hashlib.sha256(data).hexdigest()})
    withn = sum(1 for r in rows if r[3])
    print('%s: version %s, %d rows, %d with footnotes, %d KB' %
          (key, meta['version'], len(rows), withn, len(data) // 1024))
    if key == 'english_saheeh':
        old = tanzil_en()
        strip = lambda t: re.sub(r'\[\d+\]', '', re.sub(r'^\(\d+\)\s*', '', t)).strip()
        same = sum(1 for s, a, t, f in rows if old.get((s, a), '').strip() == strip(t))
        print('  info: %d of 6236 verses equal your Tanzil en.sahih after '
              'removing the "(n)" prefix and [n] markers' % same)
(OUT / 'manifest.json').write_text(
    json.dumps({'packs': manifest}, indent=1), encoding='utf-8')
