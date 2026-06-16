#!/bin/bash
set -euo pipefail

# create-signed-release.sh
#
# End-to-end signed alpha release flow.
#
# Runs tests, builds release, signs the staged app, creates DMG, submits for
# notarization (if credentials available), staples and verifies, and generates
# a release manifest.
#
# Credential behavior:
#   - Developer ID Application certificate required for signing.
#   - Notarization credentials (NOTARY_PROFILE or APPLE_ID+TEAM_ID+APP_SPECIFIC_PASSWORD)
#     are optional. If absent:
#       - ALLOW_UNNOTARIZED_ALPHA=1 permits a signed-but-not-notarized artifact.
#       - Otherwise the script stops with configuration instructions.
#   - This script never silently produces a release-looking unsigned artifact.
#
# Usage:
#   export DEVELOPER_ID_APPLICATION="Developer ID Application: Your Name (TEAMID)"
#   ./Scripts/release/create-signed-release.sh
#
#   # With notarization:
#   export NOTARY_PROFILE="your-profile-name"
#   ./Scripts/release/create-signed-release.sh
#
#   # Without notarization (signed DMG only):
#   ALLOW_UNNOTARIZED_ALPHA=1 ./Scripts/release/create-signed-release.sh

PROJECT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
APP_NAME="ClipboardManagerAllInOne"
RELEASE_DIR="$PROJECT_DIR/Release"
SCRIPTS_DIR="$PROJECT_DIR/Scripts/release"

echo "================================================"
echo "  Signed Alpha Release — $APP_NAME"
echo "================================================"
echo ""

# -----------------------------------------------------------------------
# Step 1: Confirm clean git state (warn, don't fail, for alpha).
# -----------------------------------------------------------------------
echo "--- Step 1: Git state ---"
GIT_DIRTY=""
# || true prevents set -e from killing the script if git is unavailable.
if [ -n "$(git -C "$PROJECT_DIR" status --porcelain 2>/dev/null || true)" ]; then
    GIT_DIRTY="dirty"
    echo "WARNING: Git working tree is dirty. Release will include uncommitted changes."
else
    echo "Git working tree is clean."
fi

# -----------------------------------------------------------------------
# Step 2: Run tests.
# -----------------------------------------------------------------------
echo ""
echo "--- Step 2: Run tests ---"
cd "$PROJECT_DIR"
swift test

# -----------------------------------------------------------------------
# Step 3: Build release (unsigned, stages to Release/staging).
# -----------------------------------------------------------------------
echo ""
echo "--- Step 3: Build release ---"
"$SCRIPTS_DIR/build-release.sh"

# -----------------------------------------------------------------------
# Step 4: Sign app.
# -----------------------------------------------------------------------
echo ""
echo "--- Step 4: Sign app ---"
if [ -z "${DEVELOPER_ID_APPLICATION:-}" ]; then
    echo ""
    echo "ERROR: DEVELOPER_ID_APPLICATION is not set."
    echo ""
    echo "To create a signed release, you need a Developer ID Application certificate."
    echo "Set the environment variable:"
    echo '  export DEVELOPER_ID_APPLICATION="Developer ID Application: Your Name (TEAMID)"'
    echo ""
    echo "If you only need a local unsigned build, use:"
    echo "  ./Scripts/build-app.sh"
    echo "  ./Scripts/install-local-qa.sh"
    exit 1
fi
"$SCRIPTS_DIR/sign-app.sh"

# -----------------------------------------------------------------------
# Step 5: Create DMG.
# -----------------------------------------------------------------------
echo ""
echo "--- Step 5: Create DMG ---"
"$SCRIPTS_DIR/make-dmg.sh"

# Find the DMG that was just created.
DMG_PATH=""
for candidate in "$RELEASE_DIR"/ClipboardManagerAllInOne-*.dmg; do
    if [ -f "$candidate" ]; then
        DMG_PATH="$candidate"
        break
    fi
done

if [ -z "$DMG_PATH" ] || [ ! -f "$DMG_PATH" ]; then
    echo "ERROR: Could not find created DMG in $RELEASE_DIR"
    exit 1
fi

echo ""
echo "DMG created: $DMG_PATH"

# -----------------------------------------------------------------------
# Step 6: Notarize (optional, credential-gated).
# -----------------------------------------------------------------------
echo ""
echo "--- Step 6: Notarize ---"

NOTARIZATION_DONE=0
NOTARIZATION_STATUS="not_submitted"

if [ -n "${NOTARY_PROFILE:-}" ] || { [ -n "${APPLE_ID:-}" ] && [ -n "${TEAM_ID:-}" ] && [ -n "${APP_SPECIFIC_PASSWORD:-}" ]; }; then
    echo "Notarization credentials detected. Submitting to Apple..."
    if "$SCRIPTS_DIR/notarize-dmg.sh" "$DMG_PATH"; then
        NOTARIZATION_DONE=1
        NOTARIZATION_STATUS="accepted"
        echo "Notarization succeeded."
    else
        echo "ERROR: Notarization submission failed. See Release/notary-logs/ for details."
        NOTARIZATION_STATUS="failed"
        exit 1
    fi
else
    if [ "${ALLOW_UNNOTARIZED_ALPHA:-0}" = "1" ]; then
        echo "NOTE: Notarization credentials not found, but ALLOW_UNNOTARIZED_ALPHA=1 is set."
        echo "      Producing signed-but-not-notarized DMG."
        NOTARIZATION_STATUS="skipped_unnotarized_allowed"
    else
        echo ""
        echo "Notarization credentials not configured."
        echo ""
        echo "The DMG has been signed but NOT notarized. It will not pass Gatekeeper"
        echo "on other Macs. To produce a notarized alpha release, configure credentials:"
        echo ""
        echo "Option A — keychain profile (recommended):"
        echo "  xcrun notarytool store-credentials \\\"my-profile\\\" \\\\"
        echo "    --apple-id \\\"you@example.com\\\" \\\\"
        echo "    --team-id \\\"XXXXXXXXXX\\\" \\\\"
        echo "    --password \\\"your-app-specific-password\\\""
        echo "  export NOTARY_PROFILE=\\\"my-profile\\\""
        echo ""
        echo "Option B — environment variables:"
        echo "  export APPLE_ID=\\\"you@example.com\\\""
        echo "  export TEAM_ID=\\\"XXXXXXXXXX\\\""
        echo "  export APP_SPECIFIC_PASSWORD=\\\"your-app-specific-password\\\""
        echo ""
        echo "To proceed without notarization (signed DMG only):"
        echo "  ALLOW_UNNOTARIZED_ALPHA=1 $0"
        exit 1
    fi
fi

# -----------------------------------------------------------------------
# Step 7: Staple and verify (only if notarized).
# -----------------------------------------------------------------------
STAPLED=0
if [ "$NOTARIZATION_DONE" -eq 1 ]; then
    echo ""
    echo "--- Step 7: Staple and verify ---"
    "$SCRIPTS_DIR/staple-and-verify.sh" "$DMG_PATH"
    STAPLED=1
else
    echo ""
    echo "--- Step 7: Staple (skipped — notarization not performed) ---"
fi

# -----------------------------------------------------------------------
# Step 8: Generate manifest.
# -----------------------------------------------------------------------
echo ""
echo "--- Step 8: Generate manifest ---"

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$RELEASE_DIR/staging/${APP_NAME}.app/Contents/Info.plist" 2>/dev/null || echo "unknown")"
BUILD="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$RELEASE_DIR/staging/${APP_NAME}.app/Contents/Info.plist" 2>/dev/null || echo "unknown")"
BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$RELEASE_DIR/staging/${APP_NAME}.app/Contents/Info.plist" 2>/dev/null || echo "unknown")"
GIT_COMMIT="$(git -C "$PROJECT_DIR" rev-parse --short HEAD 2>/dev/null || echo "unknown")"
MIN_OS="$(/usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' "$RELEASE_DIR/staging/${APP_NAME}.app/Contents/Info.plist" 2>/dev/null || echo "unknown")"

SIGNING_ID=""
SIG_INFO="$(codesign -dv --verbose=2 "$RELEASE_DIR/staging/${APP_NAME}.app" 2>&1 || true)"
SIGNING_ID="$(echo "$SIG_INFO" | grep "Authority=" | head -1 | sed 's/Authority=//' | tr -d '\n')"

DMG_SHA="$(shasum -a 256 "$DMG_PATH" 2>/dev/null | awk '{print $1}' || echo "")"

MANIFEST_PATH="$RELEASE_DIR/manifest.json"

cat > "$MANIFEST_PATH" <<MANIFEST
{
  "appName": "$APP_NAME",
  "bundleIdentifier": "$BUNDLE_ID",
  "version": "$VERSION",
  "build": "$BUILD",
  "gitCommit": "$GIT_COMMIT",
  "gitDirty": $([ "$GIT_DIRTY" = "dirty" ] && echo "true" || echo "false"),
  "buildDateUTC": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "appPath": "Release/staging/${APP_NAME}.app",
  "dmgPath": "$(echo "$DMG_PATH" | sed "s|^$PROJECT_DIR/||")",
  "dmgSHA256": "$DMG_SHA",
  "signingIdentity": "$SIGNING_ID",
  "notarizationStatus": "$NOTARIZATION_STATUS",
  "stapled": $([ "$STAPLED" -eq 1 ] && echo "true" || echo "false"),
  "entitlements": "minimal — no get-task-allow, no network, no sandbox",
  "minimumMacOSVersion": "$MIN_OS"
}
MANIFEST

echo "Manifest: $MANIFEST_PATH"

# -----------------------------------------------------------------------
# Step 9: Print summary.
# -----------------------------------------------------------------------
echo ""
echo "================================================"
echo "  Signed Alpha Release Complete"
echo "================================================"
echo ""
echo "  App:      Release/staging/${APP_NAME}.app"
echo "  DMG:      $(echo "$DMG_PATH" | sed "s|^$PROJECT_DIR/||")"
echo "  Checksum: $(echo "$DMG_PATH" | sed "s|^$PROJECT_DIR/||").sha256"
echo "  Manifest: Release/manifest.json"
echo "  Version:  $VERSION"
echo "  Build:    $BUILD"
echo "  Signed:   yes (Developer ID Application)"
echo "  Notarized: $NOTARIZATION_STATUS"
echo "  Stapled:   $([ "$STAPLED" -eq 1 ] && echo "yes" || echo "no")"
echo ""
echo "Next: run signed alpha QA"
echo "  See QA/Manual-QA-Phase-11-Signed-Alpha.md"
echo ""
