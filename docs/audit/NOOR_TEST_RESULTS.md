# Test results

**Status key:** READ = I read the code. EXECUTED = I ran it and saw the result. NOT EXAMINED = not looked at. FIXED = changed in this patch, not yet run on a device.

## EXECUTED in this session
| Command | Result |
|---|---|
| `python3 tools/test_confirm_bukhari_source.py` | 5 tests, OK |
| `python3 tools/test_build_bukhari_db.py` | 6 tests, OK |

## Written, NOT EXECUTED (no Dart/Flutter here)
- `test/core/backup/prune_recovery_snapshots_test.dart` (4 tests)
- `test/features/hadith_installer_test.dart` (5 tests)

## NOT EXAMINED
`flutter analyze`, `flutter test`, Android build, device checks. Run:
```bash
flutter analyze && flutter test && flutter build apk --debug
```
Paste the real output here before release.

## EXECUTED by owner on 2026-11-26 (Pop!_OS)
| Command | Result |
|---|---|
| `flutter analyze` | No issues found |
| `flutter test` | 623 passed, 2 skipped, none failed |
| `flutter build apk --debug` | Built app-debug.apk (built before the Hadith database was copied into assets) |
| `python3 tools/confirm_bukhari_source.py --accept-unlicense` | 7580 records confirmed |
| Hadith database hash after confirm | 7349ecb6b32039c518a1d53a2b6bc7691f8693a3b6cbd96ebe3f0158f8f4fa2c |

Still NOT EXAMINED: any run on a real phone.
