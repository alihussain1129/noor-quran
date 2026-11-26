# Backup and restore

**Status key:** READ = I read the code. EXECUTED = I ran it and saw the result. NOT EXAMINED = not looked at. FIXED = changed in this patch, not yet run on a device.

| Item | Status | Notes |
|---|---|---|
| Archive format (backup_archive.dart) | READ | JSON with base64 entries; limits 64 MB per entry, 128 MB total. Covered by backup_archive_test.dart (not run here). |
| Encryption (MainActivity.kt) | READ | PBKDF2-SHA256, 310k rounds, AES-GCM, header authenticated as AAD. Design is sound. |
| Work on the UI thread | READ, FIXED | Key derivation and file copy blocked the main thread (ANR risk). Now on a background thread; result returned on the UI thread. |
| Saved file never checked | READ, FIXED | After saving, the file is read back, authenticated and its SHA-256 compared to the source. On failure the saved file is deleted and an error shown. |
| Error messages | READ, FIXED | Wrong password and truncated file now give plain messages. |
| Recovery snapshots never pruned | READ, FIXED | New `NoorBackupService.pruneRecoverySnapshots` keeps the newest 2 after a good restore; failures in pruning cannot undo a restore. Test written (unrun). |
| Large backups | READ, OPEN RISK | Whole archive is one in-memory base64 string, and GCM streams may buffer on Android. A big database could run out of memory. Not measured: databases were not in the zip. |
| Restore, rollback, interrupted-restore tests | READ | No tests exist for these. |
| Startup recovery failure (main.dart:34-39) | READ, OPEN | `rethrow` means a failed recovery crash-loops with no explanation. Needs an error screen. |
| android:allowBackup | READ, OPEN | Unset, so it defaults to true. Google auto-backup may copy the database and settings. Owner decision needed. |
