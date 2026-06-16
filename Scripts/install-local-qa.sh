#!/bin/bash
set -euo pipefail

# install-local-qa.sh
#
# Builds the app and installs it at a stable path on the user's Mac so
# that macOS TCC sees the same bundle path between launches.
#
# Why a stable path matters:
#   Accessibility grants are tied to the app's bundle identifier AND the
#   app's on-disk path / signature. Every time you run a freshly built
#   ad-hoc app from .build/ClipboardManagerAllInOne.app, macOS may treat
#   it as a different binary and re-prompt for permission. Installing to
#   ~/Applications/ClipboardManagerAllInOne.app gives the OS a stable
#   location to grant against.
#
# Usage:
#   ./Scripts/install-local-qa.sh                # default: ~/Applications
#   ./Scripts/install-local-qa.sh --system       # /Applications (sudo required)
#   LOCAL_CODESIGN_IDENTITY="Apple Development: Name (TEAMID)" \
#     ./Scripts/install-local-qa.sh              # sign with Apple Development cert
#
# Options:
#   --system      Install to /Applications (requires sudo). Default: ~/Applications
#   --help        Show this help text and exit.
#
# Environment:
#   LOCAL_CODESIGN_IDENTITY  Optional. If set, the installed app is
#                            re-signed with `codesign --force --deep
#                            --options runtime --timestamp=none --sign`.
#                            Use a real Apple Development or Developer ID
#                            identity for stable Accessibility grants.

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="ClipboardManagerAllInOne"
BUNDLE_NAME="Clipboard Manager All In One"

print_help() {
    cat <<EOF
install-local-qa.sh — build and install the app at a stable local path.

USAGE
  $0                   Install to ~/Applications (default).
  $0 --system          Install to /Applications (requires sudo).
  $0 --help            Show this help.

ENVIRONMENT
  LOCAL_CODESIGN_IDENTITY
      If set, re-sign the installed app with the given identity using
      \`codesign --force --deep --options runtime --timestamp=none\`.
      Use a real Apple Development or Developer ID Application identity
      for stable Accessibility grants across rebuilds.

      Example:
          export LOCAL_CODESIGN_IDENTITY="Apple Development: Your Name (TEAMID)"
          $0

WHY A STABLE PATH
  Accessibility grants are tied to the app's bundle identifier and its
  on-disk path / signature. Running a freshly built ad-hoc app from
  .build/ClipboardManagerAllInOne.app may be treated as a different
  binary by macOS TCC and re-prompt for permission. Installing to
  ~/Applications/ClipboardManagerAllInOne.app gives the OS a stable
  location to grant against.

  If Accessibility gets stuck after a rebuild, run:
      $PROJECT_DIR/Scripts/dev/reset-accessibility-permission.sh
EOF
}

usage() {
    print_help
    exit "${1:-0}"
}

# ---------------------------------------------------------------------------
# Parse arguments
# ---------------------------------------------------------------------------
INSTALL_DIR_PARENT="$HOME/Applications"
NEED_SUDO=0

while [ $# -gt 0 ]; do
    case "$1" in
        --system)
            INSTALL_DIR_PARENT="/Applications"
            NEED_SUDO=1
            shift
            ;;
        --help|-h)
            usage 0
            ;;
        *)
            echo "ERROR: Unknown argument: $1"
            usage 1
            ;;
    esac
done

INSTALL_PATH="$INSTALL_DIR_PARENT/${APP_NAME}.app"

# ---------------------------------------------------------------------------
# Step 1: Build
# ---------------------------------------------------------------------------
echo "=== Building app ==="
"$PROJECT_DIR/Scripts/build-app.sh"

BUILT_APP="$PROJECT_DIR/.build/${APP_NAME}.app"
if [ ! -d "$BUILT_APP" ]; then
    echo "ERROR: Built app not found at $BUILT_APP"
    exit 1
fi

# ---------------------------------------------------------------------------
# Step 2: Prepare install location
# ---------------------------------------------------------------------------
echo ""
echo "=== Preparing install location ==="

# ~/Applications may not exist. We always create it because the user expects
# the script to "just work" for the common local QA case.
if [ "$NEED_SUDO" -eq 0 ]; then
    mkdir -p "$INSTALL_DIR_PARENT"
else
    if ! [ -d "$INSTALL_DIR_PARENT" ]; then
        echo "Creating $INSTALL_DIR_PARENT (sudo required)..."
        sudo mkdir -p "$INSTALL_DIR_PARENT"
    fi
fi

# Remove any previous install. We always copy fresh — partial updates tend
# to leave stale code-signature state, and we want TCC to see a clean new
# bundle identity each time.
if [ -e "$INSTALL_PATH" ]; then
    echo "Removing previous install at $INSTALL_PATH"
    if [ "$NEED_SUDO" -eq 0 ]; then
        rm -rf "$INSTALL_PATH"
    else
        sudo rm -rf "$INSTALL_PATH"
    fi
fi

# ---------------------------------------------------------------------------
# Step 3: Copy
# ---------------------------------------------------------------------------
echo ""
echo "=== Copying app to $INSTALL_PATH ==="
if [ "$NEED_SUDO" -eq 0 ]; then
    cp -R "$BUILT_APP" "$INSTALL_PATH"
else
    sudo cp -R "$BUILT_APP" "$INSTALL_PATH"
fi

# ---------------------------------------------------------------------------
# Step 4: Sign
# ---------------------------------------------------------------------------
echo ""
echo "=== Signing ==="

if [ -n "${LOCAL_CODESIGN_IDENTITY:-}" ]; then
    echo "Re-signing with LOCAL_CODESIGN_IDENTITY=\"$LOCAL_CODESIGN_IDENTITY\""
    if [ "$NEED_SUDO" -eq 0 ]; then
        codesign --force --deep \
            --options runtime \
            --timestamp=none \
            --sign "$LOCAL_CODESIGN_IDENTITY" \
            "$INSTALL_PATH"
    else
        sudo codesign --force --deep \
            --options runtime \
            --timestamp=none \
            --sign "$LOCAL_CODESIGN_IDENTITY" \
            "$INSTALL_PATH"
    fi
else
    # No identity provided. The bundle from build-app.sh is ad-hoc signed
    # by the system; preserving that is the right call for local QA. We
    # do NOT re-sign with a fresh ad-hoc signature — that would change
    # the hash and make any existing Accessibility grant invalid.
    echo "Using existing ad-hoc signature from build."
    echo "  For stable Accessibility grants across rebuilds, re-run with:"
    echo "    LOCAL_CODESIGN_IDENTITY=\"Apple Development: Your Name (TEAMID)\" \\"
    echo "      $0"
    echo "  or a Developer ID Application identity."
fi

# ---------------------------------------------------------------------------
# Step 5: Report
# ---------------------------------------------------------------------------
echo ""
echo "=== Installed ==="

if [ "$NEED_SUDO" -eq 0 ]; then
    INSTALLED_PATH="$INSTALL_PATH"
else
    INSTALLED_PATH="$INSTALL_PATH"
fi

BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$INSTALLED_PATH/Contents/Info.plist" 2>/dev/null || echo "unknown")"
SIG_INFO="$(codesign -dv --verbose=2 "$INSTALLED_PATH" 2>&1 || true)"
if echo "$SIG_INFO" | grep -q "Authority=Developer ID Application"; then
    SIG_STATUS="Developer ID Application"
elif echo "$SIG_INFO" | grep -q "Apple Development:"; then
    SIG_STATUS="Apple Development"
elif echo "$SIG_INFO" | grep -Eq "Signature=ad ?hoc"; then
    SIG_STATUS="Ad-hoc"
else
    SIG_STATUS="Unknown"
fi

echo "  Installed path : $INSTALLED_PATH"
echo "  Bundle ID      : $BUNDLE_ID"
echo "  Signing        : $SIG_STATUS"
echo ""
if [ "$SIG_STATUS" = "Ad-hoc" ]; then
    echo "WARNING: Using ad-hoc/local signature."
    echo "  macOS may ask for Accessibility again after rebuild."
    echo "  For stable TCC grants, use Apple Development or Developer ID signing:"
    echo "    export LOCAL_CODESIGN_IDENTITY=\"Apple Development: Your Name (TEAMID)\""
    echo "    $0"
    echo ""
fi
echo "Next command:"
echo "  open \"$INSTALLED_PATH\""
echo ""
echo "If Accessibility gets stuck after rebuild:"
echo "  $PROJECT_DIR/Scripts/dev/reset-accessibility-permission.sh"
