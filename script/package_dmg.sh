#!/usr/bin/env bash
set -euo pipefail

APP_NAME="LexiLens"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
DMG_PATH="$DIST_DIR/$APP_NAME.dmg"
TMP_DIR="${TMPDIR:-/tmp}/LexiLensDMG"

echo "Packaging DMG for $APP_NAME..."

# 1. Ensure the app bundle exists (build-release if not)
if [ ! -d "$APP_BUNDLE" ]; then
  echo "App bundle not found at $APP_BUNDLE. Building..."
  "$ROOT_DIR/script/build_and_run.sh" build-release
fi

# 2. Setup clean temporary directory
rm -rf "$TMP_DIR"
mkdir -p "$TMP_DIR"

# 3. Copy App bundle and create symlink to Applications folder
echo "Copying app bundle..."
cp -R "$APP_BUNDLE" "$TMP_DIR/"

echo "Creating symlink to /Applications..."
ln -s /Applications "$TMP_DIR/Applications"

# 4. Create DMG using hdiutil
echo "Creating DMG image..."
rm -f "$DMG_PATH"
hdiutil create -volname "$APP_NAME" -srcfolder "$TMP_DIR" -ov -format UDZO "$DMG_PATH"

# 5. Clean up
rm -rf "$TMP_DIR"

echo "DMG created successfully at: $DMG_PATH"
