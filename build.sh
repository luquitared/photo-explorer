#!/bin/bash
# Build PhotoExplorer.app — a real macOS .app bundle wrapping the Swift Package executable.
set -euo pipefail

cd "$(dirname "$0")"

CONFIG="${CONFIG:-release}"
APP_NAME="Photo Explorer"
EXE_NAME="PhotoExplorer"
BUILD_DIR=".build"
APP_DIR="$BUILD_DIR/$APP_NAME.app"

echo "▶︎ Building Swift package ($CONFIG)…"
swift build -c "$CONFIG"

BIN_PATH="$(swift build -c "$CONFIG" --show-bin-path)"

echo "▶︎ Assembling app bundle at $APP_DIR"
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS"
mkdir -p "$APP_DIR/Contents/Resources"

cp "$BIN_PATH/$EXE_NAME" "$APP_DIR/Contents/MacOS/$EXE_NAME"
cp Resources/Info.plist "$APP_DIR/Contents/Info.plist"

# Ad-hoc sign so macOS will let us launch it locally.
codesign --force --sign - "$APP_DIR" >/dev/null 2>&1 || true

echo "✅ Built $APP_DIR"
echo "   Run it with:  open \"$APP_DIR\""
