# Noor audit summary (2026-11-26)

**Status key:** READ = I read the code. EXECUTED = I ran it and saw the result. NOT EXAMINED = not looked at. FIXED = changed in this patch, not yet run on a device.

**Environment:** the code was read from `noor-audit.zip` (lib, test, tools, docs, android, pubspec). Flutter and Dart were not installed, so `flutter analyze`, `flutter test` and every device check were NOT EXECUTED. `assets/` and `content-staging/` were not in the zip (NOT EXAMINED); only their file list was seen.

| Area | Result | Detail doc |
|---|---|---|
| Alarms and notifications | 4 defects FIXED, unrun on device | NOOR_ALARMS_AND_NOTIFICATIONS_AUDIT.md |
| Backup and restore | 4 defects FIXED, 1 risk open | NOOR_BACKUP_RESTORE_AUDIT.md |
| Hadith | installer added (FIXED), confirm script rewritten (FIXED, EXECUTED in Python) | NOOR_HADITH_AUDIT.md |
| Content completeness | Tafseer and Dua corpora missing | NOOR_CONTENT_COMPLETENESS_AUDIT.md |
| Prayer and location | gaps, nothing changed | NOOR_PRAYER_LOCATION_AUDIT.md |
| Tests | Python 11/11 pass; Dart tests written, unrun | NOOR_TEST_RESULTS.md |
| Release | not ready | NOOR_RELEASE_READINESS.md |
