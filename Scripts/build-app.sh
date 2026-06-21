#!/bin/bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="ClipboardManagerAllInOne"
BUNDLE_NAME="Clipboard Manager All In One"
BUNDLE_ID="com.local.clipboard-manager-all-in-one"
BUILD_CONFIG="${1:-release}"
BUILD_DIR="$PROJECT_DIR/.build"
APP_BUNDLE="$BUILD_DIR/${APP_NAME}.app"

echo "Building ${BUNDLE_NAME} (${BUILD_CONFIG})..."

cd "$PROJECT_DIR"

# Build with SwiftPM
swift build -c "$BUILD_CONFIG"

# Determine the build output path
BIN_PATH="$(swift build -c "$BUILD_CONFIG" --show-bin-path)"
EXECUTABLE="$BIN_PATH/$APP_NAME"

if [ ! -f "$EXECUTABLE" ]; then
    echo "ERROR: Built executable not found at $EXECUTABLE"
    exit 1
fi

# Validate Info.plist has LSUIElement before bundling
PLIST="$PROJECT_DIR/Resources/Info.plist"
if [ ! -f "$PLIST" ]; then
    echo "ERROR: Info.plist not found at $PLIST"
    exit 1
fi
if ! /usr/libexec/PlistBuddy -c "Print :LSUIElement" "$PLIST" 2>/dev/null | grep -qi "true"; then
    echo "ERROR: Info.plist is missing LSUIElement=true — app would show a Dock icon."
    exit 1
fi

# Compute build number from git commit count (stable, monotonically increasing).
# Falls back to the source Info.plist CFBundleVersion value if git is unavailable.
GIT_COMMIT_COUNT="$(git -C "$PROJECT_DIR" rev-list --count HEAD 2>/dev/null || echo "")"
if [ -n "$GIT_COMMIT_COUNT" ] && [ "$GIT_COMMIT_COUNT" -gt 0 ] 2>/dev/null; then
    BUILD_NUMBER="$GIT_COMMIT_COUNT"
else
    BUILD_NUMBER="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$PLIST" 2>/dev/null || echo "1")"
fi

echo "Build number: $BUILD_NUMBER"

# Remove old bundle
rm -rf "$APP_BUNDLE"

# Create .app bundle structure
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

# Copy executable into Contents/MacOS
cp "$EXECUTABLE" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

# Copy Info.plist into Contents/ and update CFBundleVersion
cp "$PLIST" "$APP_BUNDLE/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD_NUMBER" "$APP_BUNDLE/Contents/Info.plist"

# Copy any resources from Resources/ (excluding Info.plist) into Contents/Resources
if [ -d "$PROJECT_DIR/Resources" ]; then
    find "$PROJECT_DIR/Resources" -mindepth 1 -maxdepth 1 \
        ! -name "Info.plist" \
        ! -name "Entitlements.plist" \
        -exec cp -R {} "$APP_BUNDLE/Contents/Resources/" \; 2>/dev/null || true
fi

# Verify the bundle is well-formed
if [ ! -f "$APP_BUNDLE/Contents/MacOS/$APP_NAME" ]; then
    echo "ERROR: Executable not copied to Contents/MacOS"
    exit 1
fi
if [ ! -f "$APP_BUNDLE/Contents/Info.plist" ]; then
    echo "ERROR: Info.plist not copied to Contents/"
    exit 1
fi

# Seal the app bundle with an ad-hoc signature so the bundle gets a
# real _CodeSignature/CodeResources file. A linker-only signature (what
# swift build produces) has no bundle seal and fails codesign --verify
# --deep --strict, which verify-release.sh runs against the DMG payload.
# Ad-hoc (-) is the right identity for local QA builds.
echo "--- Sealing app bundle with ad-hoc signature ---"
codesign --force --deep --sign - "$APP_BUNDLE"

echo ""
echo "Build complete: $APP_BUNDLE"
echo "Run with: open \"$APP_BUNDLE\""
