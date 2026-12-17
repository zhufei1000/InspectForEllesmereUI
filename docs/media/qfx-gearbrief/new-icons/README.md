# QFX GearBrief — alternate icon

New transparent armor / magnifier / green upgrade arrow icon. The original SVG is stored here. PNG files are reproducible from the SVG using the included script (they are not committed yet).

```sh
python -m pip install CairoSVG==2.8.2 Pillow==12.3.0
python docs/media/qfx-gearbrief/new-icons/build_icons.py
```

CairoSVG requires native Cairo; use a suitable Python environment with Cairo installed. The script writes four square RGBA PNGs (1024, 512, 256 and 64 px) next to the SVG. The original exports were reproduced byte-for-byte with the above versions and the original rendering environment; native library differences may affect output bytes.

For Codex: keep this folder as design source. Convert the desired PNG to a WoW-compatible BLP or 32-bit TGA with alpha and place the runtime asset in the addon's texture directory. Update the relevant TOC IconTexture and UI references only when explicitly implementing the new icon. Do not remove the prior brand assets or publish a release as part of importing these sources.
