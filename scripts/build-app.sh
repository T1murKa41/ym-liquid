#!/bin/zsh
# Builds "build/YM Liquid.app" from the Swift package.
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${1:-release}"
swift build -c "$CONFIG"
BIN_DIR="$(swift build -c "$CONFIG" --show-bin-path)"

APP="build/YM Liquid.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/YMLiquid" "$APP/Contents/MacOS/YMLiquid"
cp Support/Info.plist "$APP/Contents/Info.plist"
[ -f Support/AppIcon.icns ] && cp Support/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
WIDGET="$APP/Contents/PlugIns/YMLiquidWidgets.appex"
mkdir -p "$WIDGET/Contents/MacOS"
cp Support/Widgets/Info.plist "$WIDGET/Contents/Info.plist"
xcrun --sdk macosx swiftc -parse-as-library -application-extension -O \
    -target "$(uname -m)-apple-macosx26.0" Support/Widgets/YMLiquidWidgets.swift \
    -o "$WIDGET/Contents/MacOS/YMLiquidWidgets"
codesign --force --sign - --entitlements Support/Widgets/Entitlements.plist "$WIDGET"
codesign --force --sign - "$APP" >/dev/null

echo "Готово: $APP"
