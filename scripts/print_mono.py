from pathlib import Path

txt = Path('docs/pb_logo_mono.svg').read_text(encoding='utf-8', errors='ignore')
print(txt)
