#!/usr/bin/env bash
set -e
cd "$(git rev-parse --show-toplevel)"
echo "== tracked backups or secrets"
BAD=$(git ls-files | grep -E '\.bak($|\.)|\.jks$|\.keystore$|key\.properties$|(^|/)\.env' || true)
[ -z "$BAD" ] || { echo "$BAD"; echo "STOP: these must not be tracked"; exit 1; }
echo "== analyze"
flutter analyze
echo "== tests"
flutter test
echo "pre-push checks passed"
