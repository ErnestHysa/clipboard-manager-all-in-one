#!/bin/bash
set -euo pipefail

# version-info.sh
#
# Reads version metadata from the app bundle and git, prints a summary.
# Works with either a staged release app or the source Info.plist.
#
# Usage:
#   ./Scripts/release/version-info.sh [path-to-app]
#
# If an app path is given, reads from its embedded Info.plist.
# Otherwise reads from Resources/Info.plist (source).

PROJECT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"

# Determine which Info.plist to read.
APP_PATH="${1:-}"
if [ -n "$APP_PATH" ] && [ -d "$APP_PATH" ]; then
    PLIST="$APP_PATH/Contents/Info.plist"
elif [ -f "$PROJECT_DIR/Resources/Info.plist" ]; then
    PLIST="$PROJECT_DIR/Resources/Info.plist"
else
    echo "ERROR: No Info.plist found."
    exit 1
fi

# Read version fields.
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$PLIST" 2>/dev/null || echo "unknown")"
BUILD="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$PLIST" 2>/dev/null || echo "unknown")"
BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$PLIST" 2>/dev/null || echo "unknown")"
APP_NAME="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleName' "$PLIST" 2>/dev/null || echo "unknown")"
MIN_OS="$(/usr/libexec/PlistBuddy -c 'Print :LSMinimumSystemVersion' "$PLIST" 2>/dev/null || echo "unknown")"

# Read git metadata.
GIT_COMMIT="$(git -C "$PROJECT_DIR" rev-parse --short HEAD 2>/dev/null || echo "unknown")"
GIT_FULL="$(git -C "$PROJECT_DIR" rev-parse HEAD 2>/dev/null || echo "unknown")"
GIT_DIRTY="clean"
if [ -n "$(git -C "$PROJECT_DIR" status --porcelain 2>/dev/null)" ]; then
    GIT_DIRTY="dirty"
fi

# Print summary.
echo "App:           $APP_NAME"
echo "Bundle ID:     $BUNDLE_ID"
echo "Version:       $VERSION"
echo "Build:         $BUILD"
echo "Commit:        $GIT_COMMIT ($GIT_DIRTY)"
echo "Full SHA:      $GIT_FULL"
echo "Min macOS:     $MIN_OS"

# Also print as machine-parseable key=value lines if requested.
if [ "${VERSION_INFO_MACHINE:-0}" = "1" ]; then
    echo ""
    echo "APP_NAME=$APP_NAME"
    echo "BUNDLE_ID=$BUNDLE_ID"
    echo "VERSION=$VERSION"
    echo "BUILD=$BUILD"
    echo "GIT_COMMIT=$GIT_COMMIT"
    echo "GIT_FULL=$GIT_FULL"
    echo "GIT_DIRTY=$GIT_DIRTY"
    echo "MIN_OS=$MIN_OS"
fi
