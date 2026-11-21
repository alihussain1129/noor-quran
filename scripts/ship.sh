#!/usr/bin/env bash
# Usage: bash scripts/ship.sh check            (analyze + tests only)
#        bash scripts/ship.sh full "commit msg" (also commit, build, install)
cd ~/Projects/noor || { echo "STOP: project folder not found"; exit 1; }
MODE="${1:-full}"; MSG="${2:-chore: update}"
fail() { echo; echo "STOP: $1"; exit 1; }

grep -q "assets/quran/quran-uthmani.txt" pubspec.yaml || fail "pubspec.yaml has no Quran asset line"
grep -q "crypto:" pubspec.yaml || fail "crypto package missing. Run: flutter pub add crypto"
grep -q "Migration(2, _v2)" lib/core/database/app_migrations.dart || fail "migration v2 missing"
grep -q "Migration(3," test/core/database/migrations_test.dart || fail "migrations_test.dart was not patched"
grep -q "quranReaderTitle" lib/core/localization/app_en.arb || fail "new strings missing"
[ -s assets/quran/quran-uthmani.txt ] || fail "Quran file missing. Run: bash scripts/fetch_tanzil.sh"

flutter pub get >/dev/null || fail "flutter pub get failed"
flutter gen-l10n >/dev/null 2>&1 || fail "gen-l10n failed"
dart fix --apply >/dev/null 2>&1
dart format lib test >/dev/null

echo "== Analyze =="
flutter analyze 2>&1 | tee /tmp/noor_analyze.log
grep -q "No issues found" /tmp/noor_analyze.log || fail "analyze found problems. Paste /tmp/noor_analyze.log"

echo "== Tests =="
flutter test 2>&1 | tee /tmp/noor_test.log | tail -n 25
grep -q "All tests passed" /tmp/noor_test.log || fail "tests failed. Paste: grep -B2 -A12 'Expected\|EXCEPTION\|Error' /tmp/noor_test.log | head -n 80"

if [ "$MODE" = "check" ]; then echo; echo "CHECK OK"; exit 0; fi

echo "== Commit =="
git add -A
git commit -m "$MSG" || echo "(nothing new to commit)"

echo "== Release build =="
flutter build apk --release 2>&1 | tail -n 8
APK=build/app/outputs/flutter-apk/app-release.apk
[ -f "$APK" ] || fail "APK was not built"

echo "== Install =="
DEV=192.168.1.4:38481
adb devices | grep -q "^$DEV" || DEV=$(adb devices | awk 'NR>1 && $2=="device"{print $1; exit}')
[ -n "$DEV" ] || fail "no phone connected. Run: adb connect 192.168.1.4:<port shown on the phone>, then: bash scripts/ship.sh full"
adb -s "$DEV" install -r "$APK" || fail "install failed. Reconnect with the current port, then run again"
echo; echo "DONE. Open the Quran tab on the phone."
