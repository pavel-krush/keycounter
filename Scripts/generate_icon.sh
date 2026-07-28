#!/bin/bash
#
# Regenerates the retro-keyboard-key app icon straight into the asset catalog.
# Requires ImageMagick (brew install imagemagick). Invoke via `make icon`.

set -euo pipefail
cd "$(dirname "$0")/.."

ICONSET="Resources/Assets.xcassets/AppIcon.appiconset"

if ! command -v magick >/dev/null 2>&1; then
    echo "error: ImageMagick not found — brew install imagemagick" >&2
    exit 1
fi

echo "Creating keyboard key icon in $ICONSET..."
mkdir -p "$ICONSET"

# Function to create a keyboard key icon at a specific size
create_icon() {
    local size=$1
    local filename=$2

    # Create retro keyboard key look
    magick -size ${size}x${size} xc:none \
        \( -size ${size}x${size} xc:none \
           -draw "roundrectangle $(($size/8)),$(($size/8)) $(($size*7/8)),$(($size*7/8)) $(($size/12)),$(($size/12))" \
           -fill '#E6DCC8' \
           -draw "roundrectangle $(($size/8)),$(($size/8)) $(($size*7/8)),$(($size*7/8)) $(($size/12)),$(($size/12))" \
        \) \
        \( -size ${size}x${size} xc:none \
           -fill 'rgba(245,240,230,0.6)' \
           -draw "roundrectangle $(($size/8)),$(($size/8)) $(($size*7/8)),$(($size*3/8)) $(($size/12)),$(($size/12))" \
        \) \
        -composite \
        \( -size ${size}x${size} xc:none \
           -fill 'rgba(180,170,150,0.4)' \
           -draw "roundrectangle $(($size/8)),$(($size*5/8)) $(($size*7/8)),$(($size*7/8)) $(($size/12)),$(($size/12))" \
        \) \
        -composite \
        \( -size ${size}x${size} xc:none \
           -strokewidth $(($size/100 > 1 ? $size/100 : 2)) \
           -stroke '#786E5A' \
           -fill none \
           -draw "roundrectangle $(($size/8)),$(($size/8)) $(($size*7/8)),$(($size*7/8)) $(($size/12)),$(($size/12))" \
        \) \
        -composite \
        \( -background none -fill '#3C3228' \
           -font Helvetica-Bold \
           -pointsize $(($size/2)) \
           -gravity center \
           label:'K' \
           -gravity south -splice 0x$(($size/20)) \
        \) \
        -gravity center -composite \
        "$filename"

    echo "  ✓ Created $filename"
}

# Every size the macOS AppIcon image set expects. Keep in sync with
# Resources/Assets.xcassets/AppIcon.appiconset/Contents.json.
create_icon 16   "$ICONSET/icon_16x16.png"
create_icon 32   "$ICONSET/icon_16x16@2x.png"
create_icon 32   "$ICONSET/icon_32x32.png"
create_icon 64   "$ICONSET/icon_32x32@2x.png"
create_icon 128  "$ICONSET/icon_128x128.png"
create_icon 256  "$ICONSET/icon_128x128@2x.png"
create_icon 256  "$ICONSET/icon_256x256.png"
create_icon 512  "$ICONSET/icon_256x256@2x.png"
create_icon 512  "$ICONSET/icon_512x512.png"
create_icon 1024 "$ICONSET/icon_512x512@2x.png"

echo "✓ Done — rebuild to pick the icon up (make release)."
