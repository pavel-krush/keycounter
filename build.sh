#!/bin/bash
#
# KeyCounter build script — compiles the sources straight into an .app bundle.

set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="KeyCounter.app"
APP_BUNDLE="$APP_NAME/Contents"
APP_MACOS="$APP_BUNDLE/MacOS"
APP_RESOURCES="$APP_BUNDLE/Resources"
SIGN_IDENTITY="KeyCounter Self-Signed"

echo "Building $APP_NAME..."

rm -rf "$APP_NAME"
mkdir -p "$APP_MACOS" "$APP_RESOURCES"

# Whole-module compilation, so source order does not matter.
swiftc -O -whole-module-optimization -o "$APP_MACOS/keycounter" \
    ./*.swift \
    -framework Cocoa -framework ApplicationServices

cp Info.plist "$APP_BUNDLE/"

if [ -f "AppIcon.icns" ]; then
    cp AppIcon.icns "$APP_RESOURCES/"
else
    echo "⚠ AppIcon.icns not found — run ./generate_icon.sh first."
fi

# Prefer a persistent self-signed identity so that TCC (Accessibility
# permission) survives rebuilds. Ad-hoc signing means re-granting every time.
if security find-identity -v -p codesigning | grep -qF "$SIGN_IDENTITY"; then
    echo "Signing with '$SIGN_IDENTITY'..."
    codesign --force --sign "$SIGN_IDENTITY" "$APP_NAME" \
        || echo "⚠ Signing failed (locked keychain?) — Accessibility permission may reset."
else
    echo "Signing ad-hoc — run ./setup_signing.sh once for stable permissions."
    codesign --force --sign - "$APP_NAME" || echo "⚠ Ad-hoc signing failed."
fi

echo "✓ Built $APP_NAME — run it with: open $APP_NAME"
