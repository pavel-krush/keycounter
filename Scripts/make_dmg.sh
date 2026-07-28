#!/bin/bash
#
# Wraps an already-built KeyCounter.app into a compressed DMG with the usual
# drag-to-Applications layout.
#
# Usage: Scripts/make_dmg.sh <path/to/KeyCounter.app> [output.dmg]
# Normally invoked via `make dmg`.

set -euo pipefail

APP_PATH="${1:?usage: make_dmg.sh <path/to/KeyCounter.app> [output.dmg]}"
DMG_PATH="${2:-KeyCounter.dmg}"

if [ ! -d "$APP_PATH" ]; then
    echo "error: $APP_PATH not found — build it first (make release)" >&2
    exit 1
fi

APP_NAME=$(basename "$APP_PATH" .app)
VOLUME_NAME="$APP_NAME"
STAGING=$(mktemp -d)
TEMP_DMG=$(mktemp -u).dmg
trap 'rm -rf "$STAGING" "$TEMP_DMG"' EXIT

echo "Staging $APP_PATH..."
ditto "$APP_PATH" "$STAGING/$APP_NAME.app"
ln -s /Applications "$STAGING/Applications"

echo "Creating read-write image..."
hdiutil create -volname "$VOLUME_NAME" -srcfolder "$STAGING" -ov -format UDRW "$TEMP_DMG" >/dev/null

MOUNT_DIR=$(hdiutil attach -readwrite -noverify -noautoopen "$TEMP_DMG" \
    | grep '/Volumes/' | sed 's|.*/Volumes|/Volumes|')
if [ -z "$MOUNT_DIR" ]; then
    echo "error: failed to mount the temporary image" >&2
    exit 1
fi

echo "Arranging the window at $MOUNT_DIR..."
osascript <<EOT || echo "warning: could not set the window layout (Finder automation permission?)"
tell application "Finder"
    tell disk "$VOLUME_NAME"
        open
        set current view of container window to icon view
        set toolbar visible of container window to false
        set statusbar visible of container window to false
        set bounds of container window to {100, 100, 600, 400}
        set viewOptions to the icon view options of container window
        set arrangement of viewOptions to not arranged
        set icon size of viewOptions to 128
        set position of item "$APP_NAME.app" of container window to {125, 150}
        set position of item "Applications" of container window to {375, 150}
        update without registering applications
        delay 1
        close
    end tell
end tell
EOT

sync
hdiutil detach "$MOUNT_DIR" >/dev/null

echo "Compressing..."
rm -f "$DMG_PATH"
hdiutil convert "$TEMP_DMG" -format UDZO -imagekey zlib-level=9 -o "$DMG_PATH" >/dev/null

echo "✓ $DMG_PATH ($(du -h "$DMG_PATH" | cut -f1))"
