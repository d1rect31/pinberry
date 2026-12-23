from pathlib import Path
import resvg_py
from PIL import Image
import io

raw = Path('docs/pb_logo_mono.svg').read_bytes()
for enc in ['utf-8', 'utf-16', 'utf-16-le', 'utf-16-be', 'utf-8-sig']:
    try:
        txt = raw.decode(enc)
        break
    except Exception:
        continue

txt_utf8 = txt.replace('encoding="UTF-16"', 'encoding="UTF-8"').replace('encoding="utf-16"', 'encoding="UTF-8"')
png_data = resvg_py.svg_to_bytes(svg_string=txt_utf8, width=1024, height=1024)
img = Image.open(io.BytesIO(png_data))
bbox = img.getbbox()
print("1024x1024 Bounding Box (left, top, right, bottom):", bbox)
if bbox:
    w = bbox[2] - bbox[0]
    h = bbox[3] - bbox[1]
    print(f"Content dimensions: {w}x{h} ({w/1024*100:.1f}% x {h/1024*100:.1f}%)")
    print(f"Margins - Left: {bbox[0]}, Top: {bbox[1]}, Right: {1024-bbox[2]}, Bottom: {1024-bbox[3]}")
