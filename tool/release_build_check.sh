#!/usr/bin/env bash
# Usage:
#   tool/release_build_check.sh          needs android/key.properties (real release key)
#   tool/release_build_check.sh --local  debug-signed test build, NOT FOR DISTRIBUTION
set -e
cd "$(dirname "$0")/.."
LOCAL=0
[ "$1" = "--local" ] && LOCAL=1
if [ "$LOCAL" = "1" ]; then
  export ALLOW_DEBUG_SIGNING=1
elif [ ! -f android/key.properties ]; then
  echo "No android/key.properties. Use: tool/release_build_check.sh --local"
  echo "(local test build only, not for distribution)"
  exit 1
fi
flutter build apk --release
APK=build/app/outputs/flutter-apk/app-release.apk
[ -f "$APK" ] || { echo "STOP: $APK not found"; exit 1; }
echo "== files that must not be inside the APK"
if unzip -l "$APK" | grep -Ei '\.(db|sqlite|sqlite3)$|fixture'; then
  echo "STOP: database or fixture file inside the APK"; exit 1
fi
SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$HOME/Android/Sdk}}"
AS=$(ls "$SDK"/build-tools/*/apksigner 2>/dev/null | sort | tail -1 || true)
if [ "$LOCAL" = "1" ]; then
  echo
  echo "###############################################"
  echo "#  NOT FOR DISTRIBUTION                       #"
  echo "#  Signed with the debug key. Local test only.#"
  echo "###############################################"
else
  [ -n "$AS" ] || { echo "STOP: apksigner not found, cannot check the signature"; exit 1; }
  "$AS" verify --print-certs "$APK" | grep -qi "Android Debug" \
    && { echo "STOP: signed with the debug key"; exit 1; }
  echo "release check passed"
fi
du -h "$APK" | cut -f1
