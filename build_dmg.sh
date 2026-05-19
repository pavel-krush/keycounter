#!/bin/bash

# KeyCounter DMG Build Script

echo "========================================="
echo "  Building KeyCounter DMG Package"
echo "========================================="

# Configuration
APP_NAME="KeyCounter"
DMG_NAME="${APP_NAME}.dmg"
DMG_TEMP="${APP_NAME}_temp.dmg"
VOLUME_NAME="${APP_NAME}"
DMG_DIR="dmg_build"

# Build the app first
echo ""
echo "Step 1: Building application..."
./build.sh

if [ ! -d "${APP_NAME}.app" ]; then
    echo "❌ Build failed! ${APP_NAME}.app not found."
    exit 1
fi

echo ""
echo "Step 2: Creating DMG staging directory..."

# Clean up previous DMG build artifacts
rm -rf "$DMG_DIR"
rm -f "$DMG_NAME" "$DMG_TEMP"

# Create staging directory
mkdir -p "$DMG_DIR"

# Copy app bundle to staging directory
echo "Copying ${APP_NAME}.app to staging directory..."
cp -R "${APP_NAME}.app" "$DMG_DIR/"

# Create Applications symlink for easy installation
echo "Creating Applications folder symlink..."
ln -s /Applications "$DMG_DIR/Applications"

echo ""
echo "Step 3: Creating DMG image..."

# Create temporary DMG
hdiutil create -volname "$VOLUME_NAME" \
    -srcfolder "$DMG_DIR" \
    -ov \
    -format UDRW \
    "$DMG_TEMP"

if [ $? -ne 0 ]; then
    echo "❌ Failed to create temporary DMG!"
    exit 1
fi

# Mount the temporary DMG
echo "Mounting temporary DMG for customization..."
MOUNT_DIR=$(hdiutil attach -readwrite -noverify -noautoopen "$DMG_TEMP" | grep '/Volumes/' | sed 's/.*\/Volumes/\/Volumes/')

if [ -z "$MOUNT_DIR" ]; then
    echo "❌ Failed to mount temporary DMG!"
    exit 1
fi

echo "Mounted at: $MOUNT_DIR"

# Set custom icon position and window properties using AppleScript
echo "Setting DMG window properties..."
osascript <<EOT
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
        set position of item "${APP_NAME}.app" of container window to {125, 150}
        set position of item "Applications" of container window to {375, 150}
        update without registering applications
        delay 1
    end tell
end tell
EOT

# Ensure changes are written
sync

# Unmount the temporary DMG
echo "Unmounting temporary DMG..."
hdiutil detach "$MOUNT_DIR"

echo ""
echo "Step 4: Converting to compressed final DMG..."

# Convert to compressed, read-only DMG
hdiutil convert "$DMG_TEMP" \
    -format UDZO \
    -imagekey zlib-level=9 \
    -o "$DMG_NAME"

if [ $? -eq 0 ]; then
    # Clean up
    echo "Cleaning up temporary files..."
    rm -rf "$DMG_DIR"
    rm -f "$DMG_TEMP"

    # Get DMG size
    DMG_SIZE=$(du -h "$DMG_NAME" | cut -f1)

    echo ""
    echo "========================================="
    echo "  ✓ DMG Build Successful!"
    echo "========================================="
    echo ""
    echo "DMG file: $DMG_NAME"
    echo "Size: $DMG_SIZE"
    echo ""
    echo "To test the DMG:"
    echo "  open $DMG_NAME"
    echo ""
    echo "To distribute:"
    echo "  Upload $DMG_NAME to your distribution platform"
    echo ""
else
    echo "❌ Failed to convert DMG to final format!"
    rm -rf "$DMG_DIR"
    rm -f "$DMG_TEMP"
    exit 1
fi
