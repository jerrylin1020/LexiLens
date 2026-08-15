#!/usr/bin/env bash
set -euo pipefail

MODE="${1:-run}"
APP_NAME="LexiLens"
BUNDLE_ID="com.lexilens.prototype"
MIN_SYSTEM_VERSION="14.0"
VERSION="0.1.0"
BUILD_NUMBER="1"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
FINAL_APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
STAGE_DIR="${TMPDIR:-/tmp}/LexiLensBundle"
APP_ICON="$ROOT_DIR/Sources/LexiLens/Resources/AppIcon.icns"
INSTALL_DIR="${INSTALL_DIR:-/Applications}"
INSTALL_APP_BUNDLE="$INSTALL_DIR/$APP_NAME.app"

usage() {
  cat >&2 <<EOF
usage: $0 [run|build|build-release|install-local|reinstall|clean|--debug|--logs|--telemetry|--verify]

Modes:
  run             Build a debug app bundle in dist/ and launch it.
  build           Build a debug app bundle in dist/ without launching.
  build-release   Build a release app bundle in dist/ without launching.
  install-local   Build release and install LexiLens.app into /Applications.
  reinstall       Same as install-local, then launch the installed app.
  clean           Remove SwiftPM build output and dist/.
  --verify        Build debug, run smoke test, launch, and verify process exists.
EOF
  exit 2
}

kill_running_app() {
  pkill -x "$APP_NAME" >/dev/null 2>&1 || true
}

build_swift_package() {
  local configuration="$1"
  if [[ "$configuration" == "release" ]]; then
    swift build -c release >&2
    swift build -c release --show-bin-path
  else
    swift build >&2
    swift build --show-bin-path
  fi
}

write_info_plist() {
  local info_plist="$1"
  cat >"$info_plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key>
  <string>$APP_NAME</string>
  <key>CFBundleIdentifier</key>
  <string>$BUNDLE_ID</string>
  <key>CFBundleName</key>
  <string>$APP_NAME</string>
  <key>CFBundleDisplayName</key>
  <string>$APP_NAME</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleURLTypes</key>
  <array>
    <dict>
      <key>CFBundleURLName</key>
      <string>LexiLens Lookup</string>
      <key>CFBundleURLSchemes</key>
      <array>
        <string>lexilens</string>
      </array>
    </dict>
  </array>
  <key>CFBundleShortVersionString</key>
  <string>$VERSION</string>
  <key>CFBundleVersion</key>
  <string>$BUILD_NUMBER</string>
  <key>LSMinimumSystemVersion</key>
  <string>$MIN_SYSTEM_VERSION</string>
  <key>NSAppleEventsUsageDescription</key>
  <string>LexiLens needs permission to read selected text from Chrome and Safari for quick lookup.</string>
  <key>NSPrincipalClass</key>
  <string>NSApplication</string>
</dict>
</plist>
PLIST
}

copy_swiftpm_resources() {
  local build_dir="$1"
  local app_resources="$2"
  local resource_bundle="$build_dir/LexiLens_LexiLens.bundle"

  if [[ -d "$resource_bundle" ]]; then
    /usr/bin/ditto "$resource_bundle" "$app_resources/$(basename "$resource_bundle")"
  fi
}

build_app_bundle() {
  local configuration="$1"
  local build_dir
  build_dir="$(build_swift_package "$configuration")"

  local app_bundle="$STAGE_DIR/$APP_NAME.app"
  local app_contents="$app_bundle/Contents"
  local app_macos="$app_contents/MacOS"
  local app_resources="$app_contents/Resources"
  local app_binary="$app_macos/$APP_NAME"
  local info_plist="$app_contents/Info.plist"
  local build_binary="$build_dir/$APP_NAME"

  rm -rf "$app_bundle"
  mkdir -p "$DIST_DIR" "$app_macos" "$app_resources"
  cp "$build_binary" "$app_binary"
  chmod +x "$app_binary"
  cp "$APP_ICON" "$app_resources/AppIcon.icns"
  copy_swiftpm_resources "$build_dir" "$app_resources"
  write_info_plist "$info_plist"

  /usr/bin/find "$app_bundle" -name '._*' -delete >/dev/null 2>&1 || true
  /usr/bin/dot_clean "$app_bundle" >/dev/null 2>&1 || true
  /usr/bin/xattr -cr "$app_bundle" >/dev/null 2>&1 || true
  /usr/bin/xattr -d com.apple.FinderInfo "$app_bundle" >/dev/null 2>&1 || true
  /usr/bin/xattr -d 'com.apple.fileprovider.fpfs#P' "$app_bundle" >/dev/null 2>&1 || true
  /usr/bin/codesign --force --deep --sign - "$app_bundle" >/dev/null

  rm -rf "$FINAL_APP_BUNDLE"
  /usr/bin/ditto "$app_bundle" "$FINAL_APP_BUNDLE"

  mkdir -p "$DIST_DIR/chrome-extension"
  cp -R "$ROOT_DIR/browser-extension/chrome/"* "$DIST_DIR/chrome-extension/"

  printf '%s\n' "$FINAL_APP_BUNDLE"
}

open_app() {
  local app_bundle="$1"
  /usr/bin/open "$app_bundle"
}

install_local_app() {
  local app_bundle="$1"
  kill_running_app
  rm -rf "$INSTALL_APP_BUNDLE"
  /usr/bin/ditto "$app_bundle" "$INSTALL_APP_BUNDLE"
  /usr/bin/xattr -cr "$INSTALL_APP_BUNDLE" >/dev/null 2>&1 || true
  printf '%s\n' "$INSTALL_APP_BUNDLE"
}

case "$MODE" in
  run)
    kill_running_app
    APP_BUNDLE="$(build_app_bundle debug)"
    open_app "$APP_BUNDLE"
    ;;
  build)
    build_app_bundle debug
    ;;
  build-release)
    build_app_bundle release
    ;;
  install-local)
    APP_BUNDLE="$(build_app_bundle release)"
    install_local_app "$APP_BUNDLE"
    ;;
  reinstall)
    APP_BUNDLE="$(build_app_bundle release)"
    INSTALLED_APP="$(install_local_app "$APP_BUNDLE")"
    open_app "$INSTALLED_APP"
    ;;
  clean)
    rm -rf "$ROOT_DIR/.build" "$DIST_DIR" "$STAGE_DIR"
    ;;
  --debug|debug)
    kill_running_app
    APP_BUNDLE="$(build_app_bundle debug)"
    lldb -- "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
    ;;
  --logs|logs)
    kill_running_app
    APP_BUNDLE="$(build_app_bundle debug)"
    open_app "$APP_BUNDLE"
    /usr/bin/log stream --info --style compact --predicate "process == \"$APP_NAME\""
    ;;
  --telemetry|telemetry)
    kill_running_app
    APP_BUNDLE="$(build_app_bundle debug)"
    open_app "$APP_BUNDLE"
    /usr/bin/log stream --info --style compact --predicate "subsystem == \"$BUNDLE_ID\""
    ;;
  --verify|verify)
    kill_running_app
    APP_BUNDLE="$(build_app_bundle debug)"
    "$APP_BUNDLE/Contents/MacOS/$APP_NAME" --lookup-smoke-test
    open_app "$APP_BUNDLE"
    sleep 1
    pgrep -x "$APP_NAME" >/dev/null
    ;;
  *)
    usage
    ;;
esac
