#!/bin/bash

# KeyCounter Build Script

echo "========================================="
echo "  Building KeyCounter for macOS"
echo "========================================="

# Define app bundle structure
APP_NAME="KeyCounter.app"
APP_BUNDLE="$APP_NAME/Contents"
APP_MACOS="$APP_BUNDLE/MacOS"
APP_RESOURCES="$APP_BUNDLE/Resources"

# Clean previous build
if [ -d "$APP_NAME" ]; then
    echo "Cleaning previous build..."
    rm -rf "$APP_NAME"
fi

# Create app bundle directories
echo "Creating app bundle structure..."
mkdir -p "$APP_MACOS"
mkdir -p "$APP_RESOURCES"

# Compile the Swift application
echo "Compiling Swift code..."
swiftc -O -o "$APP_MACOS/keycounter" \
    main.swift Layout.swift HeatmapView.swift GraphView.swift EventTracker.swift Store.swift AppDelegate.swift \
    -framework Cocoa -framework ApplicationServices

if [ $? -eq 0 ]; then
    echo "✓ Compilation successful!"

    # Copy Info.plist
    echo "Copying Info.plist..."
    cp Info.plist "$APP_BUNDLE/"

    # Copy icon if it exists
    if [ -f "AppIcon.icns" ]; then
        echo "Copying app icon..."
        cp AppIcon.icns "$APP_RESOURCES/"
        echo "✓ Icon installed!"
    else
        echo "⚠ Warning: AppIcon.icns not found. Run ./generate_icon.sh first."
    fi

    # Code sign the application. Prefer a persistent self-signed identity so
    # that TCC (Accessibility permissions) survives across rebuilds. Falls
    # back to ad-hoc, in which case each build needs to re-grant permission.
    SIGN_IDENTITY="KeyCounter Self-Signed"
    if security find-certificate -c "$SIGN_IDENTITY" >/dev/null 2>&1; then
        echo "Code signing with identity: $SIGN_IDENTITY"
        codesign --force --deep --sign "$SIGN_IDENTITY" "$APP_NAME"
    else
        echo "Code signing (ad-hoc — run ./setup_signing.sh once for stable permissions)..."
        codesign --force --deep --sign - "$APP_NAME"
    fi

    if [ $? -eq 0 ]; then
        echo "✓ Code signing successful!"
    else
        echo "⚠ Warning: Code signing failed. Accessibility permissions may not persist."
    fi

    echo ""
    echo "✓ Build successful!"
    echo ""
    echo "App bundle created: $APP_NAME"
    echo ""
    echo "To run the application:"
    echo "  open $APP_NAME"
    echo "  or: ./$APP_NAME/Contents/MacOS/keycounter"
    echo ""
    echo "Note: You'll need to grant Accessibility permissions"
    echo "when prompted, or manually in System Settings."
else
    echo "❌ Build failed!"
    exit 1
fi
