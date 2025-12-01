#!/bin/bash
# Generate keyboard key icon using ImageMagick

echo "Creating keyboard key icon..."

# Create iconset directory
mkdir -p AppIcon.iconset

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

# Generate all required icon sizes for macOS
create_icon 16 "AppIcon.iconset/icon_16x16.png"
create_icon 32 "AppIcon.iconset/icon_16x16@2x.png"
create_icon 32 "AppIcon.iconset/icon_32x32.png"
create_icon 64 "AppIcon.iconset/icon_32x32@2x.png"
create_icon 128 "AppIcon.iconset/icon_128x128.png"
create_icon 256 "AppIcon.iconset/icon_128x128@2x.png"
create_icon 256 "AppIcon.iconset/icon_256x256.png"
create_icon 512 "AppIcon.iconset/icon_256x256@2x.png"
create_icon 512 "AppIcon.iconset/icon_512x512.png"
create_icon 1024 "AppIcon.iconset/icon_512x512@2x.png"

echo ""
echo "Converting to .icns format..."
iconutil -c icns AppIcon.iconset -o AppIcon.icns

if [ -f "AppIcon.icns" ]; then
    echo "✓ AppIcon.icns created successfully!"
    echo ""
    echo "Cleaning up iconset directory..."
    rm -rf AppIcon.iconset
    echo "✓ Done!"
else
    echo "❌ Failed to create AppIcon.icns"
    exit 1
fi
