#!/bin/bash
set -euo pipefail

# make-dmg.sh
#
# Creates a compressed read-only DMG containing the app and an Applications
# symlink. Uses only built-in macOS tools (hdiutil, ditto, ln).
# Does NOT use create-dmg or any third-party packaging tool.
#
# Versioned filename: ClipboardManagerAllInOne-<version>-<build>.dmg
# Produces companion .sha256 checksum file.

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

# Check whether the source app is signed with Developer ID.
# We emit a warning (not an error) if it's ad-hoc/unsigned — the DMG is still
# useful for testing, but the user should know it won't pass Gatekeeper.
SIG_INFO="$(codesign -dv --verbose=2 "$SOURCE_APP" 2>&1 || true)"
if echo "$SIG_INFO" | grep -q "Authority=Developer ID Application"; then
    echo "App is signed with Developer ID Application."
elif echo "$SIG_INFO" | grep -Eq "Signature=ad ?hoc"; then
    echo "NOTE: App has ad-hoc signature. DMG will NOT pass Gatekeeper on other Macs."
    echo "      Sign with Developer ID first: DEVELOPER_ID_APPLICATION=... ./Scripts/release/sign-app.sh"
elif echo "$SIG_INFO" | grep -q "code object is not signed at all"; then
    echo "NOTE: App is unsigned. DMG will NOT pass Gatekeeper on other Macs."
else
    echo "NOTE: App signature state unclear — DMG may not pass Gatekeeper."
fi

# Determine version and build from the source app's embedded Info.plist.
SRC_PLIST="$SOURCE_APP/Contents/Info.plist"
VERSION=""
BUILD=""
if [ -f "$SRC_PLIST" ]; then
    VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$SRC_PLIST" 2>/dev/null || true)"
    BUILD="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$SRC_PLIST" 2>/dev/null || true)"
fi
if [ -z "$VERSION" ] && [ -f "$PLIST" ]; then
    VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$PLIST" 2>/dev/null || true)"
fi
if [ -z "$VERSION" ]; then
    VERSION="$(date +%Y%m%d)-$(git -C "$PROJECT_DIR" rev-parse --short HEAD 2>/dev/null || echo 'dev')"
fi
if [ -z "$BUILD" ]; then
    BUILD="$(git -C "$PROJECT_DIR" rev-list --count HEAD 2>/dev/null || echo '1')"
fi

DMG_NAME="${APP_NAME}-${VERSION}-${BUILD}.dmg"
DMG_PATH="$RELEASE_DIR/$DMG_NAME"

# Clean staging area for DMG assembly.
DMG_STAGING="$RELEASE_DIR/dmg-staging"
rm -rf "$DMG_STAGING"
mkdir -p "$DMG_STAGING"

echo "=== Creating DMG ==="
echo "Source app: $SOURCE_APP"
echo "Version:    $VERSION"
echo "Build:      $BUILD"
echo "Output:     $DMG_PATH"
echo ""

# Copy app with ditto (preserves metadata and extended attributes).
ditto "$SOURCE_APP" "$DMG_STAGING/${APP_NAME}.app"

# Create Applications symlink so users can drag-and-drop install.
ln -s /Applications "$DMG_STAGING/Applications"

# Remove any existing DMG at the target path.
rm -f "$DMG_PATH"

# Create a read/write DMG, then convert to compressed read-only (UDZO).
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

# Compute SHA-256 checksum.
echo ""
echo "--- Computing SHA-256 checksum ---"
SHA256_FILE="${DMG_PATH}.sha256"
shasum -a 256 "$DMG_PATH" | tee "$SHA256_FILE"

# Print mount/contents verification hint.
echo ""
echo "=== DMG created ==="
echo "Path:     $DMG_PATH"
echo "Checksum: $SHA256_FILE"
echo ""
echo "Quick verification (mount + list contents):"
echo "  hdiutil attach \\\"$DMG_PATH\\\" -nobrowse -readonly"
echo "  ls -la /Volumes/$APP_NAME/"
echo ""
echo "To notarize (if signed with Developer ID):"
echo "  ./Scripts/release/notarize-dmg.sh \\\"$DMG_PATH\\\""
