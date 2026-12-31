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
# Shared App Group for the signed app and its WidgetKit extension.
IDENTITY="${YM_SIGN_IDENTITY:-}"
if [[ -z "$IDENTITY" ]]; then
    IDENTITY=$(security find-identity -v -p codesigning | awk '/"Apple Development: / { if (++n == 1) id=$2 } END { if (n == 1) print id }')
fi
WIDGET_FLAGS=()
if [[ -n "$IDENTITY" && "$IDENTITY" != "-" ]]; then
    WIDGET_FLAGS+=(-D YM_SHARED_WIDGET)
fi
xcrun --sdk macosx swiftc "${WIDGET_FLAGS[@]}" -parse-as-library -application-extension -O \
    -Xlinker -e -Xlinker _NSExtensionMain \
    -target "$(uname -m)-apple-macosx26.0" Support/Widgets/*.swift Sources/YMLiquid/Core/WidgetSnapshot.swift \
    -o "$WIDGET/Contents/MacOS/YMLiquidWidgets"
if [[ -n "$IDENTITY" && "$IDENTITY" != "-" ]]; then
    # The certificate name may end in a personal ID. Read the actual signing team.
    codesign --force --sign "$IDENTITY" "$WIDGET"
    TEAM=$(codesign -dv "$WIDGET" 2>&1 | awk -F= '/^TeamIdentifier=/ {print $2}')
    [[ ${#TEAM} == 10 ]] || { echo "Не удалось определить команду разработчика"; exit 1; }
    GROUP="$TEAM.dev.ymliquid.shared"
    PLIST=/usr/libexec/PlistBuddy
    for target in "$APP" "$WIDGET"; do
        "$PLIST" -c "Add :YMWidgetGroup string $GROUP" "$target/Contents/Info.plist"
    done
    cp Support/Widgets/Entitlements.plist build/widget-entitlements.plist
    cp Support/Widgets/Entitlements.plist build/app-entitlements.plist
    "$PLIST" -c "Clear dict" build/app-entitlements.plist
    for file in build/app-entitlements.plist build/widget-entitlements.plist; do
        "$PLIST" -c "Add :com.apple.security.application-groups array" \
                 -c "Add :com.apple.security.application-groups:0 string $GROUP" "$file"
    done
    codesign --force --sign "$IDENTITY" --entitlements build/widget-entitlements.plist "$WIDGET"
    codesign --force --sign "$IDENTITY" --entitlements build/app-entitlements.plist "$APP"
else
    echo "Локальная подпись без App Group — доступны два виджета быстрого доступа."
    codesign --force --sign - --entitlements Support/Widgets/Entitlements.plist "$WIDGET"
    codesign --force --sign - "$APP"
fi

echo "Готово: $APP"
