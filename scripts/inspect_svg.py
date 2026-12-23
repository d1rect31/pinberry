from pathlib import Path
import re

for name in ['pb_logo_mono.svg', 'pb_logo_inapp.svg', 'pb_logo.svg']:
    p = Path('docs') / name
    txt = p.read_text(encoding='utf-8')
    print("=" * 30, name, "=" * 30)
    for m in re.finditer(r'<style[^>]*>(.*?)</style>', txt, re.DOTALL):
        print("STYLE:\n", m.group(1).strip())
    # print all elements
    for m in re.finditer(r'<path[^>]+>', txt):
        print("PATH:", m.group(0)[:120])
