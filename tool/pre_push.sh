#!/usr/bin/env bash
set -e
cd "$(git rev-parse --show-toplevel)"
echo "== tracked backups or secrets"
BAD=$(git ls-files | grep -E '\.bak($|\.)|\.jks$|\.keystore$|key\.properties$|(^|/)\.env' || true)
[ -z "$BAD" ] || { echo "$BAD"; echo "STOP: these must not be tracked"; exit 1; }
echo "== analyze"
flutter analyze --no-fatal-infos
echo "== Flutter tests"
flutter test --reporter expanded
echo "== offline content-tool tests"
python3 -m unittest discover -s tools -p 'test_*.py' -v
echo "pre-push checks passed"
