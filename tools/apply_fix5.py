#!/usr/bin/env python3
"""fix5: manual location button on Prayer + softer Hadith list cards.
All-or-nothing: every anchor must be found exactly once or nothing is written.
Backs up each file first (<name>.<stamp>.bak)."""
import shutil, time
from pathlib import Path

PRAYER = Path("lib/features/prayer/presentation/prayer_screen.dart")
LIST = Path("lib/features/hadith/presentation/hadith_list_screen.dart")

def sub(text, old, new, label):
    if text.count(old) != 1:
        raise SystemExit(f"STOP ({label}): anchor found {text.count(old)} times, expected 1. Nothing changed.")
    return text.replace(old, new)

p = PRAYER.read_text(encoding="utf-8")
p = sub(p, "import '../data/location_service.dart';\n",
        "import '../data/location_service.dart';\nimport 'manual_location_dialog.dart';\n", "prayer import")
p = sub(p, "                      label: Text(l.prayerUseLocation),\n                    ),\n",
"""                      label: Text(l.prayerUseLocation),
                    ),
                    TextButton.icon(
                      onPressed: _busy
                          ? null
                          : () async {
                              final r = await showManualLocationDialog(context);
                              if (r == null || !mounted) return;
                              await ref
                                  .read(prayerSettingsProvider.notifier)
                                  .setLocation(r.$1, r.$2);
                            },
                      icon: const Icon(Icons.edit_location_alt_outlined),
                      label: const Text('Enter location manually'),
                    ),
""", "prayer button")

h = LIST.read_text(encoding="utf-8")
h = sub(h, "      clipBehavior: Clip.antiAlias,\n      child: InkWell(",
"""      elevation: 0,
      color: cs.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: cs.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(""", "list card")
h = sub(h, "                  fontSize: 19,\n                  height: 1.9,",
        "                  fontSize: 21,\n                  height: 2.0,", "list arabic")
h = sub(h, "                const Divider(height: NoorSpacing.md),\n",
"""                const SizedBox(height: NoorSpacing.sm),
                Text(
                  _previewIsUrdu(r) ? 'اردو ترجمہ' : 'English translation',
                  style: TextStyle(
                    color: cs.secondary,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 4),
""", "list divider")

stamp = time.strftime("%Y%m%d-%H%M%S")
for f, t in ((PRAYER, p), (LIST, h)):
    shutil.copy2(f, f.with_name(f"{f.name}.{stamp}.bak"))
    f.write_text(t, encoding="utf-8")
print("fix5 applied; backups end in", stamp + ".bak")
