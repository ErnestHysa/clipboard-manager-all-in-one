#!/bin/bash
set -euo pipefail

# sign-app.sh
#
# Signs the app with a Developer ID Application certificate using Hardened Runtime.
#
# Requires the environment variable DEVELOPER_ID_APPLICATION, e.g.:
#   export DEVELOPER_ID_APPLICATION="Developer ID Application: Your Name (TEAMID)"
#
# The certificate must be installed in your login keychain.
# This script never hardcodes or prints the certificate name or any credentials.
#
# Note on --deep: This app bundle is self-contained with no nested frameworks,
# helpers, or plug-ins, so --deep is acceptable here. For complex apps with
# embedded code items, sign each nested item explicitly (innermost first) instead
# of relying on --deep.

if [ -z "${DEVELOPER_ID_APPLICATION:-}" ]; then
    echo "ERROR: DEVELOPER_ID_APPLICATION is not set."
    echo "Set it to your Developer ID Application certificate name:"
    echo '  export DEVELOPER_ID_APPLICATION="Developer ID Application: Your Name (TEAMID)"'
    exit 1
fi

PROJECT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
APP_NAME="ClipboardManagerAllInOne"
ENTITLEMENTS="$PROJECT_DIR/Resources/Entitlements.plist"

# Prefer the release staging copy; fall back to .build output.
STAGING_APP="$PROJECT_DIR/Release/staging/${APP_NAME}.app"
BUILD_APP="$PROJECT_DIR/.build/${APP_NAME}.app"

if [ -d "$STAGING_APP" ]; then
    APP_PATH="$STAGING_APP"
elif [ -d "$BUILD_APP" ]; then
    APP_PATH="$BUILD_APP"
else
    echo "ERROR: No app bundle found in Release/staging or .build."
    echo "Run ./Scripts/release/build-release.sh or ./Scripts/build-app.sh first."
    exit 1
fi

if [ ! -f "$ENTITLEMENTS" ]; then
    echo "ERROR: Entitlements file not found at $ENTITLEMENTS"
    exit 1
fi

# Verify a Developer ID Application certificate exists in the keychain.
if ! security find-identity -v -p codesigning 2>/dev/null | grep -q "Developer ID Application"; then
    echo "ERROR: No 'Developer ID Application' certificate found in the keychain."
    echo "Install the certificate from your Apple Developer account, then retry."
    exit 1
fi

echo "=== Signing app ==="
echo "App:         $APP_PATH"
echo "Entitlements: $ENTITLEMENTS"
echo ""

codesign --force --deep --options runtime --timestamp \
    --entitlements "$ENTITLEMENTS" \
    --sign "$DEVELOPER_ID_APPLICATION" \
    "$APP_PATH"

echo ""
echo "--- Verifying signature (strict) ---"
codesign --verify --deep --strict --verbose=2 "$APP_PATH"
echo ""

echo "--- Code signing details ---"
codesign -dv --verbose=4 "$APP_PATH" 2>&1

echo ""
echo "=== Signing complete ==="
echo "Signed app: $APP_PATH"
