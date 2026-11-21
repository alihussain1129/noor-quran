#!/usr/bin/env bash
# Run before any release build. Fails while uncleared translation files are
# still in the assets folder.
files=$(find assets/content/translations -name '*.txt' 2>/dev/null)
if [ -n "$files" ]; then
  echo "BLOCKED: uncleared translation files are present:"
  echo "$files"
  exit 1
fi
echo "OK: no translation pack files in assets."
