"""Rebuild the four transparent PNG variants from the original SVG.

Install: python -m pip install CairoSVG==2.8.2 Pillow==12.3.0
Run: python build_icons.py
CairoSVG also requires the native Cairo library.
"""
from pathlib import Path
from io import BytesIO

import cairosvg
from PIL import Image

root = Path(__file__).resolve().parent
source = root / "QFXGearBrief_Icon.svg"
master = cairosvg.svg2png(url=str(source), output_width=1024, output_height=1024)
(root / "QFXGearBrief_Icon_1024.png").write_bytes(master)
with Image.open(BytesIO(master)) as image:
    rgba = image.convert("RGBA")
    for size in (512, 256, 64):
        rgba.resize((size, size), Image.Resampling.LANCZOS).save(
            root / f"QFXGearBrief_Icon_{size}.png", format="PNG"
        )
print("Created 1024, 512, 256 and 64 px RGBA PNG icons.")
