#!/usr/bin/env bash
# build.sh <upstream checkout> <dist dir>: the GitHub edition as horizon-joict-release.apk.
#
# BUILD_SECRETS_FILE (absent on pull requests) is JSON with the release signing key:
#   keystore_b64, keystore_password, key_alias, key_password
# Without it the build signs with a throwaway key: good enough to check that the
# patches compile, never published.
set -euo pipefail
src=$1 dist=$2
recipe=$(cd "$(dirname "$0")" && pwd)
cd "$src"

base=$(tr -d '[:space:]' < "$recipe/base")
level=$(tr -d '[:space:]' < "$recipe/patch-level")
gradle=app/build.gradle.kts

# replace <old> <new>: fails when upstream has changed the line.
replace() {
  [ "$(grep -cF "$1" "$gradle")" = 1 ] || { echo "::error::expected once in $gradle: $1"; exit 1; }
  OLD=$1 NEW=$2 perl -pi -e 's/\Q$ENV{OLD}\E/$ENV{NEW}/' "$gradle"
}
# Its own package, so it installs beside upstream's app, and updates come from this fork only.
replace 'applicationIdSuffix = ".public"' 'applicationIdSuffix = ".joict"'
replace '"app_name", "Horizon Nav")' '"app_name", "Horizon Moto")'
replace '"SELF_UPDATE", "true"' '"SELF_UPDATE", "false"'
# Upstream takes the version from its run number (v1.0.1202 -> code 1302); the patch level goes after it (130201).
export GITHUB_RUN_NUMBER="${base##*.}"
replace 'versionCode = 100 + run' "versionCode = (100 + run) * 100 + $level"
replace 'versionName = "1.0.$run"' "versionName = \"${base#v}-joict$level\""

# Upstream's build script picks up signing.keystore from the project folder.
trap 'rm -f "$src/signing.keystore"' EXIT
if [ -n "${BUILD_SECRETS_FILE:-}" ]; then
  secret() { jq -er --arg k "$1" '.[$k]' "$BUILD_SECRETS_FILE"; }
  secret keystore_b64 | base64 --decode > signing.keystore
  SIGNING_STORE_PASSWORD=$(secret keystore_password)
  SIGNING_KEY_ALIAS=$(secret key_alias)
  SIGNING_KEY_PASSWORD=$(secret key_password)
  publish=true
else
  SIGNING_STORE_PASSWORD=check1 SIGNING_KEY_ALIAS=check SIGNING_KEY_PASSWORD=check1
  keytool -genkeypair -keystore signing.keystore -storepass check1 -keypass check1 -alias check \
    -keyalg RSA -keysize 2048 -validity 1 -dname CN=check >/dev/null
  publish=false
fi
export SIGNING_STORE_PASSWORD SIGNING_KEY_ALIAS SIGNING_KEY_PASSWORD

"$recipe/gradle.sh" :app:assemblePublicRelease --console=plain

apk=app/build/outputs/apk/public/release/app-public-release.apk
test -s "$apk"
tools=$(ls -d "$ANDROID_HOME"/build-tools/* | sort -V | tail -1)
"$tools/apksigner" verify --print-certs "$apk" | grep 'SHA-256'
"$tools/aapt2" dump badging "$apk" | grep -E '^package:|^application-label:'
if [ "$publish" = true ]; then cp "$apk" "$dist/horizon-joict-release.apk"; fi
