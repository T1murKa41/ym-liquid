#!/bin/zsh
# Builds the app and packs it into build/YM-Liquid-<version>.dmg:
# custom background, disk icon, and a drag-to-Applications layout.
set -euo pipefail
cd "$(dirname "$0")/.."

./scripts/build-app.sh release
swift scripts/make-dmg-background.swift >/dev/null

APP="build/YM Liquid.app"
VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Support/Info.plist)
DMG="build/YM-Liquid-$VERSION.dmg"
STAGE="build/dmg-stage"
RW="build/tmp-rw.dmg"
VOL="YM Liquid $VERSION"

# Detach a leftover volume from an interrupted run.
[ -d "/Volumes/$VOL" ] && hdiutil detach -quiet -force "/Volumes/$VOL" || true
rm -rf "$STAGE" "$DMG" "$RW"
mkdir -p "$STAGE/.background"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
cp build/dmg-background.tiff "$STAGE/.background/background.tiff"

# Writable image first so the Finder window layout can be set.
hdiutil create -quiet -volname "$VOL" -srcfolder "$STAGE" -fs HFS+ -format UDRW -size 60m -ov "$RW"
ATTACH=$(hdiutil attach -readwrite -noverify -noautoopen "$RW" 2>/dev/null)
DEV=$(echo "$ATTACH" | awk '/Apple_HFS/ {print $1}')
MOUNT=$(echo "$ATTACH" | awk -F'\t' '/Apple_HFS/ {print $NF}')
DISK_NAME=$(basename "$MOUNT")


# Window: 600×400 background, app on the left, Applications on the right (must match make-dmg-background.swift).
osascript <<EOF || echo "(оформление окна пропущено — разрешите Терминалу управлять Finder)"
tell application "Finder"
  tell disk "$DISK_NAME"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set the bounds of container window to {200, 120, 800, 548}
    set opts to the icon view options of container window
    set arrangement of opts to not arranged
    set icon size of opts to 112
    set text size of opts to 13
    set background picture of opts to file ".background:background.tiff"
    set position of item "YM Liquid.app" of container window to {160, 215}
    set position of item "Applications" of container window to {440, 215}
    update without registering applications
    delay 2
    close
  end tell
end tell
EOF

# Custom disk icon — after the Finder step, because Finder removes .VolumeIcon.icns while laying out the window.
if [ -f Support/AppIcon.icns ]; then
  cp Support/AppIcon.icns "$MOUNT/.VolumeIcon.icns"
  SetFile -a C "$MOUNT" 2>/dev/null || true
fi

chmod -Rf go-w "$MOUNT" || true
sync
hdiutil detach -quiet "$DEV" || hdiutil detach -quiet -force "$DEV"
hdiutil convert -quiet "$RW" -format UDZO -imagekey zlib-level=9 -o "$DMG"
rm -rf "$RW" "$STAGE"

# Icon for the .dmg file itself in Finder.
if [ -f Support/AppIcon.icns ]; then
  swift - "$DMG" Support/AppIcon.icns <<'SWIFT' 2>/dev/null || true
import AppKit
let a = CommandLine.arguments
NSWorkspace.shared.setIcon(NSImage(contentsOfFile: a[2]), forFile: a[1], options: [])
SWIFT
fi

echo "Готово: $DMG ($(du -h "$DMG" | cut -f1))"
