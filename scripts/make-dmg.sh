#!/bin/zsh
# Builds the app and packs it into build/YM-Liquid.dmg with a drag-to-Applications layout.
set -euo pipefail
cd "$(dirname "$0")/.."

./scripts/build-app.sh release

APP="build/YM Liquid.app"
VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Support/Info.plist)
DMG="build/YM-Liquid-$VERSION.dmg"
STAGE="build/dmg-stage"
RW="build/tmp-rw.dmg"
VOL="YM Liquid"

rm -rf "$STAGE" "$DMG" "$RW"
mkdir -p "$STAGE"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"

# Writable image first so the Finder window layout can be set.
hdiutil create -quiet -volname "$VOL" -srcfolder "$STAGE" -fs HFS+ -format UDRW -ov "$RW"
DEV=$(hdiutil attach -readwrite -noverify -noautoopen "$RW" | awk '/Apple_HFS/ {print $1}')
MOUNT="/Volumes/$VOL"

[ -f Support/AppIcon.icns ] && cp Support/AppIcon.icns "$MOUNT/.VolumeIcon.icns" && SetFile -a C "$MOUNT" 2>/dev/null || true

# Window layout: app on the left, Applications on the right. Skipped quietly if Finder automation is not allowed.
osascript <<EOF 2>/dev/null || echo "(оформление окна пропущено — нет доступа к Finder)"
tell application "Finder"
  tell disk "$VOL"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set the bounds of container window to {200, 120, 760, 460}
    set opts to the icon view options of container window
    set arrangement of opts to not arranged
    set icon size of opts to 128
    set position of item "YM Liquid.app" of container window to {140, 160}
    set position of item "Applications" of container window to {420, 160}
    update without registering applications
    delay 1
    close
  end tell
end tell
EOF

sync
hdiutil detach -quiet "$DEV"
hdiutil convert -quiet "$RW" -format UDZO -imagekey zlib-level=9 -o "$DMG"
rm -rf "$RW" "$STAGE"

echo "Готово: $DMG ($(du -h "$DMG" | cut -f1))"
