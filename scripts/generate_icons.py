#!/usr/bin/env python3
"""
Pinberry Icon & Asset Generator
Renders svg vector logos into all required resolutions for Android, Web, and In-App branding.
"""

import os
from pathlib import Path
from PIL import Image
import resvg_py

PROJECT_ROOT = Path(__file__).resolve().parent.parent
DOCS_DIR = PROJECT_ROOT / "docs"
ASSETS_DIR = PROJECT_ROOT / "assets" / "images"
ANDROID_RES_DIR = PROJECT_ROOT / "android" / "app" / "src" / "main" / "res"
WEB_DIR = PROJECT_ROOT / "web"

def read_svg_text(file_path: Path) -> str:
    """Reads SVG text handling UTF-8, UTF-16, or BOM encodings."""
    raw = file_path.read_bytes()
    for encoding in ['utf-8-sig', 'utf-16', 'utf-16-le', 'utf-16-be', 'utf-8']:
        try:
            return raw.decode(encoding)
        except UnicodeDecodeError:
            continue
    raise ValueError(f"Could not decode {file_path}")

def render_svg_to_png(svg_string: str, output_path: Path, width: int, height: int):
    """Renders SVG string to PNG at exact dimensions."""
    output_path.parent.mkdir(parents=True, exist_ok=True)
    png_bytes = resvg_py.svg_to_bytes(
        svg_string=svg_string,
        width=width,
        height=height,
    )
    output_path.write_bytes(png_bytes)
    print(f"  [+] Generated: {output_path.relative_to(PROJECT_ROOT)} ({width}x{height})")

def main():
    print("=" * 60)
    print("Pinberry Icon & Asset Generator")
    print("=" * 60)

    logo_with_bg_path = DOCS_DIR / "pb_logo.svg"
    logo_inapp_path = DOCS_DIR / "pb_logo_inapp.svg"

    if not logo_with_bg_path.exists():
        raise FileNotFoundError(f"Missing {logo_with_bg_path}")
    if not logo_inapp_path.exists():
        raise FileNotFoundError(f"Missing {logo_inapp_path}")

    svg_with_bg = read_svg_text(logo_with_bg_path)
    svg_inapp = read_svg_text(logo_inapp_path)

    # 1. Android App Launcher Icons (from pb_logo.svg with background)
    print("\n[1/3] Generating Android Launcher Icons...")
    android_densities = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }
    for folder, size in android_densities.items():
        out_file = ANDROID_RES_DIR / folder / "ic_launcher.png"
        render_svg_to_png(svg_with_bg, out_file, size, size)

    # 2. Web Icons (from pb_logo.svg with background)
    print("\n[2/3] Generating Web App Icons & Favicons...")
    web_targets = [
        (WEB_DIR / "favicon.png", 64, 64),
        (WEB_DIR / "icons" / "Icon-192.png", 192, 192),
        (WEB_DIR / "icons" / "Icon-512.png", 512, 512),
        (WEB_DIR / "icons" / "Icon-maskable-192.png", 192, 192),
        (WEB_DIR / "icons" / "Icon-maskable-512.png", 512, 512),
    ]
    for out_file, w, h in web_targets:
        render_svg_to_png(svg_with_bg, out_file, w, h)

    logo_mono_path = DOCS_DIR / "pb_logo_mono.svg"
    svg_mono = read_svg_text(logo_mono_path) if logo_mono_path.exists() else svg_inapp

    # 3. In-App Branding Assets (Both inapp color, mono white, and full logo with bg)
    print("\n[3/3] Generating In-App Branding Assets in assets/images/...")
    inapp_sizes = [64, 128, 256, 512, 1024]
    for size in inapp_sizes:
        render_svg_to_png(svg_inapp, ASSETS_DIR / f"logo_inapp_{size}.png", size, size)
        render_svg_to_png(svg_mono, ASSETS_DIR / f"logo_mono_{size}.png", size, size)

    # Main default inapp asset (transparent background)
    render_svg_to_png(svg_inapp, ASSETS_DIR / "logo_inapp.png", 512, 512)
    render_svg_to_png(svg_mono, ASSETS_DIR / "logo_mono.png", 512, 512)
    # Main default full logo (with background)
    render_svg_to_png(svg_with_bg, ASSETS_DIR / "logo_with_bg.png", 512, 512)

    # Clean XML declaration to UTF-8
    svg_inapp_utf8 = svg_inapp.replace('encoding="UTF-16"', 'encoding="UTF-8"').replace('encoding="utf-16"', 'encoding="UTF-8"')
    svg_with_bg_utf8 = svg_with_bg.replace('encoding="UTF-16"', 'encoding="UTF-8"').replace('encoding="utf-16"', 'encoding="UTF-8"')
    svg_mono_utf8 = svg_mono.replace('encoding="UTF-16"', 'encoding="UTF-8"').replace('encoding="utf-16"', 'encoding="UTF-8"')

    # Also save clean UTF-8 SVGs for vector use
    (ASSETS_DIR / "logo_inapp.svg").write_text(svg_inapp_utf8, encoding="utf-8")
    (ASSETS_DIR / "logo_mono.svg").write_text(svg_mono_utf8, encoding="utf-8")
    (ASSETS_DIR / "logo.svg").write_text(svg_with_bg_utf8, encoding="utf-8")
    print(f"  * Saved clean UTF-8 vector: assets/images/logo_inapp.svg")
    print(f"  * Saved clean UTF-8 vector: assets/images/logo_mono.svg")
    print(f"  * Saved clean UTF-8 vector: assets/images/logo.svg")

    print("\nAll icons and branding assets generated successfully!")

if __name__ == "__main__":
    main()
