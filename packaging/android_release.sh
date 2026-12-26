#!/usr/bin/env bash
# Run from a reviewed checkout. No publishing or persistent credentials.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:?Set an absolute keystore path outside the project}"
: "${GODOT_ANDROID_KEYSTORE_RELEASE_USER:?Set the upload alias}"
: "${GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD:?Set the keystore password}"
: "${ANDROID_HOME:?Set Android SDK path}"
test -f "$GODOT_ANDROID_KEYSTORE_RELEASE_PATH"
case "$(realpath "$GODOT_ANDROID_KEYSTORE_RELEASE_PATH")" in
  "$PWD"/*) echo "Keep signing keys outside the checkout" >&2; exit 1;;
esac
[[ "$GODOT_ANDROID_KEYSTORE_RELEASE_PATH" = /* ]]
out="$PWD/build/release"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/project"
git archive HEAD assets scenes scripts project.godot export_presets.cfg | tar -x -C "$work/project"
cd "$work/project"
godot --headless --editor --quit
godot --headless --export-release Android "$work/nomad.apk"
tools=$(find "$ANDROID_HOME/build-tools" -name apksigner | sort -V | tail -1)
cd "$work"
"$tools" verify --print-certs nomad.apk >cert.txt
"${tools%/*}/aapt" dump badging nomad.apk >manifest.txt
grep -F "package: name='mn.bcaju.nomadlife'" manifest.txt
if grep -q application-debuggable manifest.txt; then exit 1; fi
cd "$work/project"
sed -i 's@^gradle_build/use_gradle_build=false@gradle_build/use_gradle_build=true\ngradle_build/export_format=1@' export_presets.cfg
godot --headless --install-android-build-template --export-release Android "$work/nomad.aab"
cd "$work"
unzip -tq nomad.aab
unzip -Z1 nomad.aab >entries.txt
grep -Fx base/manifest/AndroidManifest.xml entries.txt
grep -E '^base/lib/arm64-v8a/.*\.so$' entries.txt
jarsigner -J-Duser.language=en -verify -verbose nomad.aab >verify.txt
grep -F 'jar verified.' verify.txt
if grep -q 'unsigned entries' verify.txt; then exit 1; fi
# Compare both artifacts with the actual alias, including on disposable CI builds.
expected=$(keytool -exportcert -keystore "$GODOT_ANDROID_KEYSTORE_RELEASE_PATH" -alias "$GODOT_ANDROID_KEYSTORE_RELEASE_USER" -storepass:env GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD | sha256sum | cut -d' ' -f1)
grep -Fi "certificate SHA-256 digest: $expected" cert.txt
keytool -J-Duser.language=en -printcert -jarfile nomad.aab | tr -d ':' | grep -Fi "$expected"
sha256sum nomad.apk nomad.aab >SHA256SUMS
mkdir -p "$out"
cp nomad.apk nomad.aab SHA256SUMS "$out/"
