# QFX GearBrief — Brand & Listing Assets

Prepared 2026-12-15 for the QFX GearBrief CurseForge listing. All outputs live in this folder. No addon code, TOC, README or workflow files were touched.

## Asset index

| File | Dimensions | Status | Purpose |
| --- | --- | --- | --- |
| `qfx-gearbrief-icon-512.png` | 512×512 | **Generated artwork** — original vector-style emblem, no screenshot crop | CurseForge project icon / high-resolution avatar |
| `qfx-gearbrief-icon-256.png` | 256×256 | **Generated artwork** — same master source, independently downsampled | Compact icon for listings and widget contexts |
| `qfx-gearbrief-cover-overview-1600x900.png` | 1600×900 | **Generated brand graphic** — no game screenshot | Gallery cover / overview |
| `qfx-gearbrief-gear-inspection-1600x900.png` | 1600×900 | **Generated frame + one real in-game screenshot** (labeled) | Gear inspection feature |
| `qfx-gearbrief-bag-upgrade-finder-1600x900.png` | 1600×900 | **Generated schematic illustration** — explicitly not a screenshot | Bag upgrade finder feature |
| `qfx-gearbrief-recommendations-stat-targets-1600x900.png` | 1600×900 | **Generated schematic illustration** — no real character data | Recommendations, custom targets and tie marks |
| `qfx-gearbrief-compatibility-overview-1600x900.png` | 1600×900 | **Generated overview diagram** — no screenshot | UI compatibility, languages and commands |

Suggested gallery order: cover → gear inspection → bag upgrade finder → recommendations & targets → compatibility. Use `qfx-gearbrief-icon-512.png` as the project icon.

## Design system

- **Palette:** deep navy/charcoal `#070E1B`–`#0F1B2F`; gold `#F5C566` / `#FFE6A8`; cyan `#50E0F0` / `#A6F4FD`; supporting mint `#56EBA0` for upgrade cues; off-white `#F4F8FE`.
- **Typography:** DIN Next LT Pro Bold for headlines, Segoe UI family for body copy, Consolas for technical labels, Microsoft YaHei for the Chinese language names. These fonts are rendered locally from system files and are not redistributed.
- **Craft:** every graphic is drawn procedurally with Pillow 12.3.0, rendered at 2× resolution and Lanczos-downsampled to its final size. Consistent 88 px page margins, gold section kickers, cyan/gold registration marks and matching footer system.
- **Icon:** gold gear + cyan magnifier + shield/check lens, no lettering or micro-text. The 512 and 256 versions are generated from a 2048 px master; the 64 px silhouette was reviewed for legibility. Icons are RGBA PNGs with transparent rounded corners.

## Screenshot status & attribution

One real screenshot is used, only in `qfx-gearbrief-gear-inspection-1600x900.png`.

- **Source:** existing CurseForge attachment  
  `https://media.forgecdn.net/attachments/2031/18/a7bed6f21ee343229d97d169deafc4f0-png.png`
- **Retrieved:** 2026-12-15  
- **Preserved copy:** `sources/curseforge-existing-gear-panel-original.png`  
- **Original size:** 425×534 px, palette PNG, 94,514 bytes  
- **SHA-256:** `7c0a9a2187edeac205d71ee69d8e388e6f565c509d470a5994d6b2788d3ac94c`
- **Treatment:** displayed uncropped at 484×609 px (1.14× nearest-fit scale with Lanczos), rounded inner mask, inside a generated frame. UI pixels, labels and character data inside the screenshot are unchanged; only the surrounding frame, glow, badge and copy are generated.
- **Disclosure on image:** the frame carries an `EXISTING IN-GAME SCREENSHOT` badge, the caption reads “Existing CurseForge screenshot · shown uncropped inside a generated frame,” and the footer says “REAL UI SCREENSHOT IN FRAME.”
- **Historical context:** this is the pre-existing listing image, so it may show older UI/data conventions. It is not presented as a newly captured current-build screenshot. No new in-game screenshots were fabricated.

All other imagery is original generated artwork. The bag and recommendation mock panels are **schematic illustrations**: their slots, item glyphs, labels, priorities and target values are illustrative, contain no real item or character data, and are visibly labeled `SCHEMATIC ILLUSTRATION · NOT A GAME SCREENSHOT`.

## Honest product copy used in the graphics

- Reference labels are **specialization reference picks**, not rules. Available picks vary by specialization, season and content type.
- **Tie marks (≈) are display-only.** They change only the displayed priority. **Custom stat targets are personal tracking.** Neither retunes reference order or upgrade-finder scoring. This is stated in the graphics and repeated in the recommendation panel’s bottom reminder.
- Bag upgrade highlighting is a **decision aid — not a DPS simulation or loot promise**.
- Compatibility copy distinguishes **core/standalone** use from **optional** styling and bag overlays. Optional integrations are shown as conditional on the related addon being enabled or installed.
- Product facts reflected here: WoW **Retail**; UI languages English / Simplified Chinese / Traditional Chinese; Russian settings are partial and unlisted text falls back to English; install folder **QFXGearBrief**; primary slash command **`/gearbrief`**, with `/gearbrief threshold N` for the secondary-stat comparison tolerance (0–100).
- The graphics avoid absolute or overstated claims, fake-screenshot language, and any implication that tracking aids change scoring.

## Validation

Every PNG was opened with Pillow, decoded with `verify()` and re-opened with `load()`, then checked for exact pixel dimensions and non-empty pixel data.

| File | Pixels | Mode | Bytes | SHA-256 |
| --- | --- | --- | ---: | --- |
| `qfx-gearbrief-icon-512.png` | 512×512 | RGBA | 179,492 | `b62061bae805f9faf29212b442ee8cb183f73c04529a3d54bdd5cfc345525b11` |
| `qfx-gearbrief-icon-256.png` | 256×256 | RGBA | 66,736 | `cf0a054e2abca38e44fecc5f82123f1c444e21305ac861dd4fb8079e3ab410e7` |
| `qfx-gearbrief-cover-overview-1600x900.png` | 1600×900 | RGB | 1,103,711 | `601e872bad325b35c3d2ae0efc8f99ec145996b48f0d74bf6660cb62226e61b1` |
| `qfx-gearbrief-gear-inspection-1600x900.png` | 1600×900 | RGB | 1,270,319 | `4504137f964d6d708f29e4ebd26c4fd000ed0dd6d538d04253ca23841c5b1a13` |
| `qfx-gearbrief-bag-upgrade-finder-1600x900.png` | 1600×900 | RGB | 1,053,832 | `ef6f8042f5d57d1b11609e5bc6c2e03a8dd1a47572391bdea1a0ddc1b38c2b9d` |
| `qfx-gearbrief-recommendations-stat-targets-1600x900.png` | 1600×900 | RGB | 955,959 | `0f8f33b2e7fb9fa119638826328c00052beedc6b5aa600a744a6ca0dae5171a8` |
| `qfx-gearbrief-compatibility-overview-1600x900.png` | 1600×900 | RGB | 1,001,545 | `7a863c6c98231803e3535365ca6d31a96a528aebcdf85adeaf0ab99b86f1b805` |

Verifier result: **PASS**. All key pages were reviewed visually at full 1600×900, and the icon was reviewed at 512, 256 and 64 px.

## Rebuilding

From this folder, with the bundled DSH Python runtime (Pillow + NumPy available):

```powershell
python _src/build_assets.py
python _src/verify_assets.py
```

`_src/` contains the drawing helpers, page builders and verifier. `sources/` preserves the original screenshot used for attribution. The delivered PNGs at the folder root are the only files intended for upload.
