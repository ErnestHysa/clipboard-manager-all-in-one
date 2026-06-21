#!/bin/bash
set -euo pipefail

# dev-update-relaunch.sh
#
# Detached lifecycle script for local QA. Spawned by the in-app
# "Rebuild & Update App" button (DeveloperToolsManager) with the running
# app's PID as its only argument. It:
#
#   1. Waits for the app to fully exit (so the binary can be replaced).
#   2. Resets the macOS TCC Accessibility grant for the bundle id.
#   3. Rebuilds and reinstalls the app via install-local-qa.sh.
#   4. Relaunches the freshly installed app.
#
# Why a detached script: the app cannot rebuild and replace its own running
# binary. It terminates itself; this script, launched with no parent wait,
# survives that termination and finishes the job.
#
# Usage:
#   ./Scripts/dev-update-relaunch.sh <parent_app_pid>
#
# Exit codes:
#   0   Success — app rebuilt and relaunched.
#   1   Bad usage / missing PID.
#   2   install-local-qa.sh failed.

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="ClipboardManagerAllInOne"
BUNDLE_ID="com.local.clipboard-manager-all-in-one"
INSTALL_PATH="$HOME/Applications/${APP_NAME}.app"

# Resolve the bundle id from the built app if present so we never lie about
# which app we target (mirrors reset-accessibility-permission.sh).
BUILT_PLIST="$PROJECT_DIR/.build/${APP_NAME}.app/Contents/Info.plist"
if [ -f "$BUILT_PLIST" ]; then
    DETECTED="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$BUILT_PLIST" 2>/dev/null || true)"
    if [ -n "$DETECTED" ] && [ "$DETECTED" != "unknown" ]; then
        BUNDLE_ID="$DETECTED"
    fi
fi

# ---------------------------------------------------------------------------
# Step 0: Validate arguments
# ---------------------------------------------------------------------------
if [ $# -lt 1 ]; then
    echo "ERROR: missing parent app PID."
    echo "Usage: $0 <parent_app_pid>"
    exit 1
fi

PARENT_PID="$1"
if ! [[ "$PARENT_PID" =~ ^[0-9]+$ ]]; then
    echo "ERROR: invalid PID '$PARENT_PID' (must be a positive integer)."
    exit 1
fi

echo "=== dev-update-relaunch.sh ==="
echo "  Parent PID    : $PARENT_PID"
echo "  Bundle ID     : $BUNDLE_ID"
echo "  Project dir   : $PROJECT_DIR"
echo "  Install path  : $INSTALL_PATH"
echo ""

# ---------------------------------------------------------------------------
# Step 1: Wait for the parent app to exit.
#
# `tail --pid=$PID -f /dev/null` blocks until the process exits. This is the
# portable way to wait on an arbitrary PID without polling. If the PID is
# already gone, tail returns immediately.
# ---------------------------------------------------------------------------
echo "=== Waiting for app (PID $PARENT_PID) to exit ==="
tail --pid="$PARENT_PID" -f /dev/null 2>/dev/null || true
echo "App has exited."
echo ""

# ---------------------------------------------------------------------------
# Step 2: Reset the TCC Accessibility grant.
# ---------------------------------------------------------------------------
echo "=== Resetting Accessibility permission for $BUNDLE_ID ==="
/usr/bin/tccutil reset Accessibility "$BUNDLE_ID" || {
    echo "WARNING: tccutil reset failed (exit $?). Continuing — the rebuild"
    echo "         may still succeed, but the old grant may persist."
}
echo ""

# ---------------------------------------------------------------------------
# Step 3: Rebuild and reinstall.
# ---------------------------------------------------------------------------
echo "=== Building and installing (install-local-qa.sh) ==="
if [ ! -x "$PROJECT_DIR/Scripts/install-local-qa.sh" ]; then
    echo "ERROR: install-local-qa.sh not found or not executable."
    exit 2
fi
"$PROJECT_DIR/Scripts/install-local-qa.sh" || {
    echo "ERROR: install-local-qa.sh failed (exit $?)."
    exit 2
}
echo ""

# ---------------------------------------------------------------------------
# Step 4: Relaunch.
# ---------------------------------------------------------------------------
if [ -d "$INSTALL_PATH" ]; then
    echo "=== Relaunching $INSTALL_PATH ==="
    /usr/bin/open "$INSTALL_PATH"
    echo "Done."
    exit 0
else
    echo "ERROR: installed app not found at $INSTALL_PATH."
    echo "       Build may have installed elsewhere. Open it manually."
    exit 2
fi
