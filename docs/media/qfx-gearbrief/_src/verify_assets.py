"""Validate the delivered PNG assets: dimensions, decoding and checksums."""
from __future__ import annotations

import hashlib
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
EXPECTED = [
    ("qfx-gearbrief-icon-512.png", (512, 512)),
    ("qfx-gearbrief-icon-256.png", (256, 256)),
    ("qfx-gearbrief-cover-overview-1600x900.png", (1600, 900)),
    ("qfx-gearbrief-gear-inspection-1600x900.png", (1600, 900)),
    ("qfx-gearbrief-bag-upgrade-finder-1600x900.png", (1600, 900)),
    ("qfx-gearbrief-recommendations-stat-targets-1600x900.png", (1600, 900)),
    ("qfx-gearbrief-compatibility-overview-1600x900.png", (1600, 900)),
]


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def main():
    all_ok = True
    print("| File | Dimensions | Mode | Bytes | SHA-256 |")
    print("| --- | --- | --- | ---: | --- |")
    for name, expected in EXPECTED:
        path = ROOT / name
        if not path.exists():
            print(f"MISSING: {name}")
            all_ok = False
            continue
        with Image.open(path) as im:
            fmt, size, mode = im.format, im.size, im.mode
            im.verify()
        with Image.open(path) as im2:
            im2.load()
            extrema = im2.convert("RGB").getextrema()
        ok = fmt == "PNG" and size == expected and all(lo != hi for lo, hi in extrema)
        all_ok &= ok
        print(f"| {name} | {size[0]}×{size[1]} | {mode} | {path.stat().st_size} | {sha256(path)} |")
        if not ok:
            print(f"  FAIL format={fmt} expected={expected} extrema={extrema}")
    src = ROOT / "sources" / "curseforge-existing-gear-panel-original.png"
    with Image.open(src) as im:
        print(f"\nReference screenshot: {im.size[0]}×{im.size[1]} {im.mode} {src.stat().st_size} bytes")
        print("SHA-256:", sha256(src))
    print("\nRESULT:", "PASS" if all_ok else "FAIL")


if __name__ == "__main__":
    main()
