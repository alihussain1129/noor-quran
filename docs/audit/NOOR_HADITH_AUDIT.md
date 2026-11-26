# Hadith

**Status key:** READ = I read the code. EXECUTED = I ran it and saw the result. NOT EXAMINED = not looked at. FIXED = changed in this patch, not yet run on a device.

| Item | Status | Notes |
|---|---|---|
| Missing installer | READ, FIXED | Docs said the bundled DB installs on first run, but no code did that. Added `hadith_installer.dart`: copies `assets/hadith/hadith.db` to a temp name, validates it, then renames. Never replaces an existing DB. Wired into `hadithStoreProvider`. `assets/hadith/` added to pubspec. |
| Installer validation | FIXED | Rejects files that are not owner-confirmed (termsConfirmed=true, kind=verified), fail integrity check, or have fewer than 6000 rows. |
| Confirm script | READ, FIXED, EXECUTED | Now backs up first, runs one transaction, verifies from a fresh connection, restores on failure, is idempotent, and replaces the stale licenceNote that told users to review before confirmation. Keeps an earlier acceptance record. |
| Reader and store | READ | Reads only when termsConfirmed is true. Urdu and English stay off without licensed data. |
| Content itself (18 MB DB) | NOT EXAMINED | Not in the zip. |

**To ship Hadith offline** (on your machine):
```bash
cd "$HOME/Projects/noor"
python3 tools/confirm_bukhari_source.py --accept-unlicense
cp content-staging/hadith/hadith.db assets/hadith/hadith.db
```
Existing installs that already have a database keep it. A fresh install gets the bundled one on first open of the Hadith tab.
