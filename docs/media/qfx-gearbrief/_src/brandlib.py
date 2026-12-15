"""Shared drawing helpers for the QFX GearBrief brand assets.

All coordinates are expressed in logical pixels. Canvas internally renders at
S x resolution and downsamples with Lanczos so rounded shapes stay crisp.
Requires Pillow + numpy (bundled DSH Python runtime).
"""
from __future__ import annotations

import math
import os
from functools import lru_cache
from pathlib import Path
from typing import Iterable, Sequence

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONT_DIR = Path(os.environ.get("WINDIR", r"C:\Windows")) / "Fonts"

FONT_FILES = {
    "din-bold": "DINNextLTPro-Bold.ttf",
    "din-med": "DINNextLTPro-Medium.ttf",
    "din-reg": "DINNextLTPro-Regular.ttf",
    "din-light": "DINNextLTPro-Light.ttf",
    "segoe": "segoeui.ttf",
    "segoe-b": "segoeuib.ttf",
    "segoe-sb": "seguisb.ttf",
    "segoe-light": "segoeuil.ttf",
    "mono": "consola.ttf",
    "mono-b": "consolab.ttf",
    "zh": "msyh.ttc",
    "zh-b": "msyhbd.ttc",
}

# ----------------------------------------------------------------------------
# Brand palette
# ----------------------------------------------------------------------------
BG_TOP = (8, 16, 31)
BG_BOTTOM = (4, 8, 16)
NAVY_950 = (4, 9, 19)
NAVY_900 = (7, 14, 27)
NAVY_850 = (10, 19, 35)
NAVY_800 = (13, 25, 45)
NAVY_700 = (18, 34, 60)
CARD = (15, 27, 47)
CARD_SOFT = (13, 24, 42)
LINE = (36, 55, 86)
LINE_SOFT = (28, 43, 69)

GOLD = (245, 197, 102)
GOLD_LIGHT = (255, 230, 168)
GOLD_PALE = (255, 243, 208)
GOLD_DEEP = (182, 125, 46)
GOLD_SHADE = (111, 73, 25)
CYAN = (80, 224, 240)
CYAN_LIGHT = (166, 244, 253)
CYAN_PALE = (221, 251, 255)
CYAN_DEEP = (27, 143, 168)
CYAN_SHADE = (12, 77, 101)
GREEN = (86, 235, 160)
GREEN_LIGHT = (184, 253, 216)
GREEN_DEEP = (26, 139, 94)
WHITE = (244, 248, 254)
TEXT = (216, 227, 243)
TEXT_SOFT = (172, 188, 212)
MUTED = (128, 147, 177)
DIM = (88, 107, 139)


# ----------------------------------------------------------------------------
# Color helpers
# ----------------------------------------------------------------------------
def alpha(color: Sequence[int], a: int) -> tuple[int, int, int, int]:
    return (color[0], color[1], color[2], max(0, min(255, int(a))))


def mix(c1: Sequence[int], c2: Sequence[int], t: float) -> tuple[int, int, int]:
    t = max(0.0, min(1.0, t))
    return tuple(int(round(c1[i] * (1 - t) + c2[i] * t)) for i in range(3))


def with_alpha_suffix(color: Sequence[int], a: int) -> tuple[int, int, int, int]:
    if len(color) == 4:
        return (color[0], color[1], color[2], int(color[3] * a / 255))
    return alpha(color, a)


def _gradient_array(w: int, h: int, colors: Sequence[Sequence[int]], direction: str) -> np.ndarray:
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    tx = xx / max(1, w - 1)
    ty = yy / max(1, h - 1)
    if direction == "h":
        t = tx
    elif direction == "v":
        t = ty
    elif direction == "diag":
        t = np.clip((tx * 0.78 + ty) / 1.78, 0, 1)
    elif direction == "anti":
        t = np.clip((tx * 0.78 + (1 - ty)) / 1.78, 0, 1)
    elif direction == "radial":
        dx = tx * 2 - 1
        dy = ty * 2 - 1
        t = np.clip(np.sqrt(dx * dx + dy * dy) / 1.4142, 0, 1)
    else:
        raise ValueError(direction)
    cols = [np.array(c[:3], dtype=np.float32) for c in colors]
    n = len(cols)
    if n == 1:
        rgb = np.broadcast_to(cols[0], (h, w, 3)).copy()
    elif n == 2:
        rgb = cols[0] * (1 - t[..., None]) + cols[1] * t[..., None]
    else:
        seg = min(n - 2, 1)
        seg_t = t * (n - 1)
        idx0 = np.clip(np.floor(seg_t).astype(int), 0, n - 2)
        frac = (seg_t - idx0)[..., None]
        c0 = np.array(cols, dtype=np.float32)[idx0]
        c1 = np.array(cols, dtype=np.float32)[idx0 + 1]
        rgb = c0 * (1 - frac) + c1 * frac
    return np.clip(rgb, 0, 255).astype(np.uint8)


def gradient_rgba(w: int, h: int, colors: Sequence[Sequence[int]], direction: str = "diag") -> Image.Image:
    arr = _gradient_array(w, h, colors, direction)
    rgba = np.dstack([arr, np.full((h, w), 255, dtype=np.uint8)])
    return Image.fromarray(rgba, "RGBA")


@lru_cache(maxsize=256)
def get_font(name: str, size: int) -> ImageFont.FreeTypeFont:
    path = FONT_DIR / FONT_FILES[name]
    return ImageFont.truetype(str(path), size=size)


# ----------------------------------------------------------------------------
# Backgrounds
# ----------------------------------------------------------------------------
def make_studio_background(
    logical_w: int = 1600,
    logical_h: int = 900,
    S: int = 2,
    gold_pos=(1320, 80),
    cyan_pos=(1180, 820),
    gold_strength: float = 0.115,
    cyan_strength: float = 0.12,
    grid: bool = True,
) -> Image.Image:
    """Deep navy studio backdrop with soft gold/cyan glows, vignette and grid."""
    W, H = logical_w * S, logical_h * S
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    xn = xx / (W - 1)
    yn = yy / (H - 1)
    top = np.array([8, 17, 33], dtype=np.float32)
    bot = np.array([3, 7, 15], dtype=np.float32)
    base = top * (1 - yn[..., None]) + bot * yn[..., None]
    # subtle horizontal light falloff (brighter towards upper-left/centre)
    base += (np.exp(-((xn - 0.34) / 0.62) ** 2) * np.exp(-((yn - 0.20) / 0.55) ** 2) * 6.0)[..., None]

    def add_glow(cx, cy, rx, ry, col, strength):
        g = np.exp(-(((xx - cx * S) / (rx * S)) ** 2 + ((yy - cy * S) / (ry * S)) ** 2))
        return g[..., None] * np.array(col, dtype=np.float32) * strength

    base += add_glow(gold_pos[0], gold_pos[1], 470, 360, (246, 183, 82), gold_strength)
    base += add_glow(cyan_pos[0], cyan_pos[1], 490, 380, (34, 190, 224), cyan_strength)
    base += add_glow(140, 900, 380, 300, (24, 92, 139), 0.06)

    if grid:
        # fine blueprint lattice; integer multiples keep it quiet and precise
        for x in range(0, W, 48 * S):
            major = (x // S) % 192 == 0
            strength = 0.034 if major else 0.014
            base[:, x, :] += (np.array([120, 170, 230], dtype=np.float32) * strength)
        for y in range(0, H, 48 * S):
            major = (y // S) % 192 == 0
            strength = 0.030 if major else 0.013
            base[y, :, :] += (np.array([120, 170, 230], dtype=np.float32) * strength)
        # tiny registration crosses at major intersections
        for gx in range(0, logical_w + 1, 192):
            for gy in range(0, logical_h + 1, 192):
                px, py = gx * S, gy * S
                c = np.array([126, 172, 226], dtype=np.float32) * 0.10
                r = 4 * S
                base[max(0, py - 1):min(H, py + 2), max(0, px - r):min(W, px + r + 1), :] += c
                base[max(0, py - r):min(H, py + r + 1), max(0, px - 1):min(W, px + 2), :] += c

    # vignette
    vx = (xn - 0.5) * 2
    vy = (yn - 0.5) * 2
    vig = np.clip(np.sqrt(vx * vx + vy * vy) - 0.55, 0, 1)
    base *= (1 - 0.42 * vig[..., None])
    # gentle deterministic grain to prevent banding
    rng = np.random.default_rng(1977 + logical_w)
    base += rng.normal(0, 0.72, size=(H, W, 1)).astype(np.float32)
    rgb = np.clip(base, 0, 255).astype(np.uint8)
    rgba = np.dstack([rgb, np.full((H, W), 255, dtype=np.uint8)])
    return Image.fromarray(rgba, "RGBA")


# ----------------------------------------------------------------------------
# Canvas wrapper
# ----------------------------------------------------------------------------
class Canvas:
    def __init__(self, w: int, h: int, S: int = 2, bg: Image.Image | None = None):
        self.w, self.h, self.S = w, h, S
        self.W, self.H = w * S, h * S
        if bg is not None:
            if bg.size != (self.W, self.H):
                bg = bg.resize((self.W, self.H), Image.Resampling.LANCZOS)
            self.img = bg.convert("RGBA")
        else:
            self.img = Image.new("RGBA", (self.W, self.H), (0, 0, 0, 0))

    # -- basic log->internal helpers -----------------------------------------
    def _box(self, box):
        return tuple(int(round(v * self.S)) for v in box)

    def _w(self, width: float) -> int:
        return max(1, int(round(width * self.S)))

    @staticmethod
    def _fill(fill):
        if fill is None:
            return None
        if len(fill) == 3:
            return (fill[0], fill[1], fill[2], 255)
        return tuple(fill)

    def new_layer(self) -> Image.Image:
        return Image.new("RGBA", (self.W, self.H), (0, 0, 0, 0))

    def composite(self, layer: Image.Image, blur: float = 0.0, offset=(0.0, 0.0)):
        """Alpha-composite *layer* onto the canvas, optionally blurred + offset."""
        if blur > 0:
            layer = layer.filter(ImageFilter.GaussianBlur(blur * self.S))
        if offset != (0.0, 0.0):
            shifted = Image.new("RGBA", layer.size, (0, 0, 0, 0))
            shifted.paste(layer, (int(round(offset[0] * self.S)), int(round(offset[1] * self.S))))
            layer = shifted
        self.img = Image.alpha_composite(self.img, layer)

    # -- primitives -----------------------------------------------------------
    def rr(self, box, radius, fill=None, outline=None, width=1.0, layer=None):
        d = ImageDraw.Draw(layer if layer is not None else self.img)
        d.rounded_rectangle(
            self._box(box), radius=int(round(radius * self.S)),
            fill=self._fill(fill), outline=self._fill(outline), width=self._w(width),
        )

    def rect(self, box, fill=None, outline=None, width=1.0, layer=None):
        d = ImageDraw.Draw(layer if layer is not None else self.img)
        d.rectangle(self._box(box), fill=self._fill(fill), outline=self._fill(outline), width=self._w(width))

    def ellipse(self, box, fill=None, outline=None, width=1.0, layer=None):
        d = ImageDraw.Draw(layer if layer is not None else self.img)
        d.ellipse(self._box(box), fill=self._fill(fill), outline=self._fill(outline), width=self._w(width))

    def polygon(self, points, fill=None, outline=None, layer=None):
        d = ImageDraw.Draw(layer if layer is not None else self.img)
        pts = [(int(round(x * self.S)), int(round(y * self.S))) for x, y in points]
        d.polygon(pts, fill=self._fill(fill), outline=self._fill(outline))

    def line(self, points, fill, width=1.0, layer=None, joint="curve"):
        d = ImageDraw.Draw(layer if layer is not None else self.img)
        pts = [(int(round(x * self.S)), int(round(y * self.S))) for x, y in points]
        d.line(pts, fill=self._fill(fill), width=self._w(width), joint=joint)

    def arc(self, box, start, end, fill, width=1.0, layer=None):
        d = ImageDraw.Draw(layer if layer is not None else self.img)
        d.arc(self._box(box), start=start, end=end, fill=self._fill(fill), width=self._w(width))

    def rrect_gradient(self, box, radius, colors, direction="diag", alpha_val=255, outline=None,
                       outline_width=1.0, inner_glow=None, shadow=None):
        """Rounded rectangle with gradient fill. Args in logical px."""
        if shadow:
            self._rr_shadow(box, radius, **shadow)
        x0, y0, x1, y1 = self._box(box)
        w, h = max(1, x1 - x0), max(1, y1 - y0)
        r = int(round(radius * self.S))
        mask = Image.new("L", (w, h), 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), radius=r, fill=255)
        grad = gradient_rgba(w, h, colors, direction)
        layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        layer.paste(grad, (0, 0), mask)
        if alpha_val < 255:
            a = layer.getchannel("A").point(lambda p: int(p * alpha_val / 255))
            layer.putalpha(a)
        self.img.alpha_composite(layer, (x0, y0))
        if outline:
            self.rr(box, radius, outline=outline, width=outline_width)

    def _rr_shadow(self, box, radius, blur=18, offset=(0, 10), color=(0, 0, 0), alpha_val=150):
        layer = self.new_layer()
        x0, y0, x1, y1 = self._box(box)
        dx, dy = int(round(offset[0] * self.S)), int(round(offset[1] * self.S))
        ImageDraw.Draw(layer).rounded_rectangle(
            (x0 + dx, y0 + dy, x1 + dx, y1 + dy), radius=int(round(radius * self.S)),
            fill=(color[0], color[1], color[2], alpha_val),
        )
        self.composite(layer, blur=blur)

    def glow(self, box, color, blur=28, alpha_val=120, layer=None):
        """Blurred rounded glow behind a shape, in logical coords."""
        L = self.new_layer()
        ImageDraw.Draw(L).rounded_rectangle(self._box(box), radius=int(20 * self.S),
                                            fill=(color[0], color[1], color[2], alpha_val))
        self.composite(L, blur=blur)

    def circle_gradient(self, box, colors, direction="diag", shadow=None, outline=None, outline_width=1.0):
        if shadow:
            self._ellipse_shadow(box, **shadow)
        x0, y0, x1, y1 = self._box(box)
        w, h = max(1, x1 - x0), max(1, y1 - y0)
        mask = Image.new("L", (w, h), 0)
        ImageDraw.Draw(mask).ellipse((0, 0, w - 1, h - 1), fill=255)
        grad = gradient_rgba(w, h, colors, direction)
        layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        layer.paste(grad, (0, 0), mask)
        self.img.alpha_composite(layer, (x0, y0))
        if outline:
            self.ellipse(box, outline=outline, width=outline_width)

    def _ellipse_shadow(self, box, blur=18, offset=(0, 10), color=(0, 0, 0), alpha_val=150):
        layer = self.new_layer()
        x0, y0, x1, y1 = self._box(box)
        dx, dy = int(round(offset[0] * self.S)), int(round(offset[1] * self.S))
        ImageDraw.Draw(layer).ellipse((x0 + dx, y0 + dy, x1 + dx, y1 + dy),
                                      fill=(color[0], color[1], color[2], alpha_val))
        self.composite(layer, blur=blur)

    # -- text -----------------------------------------------------------------
    def text(self, x, y, s, font_name, size, fill=TEXT, anchor="la", tracking=0.0, layer=None):
        f = get_font(font_name, int(round(size * self.S)))
        d = ImageDraw.Draw(layer if layer is not None else self.img)
        if not tracking:
            d.text((int(round(x * self.S)), int(round(y * self.S))), s, font=f,
                   fill=self._fill(fill), anchor=anchor)
            return
        track = tracking * self.S
        widths = [f.getlength(ch) for ch in s]
        total = sum(widths) + track * max(0, len(s) - 1)
        start = x * self.S
        if anchor[0] == "m":
            start -= total / 2
        elif anchor[0] == "r":
            start -= total
        # vertical anchor: use Pillow anchor via a single glyph to obtain baseline offsets
        vert = anchor[1] if len(anchor) > 1 else "a"
        cx = start
        for ch, w in zip(s, widths):
            d.text((int(round(cx)), int(round(y * self.S))), ch, font=f,
                   fill=self._fill(fill), anchor="l" + vert)
            cx += w + track

    def text_width(self, s, font_name, size, tracking=0.0) -> float:
        f = get_font(font_name, int(round(size * self.S)))
        if not tracking:
            return f.getlength(s) / self.S
        return (sum(f.getlength(ch) for ch in s) + tracking * self.S * max(0, len(s) - 1)) / self.S

    def wrap(self, s, font_name, size, max_width, tracking=0.0) -> list[str]:
        words = s.split()
        lines, cur = [], ""
        for word in words:
            test = (cur + " " + word).strip()
            if self.text_width(test, font_name, size, tracking) <= max_width or not cur:
                cur = test
            else:
                lines.append(cur)
                cur = word
        if cur:
            lines.append(cur)
        return lines

    def paragraph(self, x, y, s, font_name, size, fill=TEXT, max_width=600, line_height=None, tracking=0.0):
        lines = self.wrap(s, font_name, size, max_width, tracking)
        lh = line_height or size * 1.38
        for i, ln in enumerate(lines):
            self.text(x, y + i * lh, ln, font_name, size, fill, tracking=tracking)
        return y + len(lines) * lh

    def gradient_text(self, x, y, s, font_name, size, colors, direction="diag", anchor="la", tracking=0.0):
        S = self.S
        f = get_font(font_name, int(round(size * S)))
        tmp = Image.new("L", (self.W, self.H), 0)
        if not tracking:
            ImageDraw.Draw(tmp).text((int(round(x * S)), int(round(y * S))), s, font=f, fill=255, anchor=anchor)
        else:
            track = tracking * S
            widths = [f.getlength(ch) for ch in s]
            total = sum(widths) + track * max(0, len(s) - 1)
            start = x * S
            if anchor[0] == "m":
                start -= total / 2
            elif anchor[0] == "r":
                start -= total
            vert = anchor[1] if len(anchor) > 1 else "a"
            cx = start
            d = ImageDraw.Draw(tmp)
            for ch, w in zip(s, widths):
                d.text((int(round(cx)), int(round(y * S))), ch, font=f, fill=255, anchor="l" + vert)
                cx += w + track
        bbox = tmp.getbbox()
        if not bbox:
            return
        x0, y0, x1, y1 = bbox
        w, h = x1 - x0, y1 - y0
        grad = gradient_rgba(w, h, colors, direction)
        mask_patch = tmp.crop(bbox)
        layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        layer.paste(grad, (0, 0), mask_patch)
        self.img.alpha_composite(layer, (x0, y0))

    # -- export ---------------------------------------------------------------
    def save(self, path: Path | str, final_size: tuple[int, int] | None = None, optimize=True):
        out = self.img
        if final_size is not None:
            out = out.resize(final_size, Image.Resampling.LANCZOS)
        out = out.convert("RGB")
        out.save(str(path), "PNG", optimize=optimize)
        return out


# ----------------------------------------------------------------------------
# Reusable brand components
# ----------------------------------------------------------------------------
def gear_polygon(cx, cy, r_root, r_tip, teeth=8, samples=1440, soft_lo=0.26, soft_hi=0.72, phase=0.0):
    pts = []
    for i in range(samples):
        th = 2 * math.pi * i / samples
        t = (math.cos(teeth * (th - phase)) + 1) / 2
        u = min(1.0, max(0.0, (t - soft_lo) / (soft_hi - soft_lo)))
        u = u * u * (3 - 2 * u)
        r = r_root + (r_tip - r_root) * u
        pts.append((cx + r * math.cos(th), cy + r * math.sin(th)))
    return pts


def draw_brand_mark(c: Canvas, x, y, size, glow=False, shadow=True):
    """Draw the GearBrief app mark (transparent rounded tile) at x,y with logical size."""
    S = c.S
    # Work in a local 1024 logical space, then map to destination using a temporary Canvas.
    tmp = Canvas(1024, 1024, S=2)
    _draw_icon_master(tmp)
    tile = tmp.img.resize((int(round(size * S)), int(round(size * S))), Image.Resampling.LANCZOS)
    if shadow:
        a = tile.getchannel("A")
        sh = Image.new("RGBA", tile.size, (0, 0, 0, 0))
        sh.putalpha(a.point(lambda p: int(p * 0.55)))
        big = Image.new("RGBA", c.img.size, (0, 0, 0, 0))
        big.paste(sh, (int(round(x * S + 4 * S)), int(round(y * S + 12 * S))))
        big = big.filter(ImageFilter.GaussianBlur(16 * S))
        c.img = Image.alpha_composite(c.img, big)
    if glow:
        # two large soft color pools behind the mark: warm gold upper-left, cool cyan lower-right
        gl = c.new_layer()
        dg = ImageDraw.Draw(gl)
        dg.ellipse(((x - size * 0.06) * S, (y - size * 0.02) * S,
                    (x + size * 0.72) * S, (y + size * 0.78) * S), fill=alpha(GOLD, 75))
        dg.ellipse(((x + size * 0.22) * S, (y + size * 0.20) * S,
                    (x + size * 1.08) * S, (y + size * 1.04) * S), fill=alpha(CYAN, 85))
        c.composite(gl, blur=size * 0.12)
    layer = Image.new("RGBA", c.img.size, (0, 0, 0, 0))
    layer.paste(tile, (int(round(x * S)), int(round(y * S))))
    c.img = Image.alpha_composite(c.img, layer)


def _smooth_tooth_polygon(cx, cy, r_root, r_tip, teeth=8, samples=2000, phase=0.0):
    return gear_polygon(cx, cy, r_root, r_tip, teeth=teeth, samples=samples, phase=phase)


def _shield_points(cx, cy, w, h):
    """Smooth heater shield polygon sampled from cubic Bezier segments."""
    hw = w / 2.0
    top = cy - h / 2.0
    bottom = cy + h / 2.0
    r = w * 0.16

    def cubic(p0, p1, p2, p3, n=28):
        out = []
        for i in range(n):
            t = i / n
            mt = 1 - t
            x = mt**3 * p0[0] + 3 * mt**2 * t * p1[0] + 3 * mt * t**2 * p2[0] + t**3 * p3[0]
            y = mt**3 * p0[1] + 3 * mt**2 * t * p1[1] + 3 * mt * t**2 * p2[1] + t**3 * p3[1]
            out.append((x, y))
        return out

    pts = []
    # top edge (slightly bowed upward in the centre)
    pts += cubic((cx - hw + r, top + 4), (cx - hw * 0.35, top - 4), (cx + hw * 0.35, top - 4), (cx + hw - r, top + 4))
    # top-right corner
    pts += cubic((cx + hw - r, top + 4), (cx + hw - r * 0.35, top + 4), (cx + hw, top + r * 0.45), (cx + hw, top + r + 4), 18)
    # right edge down and sweep to bottom tip
    pts += cubic((cx + hw, top + r + 4), (cx + hw, cy + h * 0.16), (cx + hw * 0.62, cy + h * 0.32), (cx, bottom), 46)
    # left side sweep back up
    pts += cubic((cx, bottom), (cx - hw * 0.62, cy + h * 0.32), (cx - hw, cy + h * 0.16), (cx - hw, top + r + 4), 46)
    pts += cubic((cx - hw, top + r + 4), (cx - hw, top + r * 0.45), (cx - hw + r * 0.35, top + 4), (cx - hw + r, top + 4), 18)
    return pts


def _draw_icon_master(c: Canvas):
    """The 1024-logical vector-style app mark: gold gear + cyan magnifier with shield check."""
    S = c.S
    W, H = c.W, c.H
    # ---- tile background with rounded corners --------------------------------
    tile_box = (30, 30, 994, 994)
    mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mask).rounded_rectangle(tuple(int(v * S) for v in tile_box), radius=222 * S, fill=255)
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    xn = xx / (W - 1)
    yn = yy / (H - 1)
    top = np.array([15, 30, 54], dtype=np.float32)
    bot = np.array([5, 11, 23], dtype=np.float32)
    bg = top * (1 - yn[..., None]) + bot * yn[..., None]

    def glow(cx, cy, r, col, strength):
        g = np.exp(-(((xx / S - cx) / r) ** 2 + ((yy / S - cy) / r) ** 2))
        return g[..., None] * np.array(col, dtype=np.float32) * strength

    bg += glow(250, 190, 330, (238, 172, 70), 0.26)
    bg += glow(805, 805, 350, (40, 190, 224), 0.30)
    bg += glow(512, 500, 520, (22, 58, 108), 0.10)
    # inner edge shading
    edge = np.minimum.reduce([xx, yy, W - 1 - xx, H - 1 - yy]) / S
    shade = np.clip((edge - 30) / 90, 0, 1)
    bg *= (0.72 + 0.28 * shade[..., None])
    rgba = np.dstack([np.clip(bg, 0, 255).astype(np.uint8), np.full((H, W), 255, dtype=np.uint8)])
    bg_img = Image.fromarray(rgba, "RGBA")
    tile = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    tile.paste(bg_img, (0, 0), mask)
    c.img = tile

    # outer bevel strokes
    c.rr(tile_box, 222, outline=(49, 71, 106, 255), width=10)
    c.rr((44, 44, 980, 980), 209, outline=(224, 186, 110, 78), width=2.2)
    # top-left inner highlight arc
    hl = c.new_layer()
    ImageDraw.Draw(hl).arc(tuple(int(v * S) for v in (58, 58, 966, 966)), start=194, end=266,
                           fill=(255, 232, 180, 110), width=int(3 * S))
    c.composite(hl)

    # subtle technical reticle rings behind the emblem
    ret = c.new_layer()
    d = ImageDraw.Draw(ret)
    for cx, cy, r, col, w in [(512, 512, 392, (120, 170, 230, 22), 2), (512, 512, 356, (120, 170, 230, 16), 1.4)]:
        d.ellipse(((cx - r) * S, (cy - r) * S, (cx + r) * S, (cy + r) * S), outline=col, width=max(1, int(w * S)))
    # tick marks at 0/90/180/270 degrees
    for ang in (0, 90, 180, 270, 45, 135, 225, 315):
        th = math.radians(ang)
        r0, r1 = (372, 390) if ang % 90 == 0 else (378, 388)
        d.line([((512 + r0 * math.cos(th)) * S, (512 + r0 * math.sin(th)) * S),
                ((512 + r1 * math.cos(th)) * S, (512 + r1 * math.sin(th)) * S)],
               fill=(232, 200, 140, 75), width=int(2.2 * S))
    c.composite(ret)

    # ---- gear geometry -------------------------------------------------------
    GX, GY = 416, 420
    R_ROOT, R_TIP = 194, 286
    gear_pts = _smooth_tooth_polygon(GX, GY, R_ROOT, R_TIP, teeth=8, samples=2200, phase=math.radians(22.5))
    # shadow
    sh = c.new_layer()
    pts_s = [(int(round((x + 10) * S)), int(round((y + 22) * S))) for x, y in gear_pts]
    ImageDraw.Draw(sh).polygon(pts_s, fill=(0, 0, 0, 185))
    c.composite(sh, blur=26)

    # gradient gear fill
    gm = Image.new("L", (W, H), 0)
    ImageDraw.Draw(gm).polygon([(int(round(x * S)), int(round(y * S))) for x, y in gear_pts], fill=255)
    bbox = gm.getbbox()
    x0, y0, x1, y1 = bbox
    grad = gradient_rgba(x1 - x0, y1 - y0, [(255, 246, 205), (250, 211, 124), (226, 163, 65), (158, 105, 33)], "diag")
    gear_layer = Image.new("RGBA", (x1 - x0, y1 - y0), (0, 0, 0, 0))
    gear_layer.paste(grad, (0, 0), gm.crop(bbox))
    c.img.alpha_composite(gear_layer, (x0, y0))
    # gear rim light along upper-left: polygon clipping + bright inner stroke
    rim = c.new_layer()
    dr = ImageDraw.Draw(rim)
    dr.line(pts_s, fill=(255, 246, 214, 120), width=int(4 * S), joint="curve")
    c.composite(rim)
    # slightly inset shade for embossed depth: draw a faint dark line just inside
    inset_pts = _smooth_tooth_polygon(GX, GY, R_ROOT - 12, R_TIP - 12, teeth=8, samples=2200, phase=math.radians(22.5))
    inner_shadow = c.new_layer()
    ImageDraw.Draw(inner_shadow).polygon([(int(round(x * S)), int(round(y * S))) for x, y in inset_pts],
                                         fill=(117, 74, 20, 40))
    c.composite(inner_shadow)

    # gear centre bore
    hole_r = 88
    c.ellipse((GX - hole_r, GY - hole_r, GX + hole_r, GY + hole_r), fill=(7, 15, 29, 255))
    c.ellipse((GX - hole_r, GY - hole_r, GX + hole_r, GY + hole_r), outline=(119, 79, 24, 230), width=10)
    c.ellipse((GX - hole_r + 13, GY - hole_r + 13, GX + hole_r - 13, GY + hole_r - 13), outline=(74, 190, 213, 160), width=4)
    # small cyan arc glint inside the bore (echoes the lens)
    gl = c.new_layer()
    ImageDraw.Draw(gl).arc(((GX - 56) * S, (GY - 56) * S, (GX + 56) * S, (GY + 56) * S), 200, 255,
                           fill=(158, 242, 255, 125), width=int(4 * S))
    c.composite(gl)

    # ---- magnifier handle ----------------------------------------------------
    LX, LY = 672, 648
    RO, RI = 214, 160
    ang = math.radians(45)
    hx0, hy0 = LX + 148 * math.cos(ang), LY + 148 * math.sin(ang)
    hx1, hy1 = 902, 878
    hw = 62
    def capsule_points(ax, ay, bx, by, width):
        dx, dy = bx - ax, by - ay
        ln = math.hypot(dx, dy)
        nx, ny = -dy / ln * width / 2, dx / ln * width / 2
        return [(ax + nx, ay + ny), (bx + nx, by + ny), (bx - nx, by - ny), (ax - nx, ay - ny)]
    # handle shadow
    hs = c.new_layer()
    pts_hs = capsule_points(hx0 + 10, hy0 + 20, hx1 + 10, hy1 + 20, hw)
    dh = ImageDraw.Draw(hs)
    dh.polygon([(int(round(x * S)), int(round(y * S))) for x, y in pts_hs], fill=(0, 0, 0, 170))
    for px, py in ((hx0 + 10, hy0 + 20), (hx1 + 10, hy1 + 20)):
        dh.ellipse(((px - hw / 2) * S, (py - hw / 2) * S, (px + hw / 2) * S, (py + hw / 2) * S), fill=(0, 0, 0, 170))
    c.composite(hs, blur=18)

    # handle gradient (drawn via capsule mask)
    hm = Image.new("L", (W, H), 0)
    dh_m = ImageDraw.Draw(hm)
    pts_h = capsule_points(hx0, hy0, hx1, hy1, hw)
    dh_m.polygon([(int(round(x * S)), int(round(y * S))) for x, y in pts_h], fill=255)
    for px, py in ((hx0, hy0), (hx1, hy1)):
        dh_m.ellipse(((px - hw / 2) * S, (py - hw / 2) * S, (px + hw / 2) * S, (py + hw / 2) * S), fill=255)
    bbox = hm.getbbox()
    x0, y0, x1, y1 = bbox
    grad = gradient_rgba(x1 - x0, y1 - y0, [(45, 171, 199), (25, 139, 168), (12, 84, 113)], "diag")
    hl = Image.new("RGBA", (x1 - x0, y1 - y0), (0, 0, 0, 0))
    hl.paste(grad, (0, 0), hm.crop(bbox))
    c.img.alpha_composite(hl, (x0, y0))
    # handle highlight
    hlt = c.new_layer()
    dhl = ImageDraw.Draw(hlt)
    dhl.line([(int((hx0 + 20) * S), int((hy0 - 14) * S)), (int((hx1 - 16) * S), int((hy1 - 14) * S))],
             fill=(188, 247, 255, 150), width=int(8 * S))
    dhl.line([(int((hx0 + 10) * S), int((hy0 + 24) * S)), (int((hx1 - 34) * S), int((hy1 + 4) * S))],
             fill=(8, 63, 86, 130), width=int(5 * S))
    c.composite(hlt)

    # ---- magnifier lens + ring ----------------------------------------------
    # lens shadow
    lsh = c.new_layer()
    ImageDraw.Draw(lsh).ellipse(((LX - RO + 6) * S, (LY - RO + 18) * S, (LX + RO + 6) * S, (LY + RO + 18) * S),
                                fill=(0, 0, 0, 190))
    c.composite(lsh, blur=22)
    # glass
    glass_box = (LX - RI, LY - RI, LX + RI, LY + RI)
    c.circle_gradient(glass_box, [(5, 17, 32), (8, 35, 50), (7, 22, 35)], "diag")
    # faint inner cyan glow at lower-left of glass
    gg = c.new_layer()
    ImageDraw.Draw(gg).ellipse(((LX - RI + 24) * S, (LY - RI + 24) * S, (LX + RI - 24) * S, (LY + RI - 24) * S),
                                fill=(22, 139, 168, 30))
    c.composite(gg, blur=18)
    # shield glyph inside lens
    sp = _shield_points(LX, LY + 2, 154, 176)
    sm = Image.new("L", (W, H), 0)
    ImageDraw.Draw(sm).polygon([(int(round(x * S)), int(round(y * S))) for x, y in sp], fill=255)
    sb = sm.getbbox()
    x0, y0, x1, y1 = sb
    sgrad = gradient_rgba(x1 - x0, y1 - y0, [(255, 247, 216), (255, 222, 143), (240, 178, 76)], "diag")
    sl = Image.new("RGBA", (x1 - x0, y1 - y0), (0, 0, 0, 0))
    sl.paste(sgrad, (0, 0), sm.crop(sb))
    c.img.alpha_composite(sl, (x0, y0))
    # shield edge highlight
    csel = c.new_layer()
    ImageDraw.Draw(csel).line([(int(x * S), int(y * S)) for x, y in sp + [sp[0]]],
                              fill=(255, 251, 233, 190), width=int(3.2 * S), joint="curve")
    c.composite(csel)
    # shield check mark
    chk = [(LX - 35, LY + 4), (LX - 9, LY + 30), (LX + 42, LY - 28)]
    chl = c.new_layer()
    dchk = ImageDraw.Draw(chl)
    pts = [(int(x * S), int(y * S)) for x, y in chk]
    dchk.line(pts, fill=(8, 25, 43, 255), width=int(21 * S), joint="curve")
    for px, py in (pts[0], pts[-1]):
        dchk.ellipse((px - int(10.5 * S), py - int(10.5 * S), px + int(10.5 * S), py + int(10.5 * S)), fill=(8, 25, 43, 255))
    c.composite(chl)
    # shield top highlight
    shl = c.new_layer()
    ImageDraw.Draw(shl).line([(int((LX - 50) * S), int((LY - 62) * S)), (int((LX + 34) * S), int((LY - 64) * S))],
                             fill=(255, 255, 240, 125), width=int(5 * S))
    c.composite(shl)

    # cyan ring with gradient through annulus mask
    rm = Image.new("L", (W, H), 0)
    dm = ImageDraw.Draw(rm)
    dm.ellipse(((LX - RO) * S, (LY - RO) * S, (LX + RO) * S, (LY + RO) * S), fill=255)
    dm.ellipse(((LX - RI) * S, (LY - RI) * S, (LX + RI) * S, (LY + RI) * S), fill=0)
    rpm = c.img.copy()
    bbox = rm.getbbox()
    x0, y0, x1, y1 = bbox
    rgrad = gradient_rgba(x1 - x0, y1 - y0, [(198, 250, 255), (88, 231, 248), (44, 178, 207), (18, 111, 145)], "diag")
    rlayer = Image.new("RGBA", (x1 - x0, y1 - y0), (0, 0, 0, 0))
    rlayer.paste(rgrad, (0, 0), rm.crop(bbox))
    c.img.alpha_composite(rlayer, (x0, y0))
    # ring highlights & groove
    rhl = c.new_layer()
    drh = ImageDraw.Draw(rhl)
    drh.arc(((LX - RO + 10) * S, (LY - RO + 10) * S, (LX + RO - 10) * S, (LY + RO - 10) * S), 190, 278,
            fill=(245, 254, 255, 195), width=int(5 * S))
    drh.arc(((LX - RO + 10) * S, (LY - RO + 10) * S, (LX + RO - 10) * S, (LY + RO - 10) * S), 10, 80,
            fill=(6, 62, 86, 155), width=int(4 * S))
    drh.arc(((LX - RI - 5) * S, (LY - RI - 5) * S, (LX + RI + 5) * S, (LY + RI + 5) * S), 190, 275,
            fill=(4, 56, 78, 150), width=int(4 * S))
    c.composite(rhl)
    # inner rim crisp stroke
    c.ellipse(glass_box, outline=(13, 90, 113, 255), width=5)

    # subtle glass reflection streak (kept away from the shield glyph)
    refl = c.new_layer()
    drf = ImageDraw.Draw(refl)
    drf.arc(((LX - RI + 21) * S, (LY - RI + 21) * S, (LX + RI - 21) * S, (LY + RI - 21) * S), 196, 240,
            fill=(160, 240, 252, 96), width=int(5 * S))
    c.composite(refl)
    # tiny sparkle at lens lower-left rim to add polish
    spk = c.new_layer()
    ds = ImageDraw.Draw(spk)
    ds.ellipse(((LX - RO + 36) * S, (LY + 40) * S, (LX - RO + 48) * S, (LY + 52) * S), fill=(228, 252, 255, 190))
    c.composite(spk)


def draw_icon_previews(out_dir: Path):
    master = Canvas(1024, 1024, S=2)
    _draw_icon_master(master)
    # master preview
    master.save(out_dir / "_icon-master-1024.png", (1024, 1024))
    # final raster sizes rendered from supersampled 2048px source; keep alpha outside the rounded tile
    icon512 = master.img.resize((512, 512), Image.Resampling.LANCZOS)
    icon256 = master.img.resize((256, 256), Image.Resampling.LANCZOS)
    icon512.save(ROOT / "qfx-gearbrief-icon-512.png", optimize=True)
    icon256.save(ROOT / "qfx-gearbrief-icon-256.png", optimize=True)
    # 64px legibility preview (nearest-upscaled for inspection only; QA artefact)
    i64 = master.img.resize((64, 64), Image.Resampling.LANCZOS)
    i64.save(out_dir / "_icon-64-native.png")

    def on_bg(im, bg=(11, 20, 36, 255)):
        base = Image.new("RGBA", im.size, bg)
        base.alpha_composite(im)
        return base.convert("RGB")

    qa = Image.new("RGB", (900, 580), (226, 230, 236))
    qa.paste(on_bg(i64.resize((256, 256), Image.Resampling.NEAREST)), (20, 20))
    qa.paste(on_bg(i64.resize((128, 128), Image.Resampling.NEAREST)), (296, 20))
    qa.paste(on_bg(i64.resize((64, 64), Image.Resampling.NEAREST)), (444, 20))
    qa.paste(on_bg(icon256), (20, 304))
    qa.paste(on_bg(icon512), (368, 34))
    qa.save(out_dir / "_icon-qa-sheet.png")
    # 64px legibility strip on dark / light
    strip = Image.new("RGB", (460, 144), (10, 18, 32))
    strip.paste((226, 232, 242), (230, 0, 460, 144))
    strip.paste(on_bg(i64.resize((64, 64), Image.Resampling.NEAREST)), (24, 40))
    strip.paste(on_bg(i64, (226, 232, 242, 255)), (112, 40))
    strip.paste(on_bg(icon256.resize((64, 64), Image.Resampling.LANCZOS)), (254, 40))
    strip.paste(on_bg(icon512.resize((64, 64), Image.Resampling.LANCZOS), (226, 232, 242, 255)), (342, 40))
    strip.save(out_dir / "_icon-64-qa.png")


if __name__ == "__main__":
    draw_icon_previews(ROOT / "_src")
    print("icons written")
