#!/usr/bin/env bash
# Build a signed Android release APK for RackRise.
#
# Requirements: Godot 4.4.x editor binary, Godot export templates,
# JDK 17, Android SDK (build-tools 34, platform 34/35, platform-tools).
#
# Environment:
#   GODOT            path to the Godot editor binary (default: godot)
#   ANDROID_SDK_ROOT path to the Android SDK
#   JAVA_HOME        path to JDK 17
#   KEYSTORE         path to the release keystore (default: build/release.keystore)
#   KEYSTORE_USER    keystore alias (default: rackrise)
#   KEYSTORE_PASS    keystore + key password (required for a signed build)
#
# Usage: ./build_android.sh
set -euo pipefail
cd "$(dirname "$0")"

GODOT_BIN="${GODOT:-godot}"
SDK="${ANDROID_SDK_ROOT:-$ANDROID_HOME}"
KEYSTORE="${KEYSTORE:-build/release.keystore}"
KEYSTORE_USER="${KEYSTORE_USER:-rackrise}"
KEYSTORE_PASS="${KEYSTORE_PASS:-}"
OUT="build/RackRise.apk"

if [ -z "$SDK" ] || [ ! -d "$SDK" ]; then
  echo "ERROR: set ANDROID_SDK_ROOT to your Android SDK folder." >&2
  exit 1
fi
if [ -z "${JAVA_HOME:-}" ]; then
  echo "ERROR: set JAVA_HOME to JDK 17." >&2
  exit 1
fi
if [ ! -f "$KEYSTORE" ]; then
  echo "ERROR: keystore not found at $KEYSTORE" >&2
  echo "Create one: see generate_keystore.sh" >&2
  exit 1
fi
if [ -z "$KEYSTORE_PASS" ]; then
  echo "ERROR: set KEYSTORE_PASS." >&2
  exit 1
fi

# Install the Android build template on first run.
if [ ! -f android/build/.gdignore ]; then
  TEMPLATE_DIR="$(ls -d "$HOME"/.local/share/godot/export_templates/*/ 2>/dev/null | tail -1)"
  if [ -n "$TEMPLATE_DIR" ] && [ -f "${TEMPLATE_DIR}android_source.zip" ]; then
    echo "Installing Android build template from $TEMPLATE_DIR"
    mkdir -p android/build
    unzip -q "${TEMPLATE_DIR}android_source.zip" -d android/build
    touch android/build/.gdignore
    VERSION_DIR="$(basename "$TEMPLATE_DIR")"
    printf '%s\n' "$VERSION_DIR" > android/build/version.txt
    printf '%s\n' "$VERSION_DIR" > android/.build_version
  else
    echo "WARNING: android_source.zip not found. Install export templates first." >&2
  fi
fi
# Keep Gradle inside a 4 GB phone-build machine's memory budget.
if [ -f android/build/gradle.properties ]; then
  sed -i 's/^org.gradle.jvmargs=.*/org.gradle.jvmargs=-Xmx1536m -XX:MaxMetaspaceSize=512m -Dfile.encoding=UTF-8/' android/build/gradle.properties 2>/dev/null || true
fi

mkdir -p build
# Import resources (first run generates .godot/, second run is stable).
"$GODOT_BIN" --headless --path . --import >/dev/null 2>&1 || true

export ANDROID_HOME="$SDK"
export ANDROID_SDK_ROOT="$SDK"
export JAVA_HOME
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$KEYSTORE"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER="$KEYSTORE_USER"
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$KEYSTORE_PASS"
export GRADLE_OPTS="${GRADLE_OPTS:--Dorg.gradle.jvmargs=-Xmx1536m}"

"$GODOT_BIN" --headless --path . --export-release "Android" "$OUT"

if [ ! -f "$OUT" ]; then
  echo "ERROR: export did not produce $OUT" >&2
  exit 1
fi

APKSIGNER="$SDK/build-tools/34.0.0/apksigner"
if [ -x "$APKSIGNER" ]; then
  "$APKSIGNER" verify --print-certs "$OUT"
fi
AAPT="$SDK/build-tools/34.0.0/aapt2"
if [ -x "$AAPT" ]; then
  # sed reads all input, so pipefail does not abort the build like head can.
  "$AAPT" dump badging "$OUT" | sed -n '1,8p'
fi
ls -lh "$OUT"
echo "Signed APK ready: $OUT"
