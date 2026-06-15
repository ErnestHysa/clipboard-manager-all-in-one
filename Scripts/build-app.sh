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

# Remove old bundle
rm -rf "$APP_BUNDLE"

# Create .app bundle structure
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

# Copy executable
cp "$EXECUTABLE" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

# Copy Info.plist
cp "$PROJECT_DIR/Resources/Info.plist" "$APP_BUNDLE/Contents/Info.plist"

echo ""
echo "Build complete: $APP_BUNDLE"
echo "Run with: open \"$APP_BUNDLE\""
