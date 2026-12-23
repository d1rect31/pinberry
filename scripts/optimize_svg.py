#!/usr/bin/env python3
"""
Pinberry SVG Optimizer & Tight-Box Generator
- Converts SVGs to clean UTF-8
- Re-centers and fits viewBox tightly around the actual vector artwork
- Optimizes via SVGO
- Generates all resolution icons for Android, Web, and In-App
"""

import subprocess
import io
import re
import xml.etree.ElementTree as ET
from pathlib import Path
from PIL import Image
import resvg_py

PROJECT_ROOT = Path(__file__).resolve().parent.parent
DOCS_DIR = PROJECT_ROOT / "docs"
ASSETS_DIR = PROJECT_ROOT / "assets" / "images"

def read_svg_as_utf8(p: Path) -> str:
    raw = p.read_bytes()
    for enc in ['utf-8', 'utf-16', 'utf-16-le', 'utf-16-be', 'utf-8-sig']:
        try:
            txt = raw.decode(enc)
            txt = txt.replace('encoding="UTF-16"', 'encoding="UTF-8"').replace('encoding="utf-16"', 'encoding="UTF-8"')
            return txt
        except Exception:
            continue
    raise ValueError(f"Could not read {p}")

def get_tight_viewbox(svg_text: str, padding_percent: float = 0.03) -> tuple[float, float, float, float]:
    """Renders SVG to find exact alpha bounding box and map back to original coordinates."""
    root = ET.fromstring(svg_text)
    vb_str = root.attrib.get('viewBox', '0 0 1080 1080')
    orig_x, orig_y, orig_w, orig_h = [float(v) for v in vb_str.split()]
    
    render_size = 2048
    png_bytes = resvg_py.svg_to_bytes(svg_string=svg_text, width=render_size, height=render_size)
    img = Image.open(io.BytesIO(png_bytes))
    bbox = img.getbbox()
    if not bbox:
        return orig_x, orig_y, orig_w, orig_h
    
    left_ratio = bbox[0] / render_size
    top_ratio = bbox[1] / render_size
    right_ratio = bbox[2] / render_size
    bottom_ratio = bbox[3] / render_size
    
    content_x = orig_x + left_ratio * orig_w
    content_y = orig_y + top_ratio * orig_h
    content_w = (right_ratio - left_ratio) * orig_w
    content_h = (bottom_ratio - top_ratio) * orig_h
    
    # Add minimal optical padding
    pad_x = content_w * padding_percent
    pad_y = content_h * padding_percent
    
    new_x = content_x - pad_x
    new_y = content_y - pad_y
    new_w = content_w + 2 * pad_x
    new_h = content_h + 2 * pad_y
    
    return new_x, new_y, new_w, new_h

def adjust_viewbox(svg_text: str, padding_percent: float = 0.03) -> str:
    vx, vy, vw, vh = get_tight_viewbox(svg_text, padding_percent)
    new_vb = f"{vx:.2f} {vy:.2f} {vw:.2f} {vh:.2f}"
    
    # Replace viewBox in svg tag
    return re.sub(r'viewBox="[^"]+"', f'viewBox="{new_vb}"', svg_text, count=1)

def main():
    print("=" * 60)
    print("Pinberry SVG Tight-Fitting & SVGO Optimization")
    print("=" * 60)

    # 1. Read input SVGs
    mono_raw = read_svg_as_utf8(DOCS_DIR / "pb_logo_mono.svg")
    inapp_raw = read_svg_as_utf8(DOCS_DIR / "pb_logo_inapp.svg")
    logo_bg_raw = read_svg_as_utf8(DOCS_DIR / "pb_logo.svg")

    # 2. Adjust viewBox to tight bounds
    print("\n[1/4] Calculating tight viewBoxes for artwork...")
    mono_tight = adjust_viewbox(mono_raw, padding_percent=0.03)
    inapp_tight = adjust_viewbox(inapp_raw, padding_percent=0.03)

    # Save to assets/images
    ASSETS_DIR.mkdir(parents=True, exist_ok=True)
    (ASSETS_DIR / "logo_mono.svg").write_text(mono_tight, encoding="utf-8")
    (ASSETS_DIR / "logo_inapp.svg").write_text(inapp_tight, encoding="utf-8")
    (ASSETS_DIR / "logo.svg").write_text(logo_bg_raw, encoding="utf-8")
    
    # Save normalized versions to docs
    (DOCS_DIR / "pb_logo_mono.svg").write_text(mono_tight, encoding="utf-8")
    (DOCS_DIR / "pb_logo_inapp.svg").write_text(inapp_tight, encoding="utf-8")
    (DOCS_DIR / "pb_logo.svg").write_text(logo_bg_raw, encoding="utf-8")

    # 3. Run SVGO
    print("\n[2/4] Running SVGO optimizer...")
    for f in [ASSETS_DIR / "logo_mono.svg", ASSETS_DIR / "logo_inapp.svg", ASSETS_DIR / "logo.svg",
             DOCS_DIR / "pb_logo_mono.svg", DOCS_DIR / "pb_logo_inapp.svg", DOCS_DIR / "pb_logo.svg"]:
        subprocess.run(["npx", "-y", "svgo", str(f), "-o", str(f)], cwd=PROJECT_ROOT, shell=True, check=True)

    # 4. Generate all PNG resolution tiers
    print("\n[3/4] Re-generating PNG resolutions...")
    subprocess.run(["python", "scripts/generate_icons.py"], cwd=PROJECT_ROOT, check=True)

    print("\nAll vector and raster assets tightly fitted and optimized!")

if __name__ == "__main__":
    main()
