#!/bin/bash
set -euo pipefail

# sign-app.sh
#
# Signs the app with a Developer ID Application certificate using Hardened Runtime.
#
# Usage:
#   DEVELOPER_ID_APPLICATION="Developer ID Application: Your Name (TEAMID)" \
#     ./Scripts/release/sign-app.sh [path-to-app]
#
# If no path is given, prefers Release/staging, then .build.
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

# Resolve app path: explicit argument, then staging, then .build.
APP_PATH="${1:-}"
if [ -z "$APP_PATH" ]; then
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
elif [ ! -d "$APP_PATH" ]; then
    echo "ERROR: App path does not exist: $APP_PATH"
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
SIG_DETAILS="$(codesign -dv --verbose=4 "$APP_PATH" 2>&1)"
echo "$SIG_DETAILS"

echo ""
echo "--- Entitlements dump ---"
ENT_DUMP="$(codesign -d --entitlements - "$APP_PATH" 2>/dev/null || true)"
echo "$ENT_DUMP"

echo ""
echo "--- Post-signing audit ---"
FAILURES=0

# Check 1: No get-task-allow (would allow debugger attachment in distribution).
if echo "$ENT_DUMP" | grep -q "com.apple.security.get-task-allow"; then
    echo "  [FAIL] get-task-allow is present (should be absent for distribution)"
    FAILURES=$((FAILURES + 1))
else
    echo "  [PASS] get-task-allow absent"
fi

# Check 2: No network entitlements.
if echo "$ENT_DUMP" | grep -q "com.apple.security.network"; then
    echo "  [FAIL] Network entitlements present (should be absent)"
    FAILURES=$((FAILURES + 1))
else
    echo "  [PASS] No network entitlements"
fi

# Check 3: Hardened runtime is enabled.
if echo "$SIG_DETAILS" | grep -q "flags=0x[0-9a-f]*.*runtime"; then
    echo "  [PASS] Hardened runtime enabled"
else
    echo "  [FAIL] Hardened runtime not detected in signature flags"
    FAILURES=$((FAILURES + 1))
fi

# Check 4: Signature authority is Developer ID Application.
if echo "$SIG_DETAILS" | grep -q "Authority=Developer ID Application"; then
    echo "  [PASS] Authority is Developer ID Application"
else
    echo "  [FAIL] Signature authority is NOT Developer ID Application"
    FAILURES=$((FAILURES + 1))
fi

# Check 5: Timestamp present (secure timestamp).
if echo "$SIG_DETAILS" | grep -q "Timestamp="; then
    echo "  [PASS] Secure timestamp present"
else
    echo "  [FAIL] Secure timestamp not detected"
    FAILURES=$((FAILURES + 1))
fi

if [ "$FAILURES" -gt 0 ]; then
    echo ""
    echo "=== SIGNING AUDIT FAILED ($FAILURES check(s)) ==="
    echo ""
    echo "Recovery:"
    echo "  1. Check that DEVELOPER_ID_APPLICATION matches a valid Developer ID"
    echo "     Application certificate in your login keychain."
    echo "  2. Verify Resources/Entitlements.plist is correct."
    echo "  3. Re-run with: security find-identity -v -p codesigning"
    exit 1
fi

echo ""
echo "=== Signing complete ==="
echo "Signed app: $APP_PATH"
