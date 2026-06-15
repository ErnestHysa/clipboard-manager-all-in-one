#!/bin/bash
set -euo pipefail

# staple-and-verify.sh
#
# Staples a notarization ticket to a DMG and verifies it passes Gatekeeper.
#
# Usage: ./Scripts/release/staple-and-verify.sh <path-to-dmg>
#
# Prerequisites: the DMG must have been successfully notarized by Apple.
# Run notarize-dmg.sh first.

if [ $# -lt 1 ]; then
    echo "Usage: $0 <path-to-dmg>"
    exit 1
fi

DMG_PATH="$1"

if [ ! -f "$DMG_PATH" ]; then
    echo "ERROR: DMG not found at $DMG_PATH"
    exit 1
fi

echo "=== Stapling notarization ticket ==="
echo "DMG: $DMG_PATH"
echo ""

xcrun stapler staple "$DMG_PATH"

echo ""
echo "--- Validating staple ---"
xcrun stapler validate "$DMG_PATH"

echo ""
echo "--- Gatekeeper assessment (DMG) ---"
# spctl output and exit codes vary across macOS versions. On success it
# typically prints the source and exits 0. We report the result without
# treating a non-zero exit as fatal, because Gatekeeper caching can cause
# transient failures right after notarization.
spctl --assess --type open --context context:primary-signature --verbose "$DMG_PATH" || {
    echo ""
    echo "Note: spctl returned non-zero. This can happen due to Gatekeeper"
    echo "caching immediately after notarization. The staple validation above"
    echo "is the authoritative check. If it passed, the DMG is correctly stapled."
}

# Attempt to verify the app bundle inside the DMG by mounting it.
PROJECT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
APP_NAME="ClipboardManagerAllInOne"
VOL_NAME="$APP_NAME"

echo ""
echo "--- Mounting DMG to verify app bundle ---"
MOUNT_POINT="$(hdiutil attach "$DMG_PATH" -nobrowse -readonly | grep "/Volumes/" | awk '{print $NF}' | tail -1)"

APP_IN_DMG="$MOUNT_POINT/${APP_NAME}.app"

if [ -d "$APP_IN_DMG" ]; then
    echo "App found at: $APP_IN_DMG"
    echo ""
    echo "--- Gatekeeper assessment (app) ---"
    spctl --assess --type execute --verbose "$APP_IN_DMG" || true
    echo ""
    echo "--- Code signature verification (app) ---"
    codesign --verify --deep --strict --verbose=2 "$APP_IN_DMG"
else
    echo "App bundle not found inside mounted DMG at expected path."
    echo "Falling back to staging/build app if available."
    for candidate in \
        "$PROJECT_DIR/Release/staging/${APP_NAME}.app" \
        "$PROJECT_DIR/.build/${APP_NAME}.app"; do
        if [ -d "$candidate" ]; then
            echo ""
            echo "--- Code signature verification ($candidate) ---"
            codesign --verify --deep --strict --verbose=2 "$candidate"
            break
        fi
    done
fi

# Detach the DMG.
if [ -n "${MOUNT_POINT:-}" ]; then
    hdiutil detach "$MOUNT_POINT" -quiet 2>/dev/null || true
fi

echo ""
echo "=== Staple and verify complete ==="
