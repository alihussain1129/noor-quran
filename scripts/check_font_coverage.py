#!/usr/bin/env python3
"""Lists characters used by the Tanzil text that the font has no glyph for."""
import sys, unicodedata
from collections import Counter
from fontTools.ttLib import TTFont

text_path = sys.argv[1] if len(sys.argv) > 1 else 'assets/quran/quran-uthmani.txt'
font_path = sys.argv[2] if len(sys.argv) > 2 else 'assets/fonts/NotoNaskhArabic.ttf'

cmap = TTFont(font_path).getBestCmap()
used = Counter()
for line in open(text_path, encoding='utf-8'):
    line = line.rstrip('\n')
    if not line or line.startswith('#'):
        continue
    parts = line.split('|', 2)
    if len(parts) != 3:
        continue
    used.update(parts[2])

missing = {c: n for c, n in used.items() if ord(c) not in cmap and c != ' '}
print(f'{len(used)} distinct characters used, {len(missing)} without a glyph')
for c, n in sorted(missing.items(), key=lambda kv: ord(kv[0])):
    print(f'  U+{ord(c):04X} {unicodedata.name(c, "?")}  x{n}')
sys.exit(1 if missing else 0)
