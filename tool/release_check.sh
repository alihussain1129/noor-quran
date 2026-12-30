#!/usr/bin/env bash
# One command before a release build: asset gate, analyze, full test suite.
cd "$(dirname "$0")/.." || exit 1

fail=0
summary=()
assets_failed=0

run() {
  local name=$1; shift
  echo; echo "===== $name ====="
  if "$@"; then
    summary+=("PASS  $name")
  else
    summary+=("FAIL  $name")
    fail=1
    [ "$name" = "release assets" ] && assets_failed=1
  fi
}

run "release assets" tool/check_release_assets.sh
run "analyze" flutter analyze --no-fatal-infos
run "Flutter tests" flutter test --reporter expanded
run "offline content-tool tests" python3 -m unittest discover -s tools -p 'test_*.py' -v

echo; echo "===== SUMMARY ====="
printf '%s\n' "${summary[@]}"

if [ -n "$(git status --porcelain)" ]; then
  echo
  echo "WARNING: uncommitted changes are present:"
  git status --short
fi

if [ "$assets_failed" -eq 1 ]; then
  echo
  echo "The asset check fails while uncleared translation .txt files are in"
  echo "assets/content/translations/. That is intended. Move them out, or"
  echo "record a verified licence, before a release build."
fi

if [ "$fail" -eq 0 ]; then
  echo; echo "RELEASE CHECK: OK"
else
  echo; echo "RELEASE CHECK: BLOCKED"
fi
exit "$fail"
