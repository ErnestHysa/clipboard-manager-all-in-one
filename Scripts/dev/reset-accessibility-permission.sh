#!/bin/bash
set -euo pipefail

# reset-accessibility-permission.sh
#
# Resets the macOS TCC Accessibility grant for this app's bundle identifier.
# Use this when the app appears stuck — for example, after a rebuild changed
# the on-disk path or signature and macOS no longer honors the old grant.
#
# This script uses `tccutil reset Accessibility <bundle-id>`, which is the
# Apple-supported, public mechanism. We do NOT touch the TCC database
# directly, do NOT use sqlite, and do NOT modify any system files.
#
# Usage:
#   ./Scripts/dev/reset-accessibility-permission.sh
#   ./Scripts/dev/reset-accessibility-permission.sh --help
#
# After running this:
#   1. Quit the app.
#   2. Reopen the app from a stable installed path:
#        ~/Applications/ClipboardManagerAllInOne.app   (preferred)
#        .build/ClipboardManagerAllInOne.app            (if you are iterating)
#   3. Enable Automatic Paste in Preferences.
#   4. Grant Accessibility in System Settings.
#   5. Quit and relaunch the app if macOS requires it.

PROJECT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
APP_NAME="ClipboardManagerAllInOne"

# Resolve the bundle id from the built app if present, else fall back to
# the canonical one. We prefer the live source so this script never lies
# about which app it targets.
BUNDLE_ID="com.local.clipboard-manager-all-in-one"
BUILT_APP="$PROJECT_DIR/.build/${APP_NAME}.app/Contents/Info.plist"
if [ -f "$BUILT_APP" ]; then
    DETECTED="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$BUILT_APP" 2>/dev/null || true)"
    if [ -n "$DETECTED" ] && [ "$DETECTED" != "unknown" ]; then
        BUNDLE_ID="$DETECTED"
    fi
fi

print_help() {
    cat <<EOF
reset-accessibility-permission.sh — reset the Accessibility grant for
Clipboard Manager All In One.

USAGE
  $0                  Reset the Accessibility grant and print next steps.
  $0 --help           Show this help.

This calls:
    tccutil reset Accessibility $BUNDLE_ID

Why:
  After an unsigned or ad-hoc rebuild, macOS may treat the new build as a
  different app and the Accessibility grant no longer applies. This is
  the public, Apple-supported way to clear that state without editing
  the TCC database.

After running:
  1. Quit the app (Cmd+Q from the menu bar, or killall $APP_NAME).
  2. Reopen the app from a stable installed path. For local QA:
         $PROJECT_DIR/Scripts/install-local-qa.sh
  3. Enable Automatic Paste in Preferences.
  4. Grant Accessibility in System Settings > Privacy & Security.
  5. Quit and relaunch the app if macOS requires it.
EOF
}

# Parse args.
for arg in "$@"; do
    case "$arg" in
        --help|-h)
            print_help
            exit 0
            ;;
        *)
            echo "ERROR: Unknown argument: $arg"
            print_help
            exit 1
            ;;
    esac
done

# ---------------------------------------------------------------------------
# Run.
# ---------------------------------------------------------------------------

echo "=== Reset Accessibility grant ==="
echo ""
echo "This will run:"
echo "    tccutil reset Accessibility $BUNDLE_ID"
echo ""
echo "It clears the Accessibility grant for this app's bundle identifier."
echo "You will need to grant it again in System Settings."
echo ""

# We do NOT prompt for confirmation here — tccutil reset is a no-op if the
# app has never been granted, and the user ran the script on purpose. The
# README and Preferences UI both explain how to recover.
echo "Running tccutil reset..."
if tccutil reset Accessibility "$BUNDLE_ID"; then
    echo "  tccutil: OK"
else
    echo "  tccutil: FAILED (see message above)"
    echo "  Note: tccutil may require Accessibility permission itself on some macOS versions."
    echo "  Try running it again from a Terminal that has been granted Accessibility."
    exit 1
fi

echo ""
echo "=== Next steps ==="
echo "  1. Quit the app:"
echo "       killall $APP_NAME 2>/dev/null || true"
echo "       (or Cmd+Q from the menu bar)"
echo ""
echo "  2. Reopen from a stable installed path. For local QA:"
echo "       $PROJECT_DIR/Scripts/install-local-qa.sh"
echo "       open \"$HOME/Applications/$APP_NAME.app\""
echo ""
echo "  3. Enable Automatic Paste in Preferences."
echo ""
echo "  4. Grant Accessibility in"
echo "       System Settings > Privacy & Security > Accessibility"
echo "     (the app should be listed and toggled off — turn it on)."
echo ""
echo "  5. Quit and relaunch the app if macOS requires it."
echo ""
echo "If you are testing in a tight build loop, signing the local QA install"
echo "with a real Apple Development or Developer ID certificate makes the"
echo "grant much more stable across rebuilds. See:"
echo "  $PROJECT_DIR/Release/README.md"
echo ""
