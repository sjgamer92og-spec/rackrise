#!/usr/bin/env bash
# Create the release keystore for RackRise. Keep the file and password private.
#   KEYSTORE_PASS=... ./generate_keystore.sh
set -euo pipefail
cd "$(dirname "$0")"
KEYSTORE="${KEYSTORE:-build/release.keystore}"
ALIAS="${KEYSTORE_USER:-rackrise}"
PASS="${KEYSTORE_PASS:?Set KEYSTORE_PASS (12+ characters)}"
if [ -f "$KEYSTORE" ]; then
  echo "Keystore already exists: $KEYSTORE"
  exit 0
fi
mkdir -p build
KEYTOOL="${KEYTOOL:-keytool}"
if [ -n "${JAVA_HOME:-}" ] && [ -x "$JAVA_HOME/bin/keytool" ]; then
  KEYTOOL="$JAVA_HOME/bin/keytool"
fi
"$KEYTOOL" -genkeypair -v \
  -keystore "$KEYSTORE" \
  -alias "$ALIAS" \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -storetype PKCS12 \
  -storepass "$PASS" -keypass "$PASS" \
  -dname "CN=RackRise, OU=Games, O=RackRise, L=Karachi, C=PK"
echo "Keystore created: $KEYSTORE"
