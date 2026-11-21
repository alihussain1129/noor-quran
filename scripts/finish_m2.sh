#!/usr/bin/env bash
# Runs the M2 checks, tests, commit, build and install. Stops at the first problem.
cd ~/Projects/noor || { echo "STOP: ~/Projects/noor not found"; exit 1; }

fail() { echo; echo "STOP: $1"; exit 1; }

echo "== 1. Check files =="
for f in lib/core/database/app_database.dart \
         lib/core/database/app_migrations.dart \
         lib/core/database/migration.dart \
         lib/core/content/content_models.dart \
         lib/core/content/content_registry_repository.dart \
         lib/core/content/registry_seed.dart \
         lib/core/content/content_providers.dart \
         lib/features/more/presentation/sources_screen.dart \
         test/core/database/migrations_test.dart \
         test/core/content/registry_test.dart \
         test/features/sources_screen_test.dart; do
  [ -f "$f" ] || fail "missing file $f. Re-run the M2 step that creates it."
done

echo "== 2. Check dependencies and patches =="
grep -q "sqflite:" pubspec.yaml || fail "sqflite is not in pubspec.yaml. Run: flutter pub add sqflite path"
grep -q "sqflite_common_ffi" pubspec.yaml || fail "sqflite_common_ffi is not in pubspec.yaml. Run: flutter pub add --dev sqflite_common_ffi"
grep -q "/more/sources" lib/features/more/presentation/more_screen.dart \
  || fail "more_screen.dart was not patched. Send me lib/features/more/presentation/more_screen.dart"
grep -q "sources" lib/app/router.dart || fail "router.dart has no sources route"
grep -q "seedContentRegistry" lib/main.dart || fail "main.dart does not seed the registry"
ls /usr/include/sqlite3.h >/dev/null 2>&1 || fail "libsqlite3-dev missing. Run: sudo apt install -y libsqlite3-dev"

echo "== 3. Get packages, l10n, format =="
flutter pub get || fail "flutter pub get failed"
flutter gen-l10n || fail "gen-l10n failed"
dart format lib test >/dev/null

echo "== 4. Analyze =="
flutter analyze 2>&1 | tee /tmp/noor_analyze.log
grep -q "No issues found" /tmp/noor_analyze.log || fail "analyze found problems. Paste /tmp/noor_analyze.log"

echo "== 5. Tests =="
flutter test 2>&1 | tee /tmp/noor_test.log | tail -n 30
grep -q "All tests passed" /tmp/noor_test.log || fail "tests failed. Paste: tail -n 60 /tmp/noor_test.log"

echo "== 6. Commit =="
git add -A
git commit -m "feat(m2): sqlite foundation, migrations, content/licence registry, sources screen" \
  || echo "(nothing new to commit)"

echo "== 7. Release build =="
flutter build apk --release 2>&1 | tail -n 15
APK=build/app/outputs/flutter-apk/app-release.apk
[ -f "$APK" ] || fail "APK was not built"

echo "== 8. Install on phone =="
adb devices
if adb -s 192.168.1.4:38481 install -r "$APK"; then
  echo
  echo "DONE. On the phone open: More > Content sources & licences"
  echo "Expect 3 cards, all 'Licence pending', Unknown permissions, red 'Not cleared for bundling'."
else
  echo
  echo "APK is built but the install failed (port probably changed)."
  echo "Read IP:Port on the phone's Wireless debugging screen, then run:"
  echo "  adb connect 192.168.1.4:<port>"
  echo "  adb -s 192.168.1.4:<port> install -r ~/Projects/noor/$APK"
fi
