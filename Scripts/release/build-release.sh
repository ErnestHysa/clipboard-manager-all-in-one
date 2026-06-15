#!/bin/bash
set -euo pipefail

# build-release.sh
#
# Builds the app for release into a clean staging directory.
# Runs swift test, builds the .app bundle, copies it to Release/staging/.
# Does NOT sign the app. Run sign-app.sh separately for Developer ID signing.

PROJECT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
APP_NAME="ClipboardManagerAllInOne"
BUILD_DIR="$PROJECT_DIR/.build"
APP_BUNDLE="$BUILD_DIR/${APP_NAME}.app"
STAGING_DIR="$PROJECT_DIR/Release/staging"
STAGING_APP="$STAGING_DIR/${APP_NAME}.app"

echo "=== Release build (unsigned) ==="
echo "Project: $PROJECT_DIR"
echo ""

cd "$PROJECT_DIR"

echo "--- Running unit tests ---"
swift test

echo ""
echo "--- Building .app bundle ---"
"$PROJECT_DIR/Scripts/build-app.sh"

if [ ! -d "$APP_BUNDLE" ]; then
    echo "ERROR: App bundle not found at $APP_BUNDLE after build."
    exit 1
fi

echo ""
echo "--- Copying app to release staging ---"
rm -rf "$STAGING_DIR"
mkdir -p "$STAGING_DIR"
cp -R "$APP_BUNDLE" "$STAGING_APP"

echo ""
echo "=== Release staging complete ==="
echo "App: $STAGING_APP"
echo ""
echo "Next steps:"
echo "  Sign:     DEVELOPER_ID_APPLICATION=\"...\" ./Scripts/release/sign-app.sh"
echo "  Package:  ./Scripts/release/make-dmg.sh"
