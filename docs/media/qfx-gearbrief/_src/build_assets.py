"""Render every QFX GearBrief brand asset in one deterministic pass.

Usage:
    python build_assets.py

Outputs land in the parent directory (docs/media/qfx-gearbrief/).
The script is intentionally self-contained: it uses the local _src helpers,
the preserved reference screenshot in sources/, and system fonts only.
"""
from __future__ import annotations

from pathlib import Path

import brandlib
import build_gallery


def main():
    here = Path(__file__).resolve().parent
    print("== QFX GearBrief brand asset build ==")
    print("rendering app icons")
    brandlib.draw_icon_previews(here)
    for name in ("cover", "inspection", "bag", "recommendations", "compatibility"):
        print("rendering", name)
        build_gallery.PAGES[name]()
    print("all assets written to", here.parent)


if __name__ == "__main__":
    main()
