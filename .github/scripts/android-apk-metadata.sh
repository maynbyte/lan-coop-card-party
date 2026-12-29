#!/usr/bin/env bash
set -euo pipefail
apk=${1:?APK path}
: "${ANDROID_BUILD_TOOLS:?}"
badging=$("$ANDROID_BUILD_TOOLS/aapt" dump badging "$apk")
line=$(grep '^package: ' <<< "$badging")
package=$(sed -n "s/^package: name='\([^']*\)'.*/\1/p" <<< "$line")
code=$(sed -n "s/.*versionCode='\([^']*\)'.*/\1/p" <<< "$line")
name=$(sed -n "s/.*versionName='\([^']*\)'.*/\1/p" <<< "$line")
[[ "$package" == com.maynbyte.lancoopcardparty ]] || { printf "Unexpected Android application ID: %s\n" "$package" >&2; exit 1; }
[[ "$code" =~ ^[1-9][0-9]*$ && "$name" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo 'Invalid version metadata' >&2; exit 1; }
printf '%s %s %s\n' "$package" "$code" "$name"
