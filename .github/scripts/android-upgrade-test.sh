#!/usr/bin/env bash
set -euo pipefail
: "${ANDROID_BUILD_TOOLS:?}"
old=${1:?baseline APK}
new=${2:?update APK}
wrong=${3:?wrong-signer APK}
pkg=com.maynbyte.lancoopcardparty
read -r old_pkg old_code old_name < <(bash .github/scripts/android-apk-metadata.sh "$old")
read -r new_pkg new_code new_name < <(bash .github/scripts/android-apk-metadata.sh "$new")
read -r wrong_pkg wrong_code wrong_name < <(bash .github/scripts/android-apk-metadata.sh "$wrong")
[[ "$old_pkg" == "$new_pkg" && "$new_pkg" == "$wrong_pkg" && "$new_code" -gt "$old_code" && "$wrong_code" == "$new_code" ]]
cert() { "$ANDROID_BUILD_TOOLS/apksigner" verify --print-certs "$1" | awk -F ': ' '/^Signer #[0-9]+ certificate SHA-256 digest:/ {print tolower($2)}'; }
[[ "$(cert "$old")" == "$(cert "$new")" && "$(cert "$old")" != "$(cert "$wrong")" ]]
# This script is for a disposable CI emulator only. No uninstall or clearing of installed app data.
adb install "$old"
adb shell "run-as $pkg mkdir -p files"
adb shell "run-as $pkg sh -c 'printf upgrade-data-kept > files/upgrade-test-marker'"
adb install -r "$new"
[[ "$(adb shell "run-as $pkg cat files/upgrade-test-marker" | tr -d '\r')" == upgrade-data-kept ]]
package_info=$(adb shell dumpsys package "$pkg")
grep -q "versionCode=$new_code " <<< "$package_info"
if result=$(adb install -r "$wrong" 2>&1); then
  echo 'ERROR: mismatched signer unexpectedly installed' >&2; exit 1
fi
grep -q 'INSTALL_FAILED_UPDATE_INCOMPATIBLE' <<< "$result"
[[ "$(adb shell "run-as $pkg cat files/upgrade-test-marker" | tr -d '\r')" == upgrade-data-kept ]]
echo 'PASS: same signer upgrades in place and preserves private data; different signer is rejected.'
