#!/bin/bash
set -euo pipefail

# make-dmg.sh
#
# Creates a compressed read-only DMG containing the app and an Applications
# symlink. Uses only built-in macOS tools (hdiutil, ditto, ln).
# Does NOT use create-dmg or any third-party packaging tool.

PROJECT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
APP_NAME="ClipboardManagerAllInOne"
PLIST="$PROJECT_DIR/Resources/Info.plist"
RELEASE_DIR="$PROJECT_DIR/Release"

# Find the app: prefer signed staging copy, then unsigned staging, then .build.
STAGING_APP="$RELEASE_DIR/staging/${APP_NAME}.app"
BUILD_APP="$PROJECT_DIR/.build/${APP_NAME}.app"

if [ -d "$STAGING_APP" ]; then
    SOURCE_APP="$STAGING_APP"
elif [ -d "$BUILD_APP" ]; then
    SOURCE_APP="$BUILD_APP"
else
    echo "ERROR: No app bundle found."
    echo "Run ./Scripts/release/build-release.sh first."
    exit 1
fi

# Determine version from Info.plist CFBundleShortVersionString.
# Fall back to date + git short SHA if missing.
VERSION=""
if [ -f "$PLIST" ]; then
    VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$PLIST" 2>/dev/null || true)"
fi
if [ -z "$VERSION" ]; then
    VERSION="$(date +%Y%m%d)-$(git -C "$PROJECT_DIR" rev-parse --short HEAD 2>/dev/null || echo 'dev')"
fi

DMG_NAME="${APP_NAME}-${VERSION}.dmg"
DMG_PATH="$RELEASE_DIR/$DMG_NAME"

# Clean staging area for DMG assembly.
DMG_STAGING="$RELEASE_DIR/dmg-staging"
rm -rf "$DMG_STAGING"
mkdir -p "$DMG_STAGING"

echo "=== Creating DMG ==="
echo "Source app: $SOURCE_APP"
echo "Version:    $VERSION"
echo "Output:     $DMG_PATH"
echo ""

# Copy app with ditto (preserves metadata and extended attributes).
ditto "$SOURCE_APP" "$DMG_STAGING/${APP_NAME}.app"

# Create Applications symlink so users can drag-and-drop install.
ln -s /Applications "$DMG_STAGING/Applications"

# Remove any existing DMG at the target path.
rm -f "$DMG_PATH"

# Create a read/write DMG, then convert to compressed read-only (UDZO).
# hdiutil appends .dmg to output filenames that don't already end with .dmg,
# so we include it in the RW path to keep references consistent.
RW_DMG="$RELEASE_DIR/.${DMG_NAME}.rw.dmg"
rm -f "$RW_DMG"

echo "--- Creating read/write DMG ---"
hdiutil create -srcfolder "$DMG_STAGING" -volname "$APP_NAME" -fs HFS+ \
    -format UDRW "$RW_DMG"

echo "--- Converting to compressed read-only DMG ---"
hdiutil convert "$RW_DMG" -format UDZO -imagekey zlib-level=9 -o "$DMG_PATH"

# Clean up intermediate files.
rm -f "$RW_DMG"
rm -rf "$DMG_STAGING"

echo ""
echo "=== DMG created ==="
echo "Path: $DMG_PATH"
echo ""
echo "To notarize (if signed with Developer ID):"
echo "  ./Scripts/release/notarize-dmg.sh \"$DMG_PATH\""
