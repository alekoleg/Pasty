#!/bin/bash
# Собирает build/Pasty.app из SwiftPM и подписывает ad-hoc.
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${CONFIG:-release}"
swift build -c "$CONFIG" --product Pasty
BIN_DIR="$(swift build -c "$CONFIG" --show-bin-path)"

APP="build/Pasty.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/Pasty" "$APP/Contents/MacOS/Pasty"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$APP"
echo "Собрано: $APP"
