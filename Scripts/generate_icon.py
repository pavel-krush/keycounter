#!/usr/bin/env python3
"""
Generate an icon that looks like an old keyboard button for KeyCounter
"""

from PIL import Image, ImageDraw, ImageFont
import os

def create_keyboard_key_icon(size):
    """Create a retro keyboard key icon at specified size"""
    img = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # Padding
    padding = size // 8

    # Key dimensions
    key_x1 = padding
    key_y1 = padding
    key_x2 = size - padding
    key_y2 = size - padding

    # Shadow (bottom right)
    shadow_offset = size // 40
    draw.rounded_rectangle(
        [key_x1 + shadow_offset, key_y1 + shadow_offset,
         key_x2 + shadow_offset, key_y2 + shadow_offset],
        radius=size // 12,
        fill=(80, 80, 80, 180)
    )

    # Main key body (retro beige color)
    draw.rounded_rectangle(
        [key_x1, key_y1, key_x2, key_y2],
        radius=size // 12,
        fill=(230, 220, 200, 255)
    )

    # Top highlight for 3D effect
    highlight_height = (key_y2 - key_y1) // 3
    draw.rounded_rectangle(
        [key_x1, key_y1, key_x2, key_y1 + highlight_height],
        radius=size // 12,
        fill=(245, 240, 230, 200)
    )

    # Bottom shadow for depth
    shadow_height = (key_y2 - key_y1) // 6
    draw.rounded_rectangle(
        [key_x1, key_y2 - shadow_height, key_x2, key_y2],
        radius=size // 12,
        fill=(180, 170, 150, 100)
    )

    # Border for definition
    draw.rounded_rectangle(
        [key_x1, key_y1, key_x2, key_y2],
        radius=size // 12,
        outline=(120, 110, 90, 255),
        width=max(1, size // 100)
    )

    # Letter "K" on the key
    try:
        # Try to use a system font
        font_size = size // 2
        try:
            font = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", font_size)
        except:
            font = ImageFont.truetype("/System/Library/Fonts/Supplemental/Arial.ttf", font_size)
    except:
        # Fallback to default font
        font = ImageFont.load_default()

    text = "K"

    # Get text bounding box for centering
    bbox = draw.textbbox((0, 0), text, font=font)
    text_width = bbox[2] - bbox[0]
    text_height = bbox[3] - bbox[1]

    text_x = (size - text_width) // 2 - bbox[0]
    text_y = (size - text_height) // 2 - bbox[1] + size // 20

    # Text shadow
    draw.text((text_x + 2, text_y + 2), text, fill=(100, 90, 70, 200), font=font)
    # Main text
    draw.text((text_x, text_y), text, fill=(60, 50, 40, 255), font=font)

    return img

def create_iconset():
    """Create all required icon sizes for macOS"""
    sizes = [
        (16, 1), (16, 2),    # 16x16 @1x and @2x
        (32, 1), (32, 2),    # 32x32 @1x and @2x
        (128, 1), (128, 2),  # 128x128 @1x and @2x
        (256, 1), (256, 2),  # 256x256 @1x and @2x
        (512, 1), (512, 2),  # 512x512 @1x and @2x
    ]

    # Create iconset directory
    iconset_dir = "AppIcon.iconset"
    if not os.path.exists(iconset_dir):
        os.makedirs(iconset_dir)

    print("Generating icon images...")
    for base_size, scale in sizes:
        actual_size = base_size * scale
        img = create_keyboard_key_icon(actual_size)

        if scale == 1:
            filename = f"icon_{base_size}x{base_size}.png"
        else:
            filename = f"icon_{base_size}x{base_size}@{scale}x.png"

        filepath = os.path.join(iconset_dir, filename)
        img.save(filepath, "PNG")
        print(f"  ✓ Created {filename}")

    print(f"\nIconset created in {iconset_dir}/")
    print("Run 'iconutil -c icns AppIcon.iconset' to create the .icns file")

if __name__ == "__main__":
    create_iconset()
