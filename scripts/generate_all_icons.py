#!/usr/bin/env python3
"""
Pinberry Complete Icon & Logo Generator
Generates:
1. Base master assets (icon_foreground.png, icon_legacy.png)
2. Android adaptive icons (drawable-* & colors.xml)
3. Android legacy mipmaps (mipmap-*)
4. iOS AppIcon set (AppIcon.appiconset/*)
5. Web icons & favicons (web/*)
6. In-app logos (assets/images/*)
"""

import json
from pathlib import Path
from PIL import Image, ImageDraw
import resvg_py

PROJECT_ROOT = Path(__file__).resolve().parent.parent
DOCS_DIR = PROJECT_ROOT / "docs"
ASSETS_ICON_DIR = PROJECT_ROOT / "assets" / "icon"
ASSETS_IMAGES_DIR = PROJECT_ROOT / "assets" / "images"
ANDROID_RES_DIR = PROJECT_ROOT / "android" / "app" / "src" / "main" / "res"
IOS_APPICON_DIR = PROJECT_ROOT / "ios" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset"
WEB_DIR = PROJECT_ROOT / "web"

BG_HEX = "#E04D6D"
BG_RGB = (224, 77, 109) # #E04D6D

def read_svg(path: Path) -> str:
    raw = path.read_bytes()
    for enc in ['utf-8-sig', 'utf-16', 'utf-16-le', 'utf-8']:
        try:
            return raw.decode(enc)
        except UnicodeDecodeError:
            continue
    raise ValueError(f"Could not decode {path}")

def make_circle_icon(img: Image.Image) -> Image.Image:
    """Creates circular masked version of an image."""
    mask = Image.new('L', img.size, 0)
    draw = ImageDraw.Draw(mask)
    draw.ellipse([0, 0, img.size[0], img.size[1]], fill=255)
    out = Image.new('RGBA', img.size, (0, 0, 0, 0))
    out.paste(img.convert('RGBA'), (0, 0), mask)
    return out

def main():
    print("=" * 60)
    print("Pinberry Icon & Logo Generator (#E04D6D with Safe Padding)")
    print("=" * 60)

    # 1. Master graphic extraction
    # Render docs/icon_foreground.svg at 1024x1024
    svg_fg_path = DOCS_DIR / "icon_foreground.svg"
    if not svg_fg_path.exists():
        raise FileNotFoundError(f"Missing {svg_fg_path}")

    svg_text = read_svg(svg_fg_path)
    raw_png_bytes = resvg_py.svg_to_bytes(svg_string=svg_text, width=1024, height=1024)
    rendered_raw = Image.open(__import__('io').BytesIO(raw_png_bytes)).convert('RGBA')

    # Crop to tight content bounding box
    bbox = rendered_raw.getbbox()
    strawberry_tight = rendered_raw.crop(bbox)
    print(f"[*] Tight strawberry dimensions: {strawberry_tight.size}")

    # Scale to ~54% of 1024 canvas (width 552px, height ~460px)
    # This guarantees 23% margin on left/right and 27% margin on top/bottom,
    # ensuring ZERO pixels are cropped by Samsung squircle (68%) or Circle (61%).
    target_w = 552
    target_h = int(strawberry_tight.height * (target_w / strawberry_tight.width))
    resized = strawberry_tight.resize((target_w, target_h), Image.Resampling.LANCZOS)
    pos_x = (1024 - target_w) // 2
    pos_y = (1024 - target_h) // 2

    # 2. Master Icon Files
    ASSETS_ICON_DIR.mkdir(parents=True, exist_ok=True)

    # Master Foreground (Transparent)
    master_fg = Image.new('RGBA', (1024, 1024), (0, 0, 0, 0))
    master_fg.paste(resized, (pos_x, pos_y), resized)
    master_fg_path = ASSETS_ICON_DIR / "icon_foreground.png"
    master_fg.save(master_fg_path, "PNG")
    print(f"[+] Saved master foreground: {master_fg_path.relative_to(PROJECT_ROOT)}")

    # Master Legacy / Full Icon (Solid #E04D6D, RGB - no alpha for iOS App Store)
    master_legacy = Image.new('RGB', (1024, 1024), BG_RGB)
    master_legacy.paste(resized, (pos_x, pos_y), resized)
    master_legacy_path = ASSETS_ICON_DIR / "icon_legacy.png"
    master_legacy.save(master_legacy_path, "PNG")
    print(f"[+] Saved master legacy: {master_legacy_path.relative_to(PROJECT_ROOT)}")

    # 3. Android Adaptive Foreground Icons (108dp canvas)
    android_fg_densities = {
        "drawable-mdpi": 108,
        "drawable-hdpi": 162,
        "drawable-xhdpi": 216,
        "drawable-xxhdpi": 324,
        "drawable-xxxhdpi": 432,
    }
    print("\n[Android] Generating adaptive foreground icons...")
    for folder, size in android_fg_densities.items():
        out_dir = ANDROID_RES_DIR / folder
        out_dir.mkdir(parents=True, exist_ok=True)
        out_file = out_dir / "ic_launcher_foreground.png"
        fg_resized = master_fg.resize((size, size), Image.Resampling.LANCZOS)
        fg_resized.save(out_file, "PNG")
        print(f"  [+] {out_file.relative_to(PROJECT_ROOT)} ({size}x{size})")

    # 4. Android Adaptive Background Color in values/colors.xml
    colors_xml_path = ANDROID_RES_DIR / "values" / "colors.xml"
    colors_xml_path.parent.mkdir(parents=True, exist_ok=True)
    colors_xml_content = f"""<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ic_launcher_background">{BG_HEX}</color>
</resources>
"""
    colors_xml_path.write_text(colors_xml_content, encoding='utf-8')
    print(f"[+] Updated colors.xml with background color: {BG_HEX}")

    # 5. Android Legacy Mipmap Icons (both square and round)
    android_mipmap_densities = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }
    print("\n[Android] Generating legacy mipmap icons...")
    for folder, size in android_mipmap_densities.items():
        out_dir = ANDROID_RES_DIR / folder
        out_dir.mkdir(parents=True, exist_ok=True)
        
        # Square
        out_square = out_dir / "ic_launcher.png"
        sq = master_legacy.resize((size, size), Image.Resampling.LANCZOS)
        sq.save(out_square, "PNG")
        
        # Round
        out_round = out_dir / "ic_launcher_round.png"
        rnd = make_circle_icon(sq)
        rnd.save(out_round, "PNG")
        print(f"  [+] {folder}: ic_launcher.png and ic_launcher_round.png ({size}x{size})")

    # 6. iOS AppIcon set
    print("\n[iOS] Generating AppIcon set in ios/Runner/Assets.xcassets/AppIcon.appiconset...")
    contents_path = IOS_APPICON_DIR / "Contents.json"
    if contents_path.exists():
        contents_data = json.loads(contents_path.read_text(encoding='utf-8'))
        for item in contents_data.get('images', []):
            filename = item.get('filename')
            size_str = item.get('size', '20x20')
            scale_str = item.get('scale', '1x')
            
            size_pt = float(size_str.split('x')[0])
            scale = float(scale_str.replace('x', ''))
            px = int(round(size_pt * scale))
            
            if filename:
                out_path = IOS_APPICON_DIR / filename
                ios_icon = master_legacy.resize((px, px), Image.Resampling.LANCZOS)
                ios_icon.save(out_path, "PNG")
                print(f"  [+] iOS: {filename} ({px}x{px})")

    # 7. Web Icons & Favicon
    print("\n[Web] Generating web icons and favicon...")
    WEB_DIR.mkdir(parents=True, exist_ok=True)
    web_icons_dir = WEB_DIR / "icons"
    web_icons_dir.mkdir(parents=True, exist_ok=True)

    web_targets = [
        (WEB_DIR / "favicon.png", 64),
        (web_icons_dir / "Icon-192.png", 192),
        (web_icons_dir / "Icon-512.png", 512),
        (web_icons_dir / "Icon-maskable-192.png", 192),
        (web_icons_dir / "Icon-maskable-512.png", 512),
    ]
    for path, sz in web_targets:
        w_img = master_legacy.resize((sz, sz), Image.Resampling.LANCZOS)
        w_img.save(path, "PNG")
        print(f"  [+] Web: {path.relative_to(PROJECT_ROOT)} ({sz}x{sz})")

    # 8. In-App Brand Logos (assets/images/logo_with_bg.png, etc.)
    print("\n[Branding] Updating in-app logos in assets/images/...")
    ASSETS_IMAGES_DIR.mkdir(parents=True, exist_ok=True)
    
    logo_with_bg_file = ASSETS_IMAGES_DIR / "logo_with_bg.png"
    logo_with_bg = master_legacy.resize((512, 512), Image.Resampling.LANCZOS)
    logo_with_bg.save(logo_with_bg_file, "PNG")
    print(f"  [+] Saved {logo_with_bg_file.relative_to(PROJECT_ROOT)}")

    # Update docs/pb_logo.svg and assets/images/logo.svg background to #E04D6D
    pb_logo_path = DOCS_DIR / "pb_logo.svg"
    if pb_logo_path.exists():
        pb_svg_content = read_svg(pb_logo_path)
        # Replace background fill color #ad1220 with #e04d6d
        pb_svg_updated = pb_svg_content.replace("#ad1220", "#e04d6d").replace("#AD1220", "#e04d6d")
        pb_svg_updated = pb_svg_updated.replace("#c32428", "#e04d6d")
        pb_logo_path.write_text(pb_svg_updated, encoding='utf-8')
        (ASSETS_IMAGES_DIR / "logo.svg").write_text(pb_svg_updated, encoding='utf-8')
        print(f"  [+] Updated SVG background in docs/pb_logo.svg and assets/images/logo.svg to {BG_HEX}")

    print("\n" + "=" * 60)
    print("ALL ICONS & LOGOS SUCCESSFULLY GENERATED WITH #E04D6D & SAFE PADDING!")
    print("=" * 60)

if __name__ == "__main__":
    main()
