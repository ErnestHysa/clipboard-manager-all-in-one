#!/bin/bash
set -euo pipefail

# notarize-dmg.sh
#
# Submits a DMG to Apple for notarization using notarytool (not altool).
#
# Usage: ./Scripts/release/notarize-dmg.sh <path-to-dmg>
#
# Credentials — two modes:
#
#   Preferred — keychain profile (recommended by Apple):
#     export NOTARY_PROFILE="your-profile-name"
#     (store once with: xcrun notarytool store-credentials "profile-name" ...)
#
#   Alternative — environment variables:
#     export APPLE_ID="you@example.com"
#     export TEAM_ID="XXXXXXXXXX"
#     export APP_SPECIFIC_PASSWORD="your-app-specific-password"
#
# This script never prints secrets. If credentials are absent, it exits with
# configuration instructions.

if [ $# -lt 1 ]; then
    echo "Usage: $0 <path-to-dmg>"
    exit 1
fi

DMG_PATH="$1"

if [ ! -f "$DMG_PATH" ]; then
    echo "ERROR: DMG not found at $DMG_PATH"
    exit 1
fi

PROJECT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
LOG_DIR="$PROJECT_DIR/Release/notary-logs"
mkdir -p "$LOG_DIR"

TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
LOG_FILE="$LOG_DIR/notarize-${TIMESTAMP}.log"

# Temporarily disable pipefail so we can capture notarytool's exit code
# and print recovery instructions. With pipefail enabled, set -e would
# exit the script immediately if notarytool fails, before the error
# handling below runs.
set +o pipefail

if [ -n "${NOTARY_PROFILE:-}" ]; then
    echo "=== Notarizing with keychain profile ==="
    echo "Profile: $NOTARY_PROFILE"
    echo "DMG:     $DMG_PATH"
    echo "Log:     $LOG_FILE"
    echo ""
    xcrun notarytool submit "$DMG_PATH" \
        --keychain-profile "$NOTARY_PROFILE" \
        --wait 2>&1 | tee "$LOG_FILE"
    NOTARY_EXIT=${PIPESTATUS[0]}
elif [ -n "${APPLE_ID:-}" ] && [ -n "${TEAM_ID:-}" ] && [ -n "${APP_SPECIFIC_PASSWORD:-}" ]; then
    echo "=== Notarizing with Apple ID credentials ==="
    echo "Apple ID: $APPLE_ID"
    echo "Team ID:  $TEAM_ID"
    echo "DMG:      $DMG_PATH"
    echo "Log:      $LOG_FILE"
    echo ""
    # Credential values are passed to notarytool but never echoed.
    xcrun notarytool submit "$DMG_PATH" \
        --apple-id "$APPLE_ID" \
        --team-id "$TEAM_ID" \
        --password "$APP_SPECIFIC_PASSWORD" \
        --wait 2>&1 | tee "$LOG_FILE"
    NOTARY_EXIT=${PIPESTATUS[0]}
else
    echo "ERROR: Notarization credentials not configured."
    echo ""
    echo "Option A — keychain profile (recommended):"
    echo "  1. xcrun notarytool store-credentials \"my-profile\" \\"
    echo "       --apple-id \"you@example.com\" \\"
    echo "       --team-id \"XXXXXXXXXX\" \\"
    echo "       --password \"your-app-specific-password\""
    echo "  2. export NOTARY_PROFILE=\"my-profile\""
    echo ""
    echo "Option B — environment variables:"
    echo "  export APPLE_ID=\"you@example.com\""
    echo "  export TEAM_ID=\"XXXXXXXXXX\""
    echo "  export APP_SPECIFIC_PASSWORD=\"your-app-specific-password\""
    exit 1
fi

set -o pipefail

# Check notarization result.

echo ""
if [ "$NOTARY_EXIT" -eq 0 ]; then
    echo "=== Notarization submission complete (accepted) ==="
    echo "Log saved to: $LOG_FILE"
    echo ""
    echo "Next: ./Scripts/release/staple-and-verify.sh \"$DMG_PATH\""
else
    echo ""
    echo "=== Notarization submission failed (exit code: $NOTARY_EXIT) ==="
    echo "Log saved to: $LOG_FILE"
    echo ""
    echo "To view the detailed notarization log:"
    echo "  xcrun notarytool log <submission-id> --keychain-profile \"$NOTARY_PROFILE\""
    echo ""
    echo "Or fetch the log with:"
    echo "  xcrun notarytool log <submission-id> --apple-id you@example.com --team-id XXXXXXXXXX --password your-app-specific-password"
    exit 1
fi
