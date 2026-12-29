#!/usr/bin/env bash
set -euo pipefail
# Credentials enter through environment variables, never command-line passwords.
unsigned=${1:?unsigned APK}
out=${2:?signed APK}
: "${ANDROID_BUILD_TOOLS:?}" "${ANDROID_KEYSTORE_PATH:?}" "${ANDROID_KEY_ALIAS:?}" "${ANDROID_STORE_PASSWORD:?}" "${ANDROID_KEY_PASSWORD:?}" "${ANDROID_EXPECTED_CERT_SHA256:?}"
[[ "$ANDROID_EXPECTED_CERT_SHA256" =~ ^[a-fA-F0-9]{64}$ ]] || { echo 'Expected certificate fingerprint must be 64 hex characters'; exit 1; }
test -s "$ANDROID_KEYSTORE_PATH"
test "$unsigned" != "$out"
mkdir -p "$(dirname "$out")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
"$ANDROID_BUILD_TOOLS/zipalign" -P 16 -f 4 "$unsigned" "$tmp/aligned.apk"
"$ANDROID_BUILD_TOOLS/apksigner" sign --ks "$ANDROID_KEYSTORE_PATH" --ks-key-alias "$ANDROID_KEY_ALIAS" \
  --ks-pass env:ANDROID_STORE_PASSWORD --key-pass env:ANDROID_KEY_PASSWORD \
  --out "$tmp/signed.apk" "$tmp/aligned.apk"
cert=$("$ANDROID_BUILD_TOOLS/apksigner" verify --print-certs "$tmp/signed.apk" | awk -F ': ' '/^Signer #[0-9]+ certificate SHA-256 digest:/ {print tolower($2)}')
[[ "$cert" == "${ANDROID_EXPECTED_CERT_SHA256,,}" ]] || { echo 'Signing certificate mismatch; refusing to produce an APK'; exit 1; }
"$ANDROID_BUILD_TOOLS/zipalign" -c -P 16 4 "$tmp/signed.apk"
mv "$tmp/signed.apk" "$out"
