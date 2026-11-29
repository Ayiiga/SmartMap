#!/usr/bin/env bash
# Builds a signed APK only; never uploads or publishes it.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:?Set the permanent release keystore path}"
: "${GODOT_ANDROID_KEYSTORE_RELEASE_USER:?Set the key alias}"
: "${GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD:?Set the release key password securely}"
: "${GIGAORBIT_RELEASE_CERT_SHA256:?Set the independently recorded release certificate SHA-256}"
for tool in godot apksigner aapt zipalign sha256sum; do command -v "$tool" >/dev/null; done
test -f "$GODOT_ANDROID_KEYSTORE_RELEASE_PATH"
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$(realpath "$GODOT_ANDROID_KEYSTORE_RELEASE_PATH")"
case "$GODOT_ANDROID_KEYSTORE_RELEASE_PATH" in "$(pwd -P)"/*) echo "Keep release keys outside the project" >&2; exit 1;; esac
export GODOT_ANDROID_KEYSTORE_RELEASE_USER GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
expected="$(printf '%s' "$GIGAORBIT_RELEASE_CERT_SHA256" | tr -d ':' | tr '[:upper:]' '[:lower:]')"
[[ "$expected" =~ ^[0-9a-f]{64}$ ]] || { echo "Invalid certificate fingerprint" >&2; exit 1; }
mkdir -p build
stage="$(mktemp -d "$(pwd)/build/release.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
apk="$stage/GigaOrbit_Production.apk"
godot --headless --editor --path . --quit
godot --headless --path . --export-release "Android Production" "$apk"
test -s "$apk"
unzip -tq "$apk"
zipalign -c 4 "$apk"
certs="$(apksigner verify --verbose --print-certs "$apk")"
actual="$(printf '%s\n' "$certs" | awk -F ': ' '/^Signer #1 certificate SHA-256 digest:/ {print tolower($2)}')"
[[ "$actual" == "$expected" ]] || { echo "Release certificate mismatch" >&2; exit 1; }
badging="$(aapt dump badging "$apk")"
grep -q "^package: name='com.giga3enterprise.gigaorbit'" <<<"$badging"
grep -q "native-code:.*'arm64-v8a'" <<<"$badging"
if aapt dump permissions "$apk" | grep -Eq 'android.permission.(INTERNET|ACCESS_NETWORK_STATE)'; then
  echo "Offline permission policy violated" >&2; exit 1
fi
if grep -q '^application-debuggable' <<<"$badging"; then echo "Debug APK rejected" >&2; exit 1; fi
mv "$apk" build/GigaOrbit_Production.apk
(cd build && sha256sum GigaOrbit_Production.apk > GigaOrbit_Production.apk.sha256)
printf 'Verified release certificate SHA-256: %s\n' "$actual"
echo 'Signed APK verified locally; physical-device qualification and distribution remain separate.'
