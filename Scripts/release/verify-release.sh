#!/bin/bash
set -euo pipefail

# verify-release.sh
#
# Verifies a built app bundle for QA. Works for both unsigned local builds and
# signed Developer ID releases.
#
# Usage:
#   ./Scripts/release/verify-release.sh [path-to-app]
#
# If no path is given, checks Release/staging then .build.
#
# Set RELEASE_STRICT=1 to fail on unsigned or ad-hoc signatures (release gate).

PROJECT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
APP_NAME="ClipboardManagerAllInOne"

# Resolve app path.
APP_PATH="${1:-}"
if [ -z "$APP_PATH" ]; then
    for candidate in \
        "$PROJECT_DIR/Release/staging/${APP_NAME}.app" \
        "$PROJECT_DIR/.build/${APP_NAME}.app"; do
        if [ -d "$candidate" ]; then
            APP_PATH="$candidate"
            break
        fi
    done
fi

if [ -z "$APP_PATH" ] || [ ! -d "$APP_PATH" ]; then
    echo "ERROR: No app bundle found."
    echo "Run ./Scripts/release/build-release.sh or ./Scripts/build-app.sh first."
    echo "Or pass an explicit path: $0 <path-to-app>"
    exit 1
fi

STRICT="${RELEASE_STRICT:-0}"
FAILURES=0

pass() { printf "  [PASS] %s\n" "$1"; }
fail() { printf "  [FAIL] %s\n" "$1"; FAILURES=$((FAILURES + 1)); }
info() { printf "  [INFO] %s\n" "$1"; }

echo "=== Release verification ==="
echo "App:    $APP_PATH"
echo "Strict: $STRICT"
echo ""

# ---------------------------------------------------------------------------
# Bundle structure
# ---------------------------------------------------------------------------
echo "--- Bundle structure ---"
pass "App bundle exists"
if [ -f "$APP_PATH/Contents/Info.plist" ]; then
    pass "Info.plist exists"
else
    fail "Info.plist exists"
fi
if [ -f "$APP_PATH/Contents/MacOS/$APP_NAME" ]; then
    pass "Executable exists"
else
    fail "Executable exists"
fi

# ---------------------------------------------------------------------------
# Info.plist contents
# ---------------------------------------------------------------------------
echo ""
echo "--- Info.plist ---"
PLIST="$APP_PATH/Contents/Info.plist"
if [ -f "$PLIST" ]; then
    LSUI="$(/usr/libexec/PlistBuddy -c 'Print :LSUIElement' "$PLIST" 2>/dev/null || echo "")"
    if [ "$LSUI" = "true" ]; then
        pass "LSUIElement is true"
    else
        fail "LSUIElement is true (got: '$LSUI')"
    fi

    VER="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$PLIST" 2>/dev/null || echo "unknown")"
    BID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$PLIST" 2>/dev/null || echo "unknown")"
    info "Version: $VER"
    info "Bundle ID: $BID"
else
    fail "Info.plist checks skipped (missing)"
fi

# ---------------------------------------------------------------------------
# Code signature
# ---------------------------------------------------------------------------
echo ""
echo "--- Code signature ---"
SIG_INFO="$(codesign -dv --verbose=2 "$APP_PATH" 2>&1 || true)"

if echo "$SIG_INFO" | grep -q "Authority=Developer ID Application"; then
    pass "Developer ID signature present"
    if codesign --verify --deep --strict --verbose=2 "$APP_PATH" 2>&1; then
        pass "Signature verifies (strict)"
    else
        fail "Signature verifies (strict)"
    fi
    # Show the signing authority for confirmation.
    AUTH="$(echo "$SIG_INFO" | grep "Authority=" | head -1)"
    info "$AUTH"
elif echo "$SIG_INFO" | grep -Eq "Signature=ad ?hoc"; then
    if [ "$STRICT" = "1" ]; then
        fail "App is signed with a real certificate (ad-hoc found)"
    else
        info "Ad-hoc signature (expected for local builds)"
    fi
elif echo "$SIG_INFO" | grep -q "code object is not signed at all"; then
    if [ "$STRICT" = "1" ]; then
        fail "App is signed (unsigned)"
    else
        info "Unsigned (expected for local builds)"
    fi
else
    if [ "$STRICT" = "1" ]; then
        fail "App is signed (signature state unclear)"
    else
        info "Signature state unclear (not strict mode)"
    fi
fi

# ---------------------------------------------------------------------------
# Entitlements audit
# ---------------------------------------------------------------------------
echo ""
echo "--- Entitlements audit ---"
ENT_DUMP="$(codesign -d --entitlements - "$APP_PATH" 2>/dev/null || true)"

if echo "$ENT_DUMP" | grep -q "com.apple.security.app-sandbox"; then
    info "App Sandbox entitlement present"
else
    info "App is not sandboxed (expected)"
fi
if echo "$ENT_DUMP" | grep -q "com.apple.security.network"; then
    fail "No network entitlements (found one)"
else
    pass "No network entitlements"
fi
if echo "$ENT_DUMP" | grep -q "com.apple.security.get-task-allow"; then
    info "get-task-allow present (allows debugger attachment)"
else
    pass "get-task-allow absent (hardened runtime compatible)"
fi

# ---------------------------------------------------------------------------
# Embedded frameworks
# ---------------------------------------------------------------------------
echo ""
echo "--- Embedded frameworks ---"
FW_COUNT="$(find "$APP_PATH/Contents" -name "*.framework" -maxdepth 3 2>/dev/null | wc -l | tr -d ' ')"
if [ "$FW_COUNT" = "0" ]; then
    pass "No embedded frameworks (self-contained)"
else
    info "$FW_COUNT framework(s) found:"
    find "$APP_PATH/Contents" -name "*.framework" -maxdepth 3 2>/dev/null | while read -r fw; do
        echo "    - $(basename "$fw")"
    done
fi

# ---------------------------------------------------------------------------
# Generated files in git
# ---------------------------------------------------------------------------
echo ""
echo "--- Git hygiene ---"
TRACKED_ARTIFACTS="$(git -C "$PROJECT_DIR" ls-files --cached \
    'Release/*.dmg' 'Release/*.zip' 'Release/staging/' 'Release/dmg-staging/' 'Release/notary-logs/' 2>/dev/null || true)"
if [ -n "$TRACKED_ARTIFACTS" ]; then
    fail "No generated release artifacts committed (found tracked files)"
    echo "$TRACKED_ARTIFACTS" | head -5 | while read -r f; do echo "    - $f"; done
else
    pass "No generated release artifacts committed"
fi

# ---------------------------------------------------------------------------
# Launch test (best effort, non-fatal)
# ---------------------------------------------------------------------------
echo ""
echo "--- Launch test ---"
if open "$APP_PATH" 2>/dev/null; then
    info "App launched (open returned 0)"
    sleep 2
    pkill -x "$APP_NAME" 2>/dev/null || true
else
    info "Could not launch app (may require a GUI session)"
fi

# ---------------------------------------------------------------------------
# Summary
# ---------------------------------------------------------------------------
echo ""
if [ "$FAILURES" -gt 0 ]; then
    echo "=== $FAILURES check(s) FAILED ==="
    exit 1
else
    echo "=== All checks passed ==="
fi
