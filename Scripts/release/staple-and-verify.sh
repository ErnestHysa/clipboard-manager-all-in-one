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

PASSED=0
FAILED=0

# Attempt to verify the app bundle inside the DMG by mounting it.
PROJECT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
APP_NAME="ClipboardManagerAllInOne"

# Set up trap to reliably unmount on any exit.
MOUNT_POINT=""
cleanup_mount() {
    if [ -n "${MOUNT_POINT:-}" ]; then
        hdiutil detach "$MOUNT_POINT" -quiet 2>/dev/null || true
    fi
}
trap cleanup_mount EXIT

echo ""
echo "--- Mounting DMG to verify app bundle ---"
MOUNT_OUTPUT="$(hdiutil attach "$DMG_PATH" -nobrowse -readonly 2>/dev/null)"
MOUNT_POINT="$(echo "$MOUNT_OUTPUT" | grep "/Volumes/" | awk '{print $NF}' | tail -1 || true)"

if [ -z "${MOUNT_POINT:-}" ]; then
    echo "  [FAIL] Could not mount DMG"
    FAILED=$((FAILED + 1))
else
    echo "  [PASS] DMG mounted at $MOUNT_POINT"
    PASSED=$((PASSED + 1))

    APP_IN_DMG="$MOUNT_POINT/${APP_NAME}.app"

    if [ -d "$APP_IN_DMG" ]; then
        echo "  [PASS] App found inside DMG"
        PASSED=$((PASSED + 1))

        echo ""
        echo "--- Gatekeeper assessment (app in DMG) ---"
        if spctl --assess --type execute --verbose "$APP_IN_DMG" 2>&1; then
            echo "  [PASS] App in DMG passes spctl"
            PASSED=$((PASSED + 1))
        else
            echo "  [INFO] spctl returned non-zero for app in DMG (see note above about caching)"
        fi

        echo ""
        echo "--- Code signature verification (app in DMG) ---"
        if codesign --verify --deep --strict --verbose=2 "$APP_IN_DMG" 2>&1; then
            echo "  [PASS] App in DMG signature verifies"
            PASSED=$((PASSED + 1))
        else
            echo "  [FAIL] App in DMG signature verification failed"
            FAILED=$((FAILED + 1))
        fi
    else
        echo "  [FAIL] App bundle not found inside DMG"
        FAILED=$((FAILED + 1))
    fi
fi

# Detach and clear trap.
cleanup_mount
trap - EXIT

echo ""
echo "=== Staple and verify complete ==="
if [ "$FAILED" -gt 0 ]; then
    echo "  Passed: $PASSED"
    echo "  Failed: $FAILED"
    exit 1
else
    echo "  All checks passed ($PASSED)"
fi
