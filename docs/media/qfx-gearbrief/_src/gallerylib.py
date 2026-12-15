"""Reusable layout components + vector glyphs for QFX GearBrief listing art."""
from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

from brandlib import (
    Canvas, alpha, mix, get_font, draw_brand_mark, _shield_points,
    ROOT, NAVY_950, NAVY_900, NAVY_850, NAVY_800, NAVY_700, CARD, CARD_SOFT,
    LINE, LINE_SOFT, GOLD, GOLD_LIGHT, GOLD_PALE, GOLD_DEEP, GOLD_SHADE,
    CYAN, CYAN_LIGHT, CYAN_PALE, CYAN_DEEP, CYAN_SHADE,
    GREEN, GREEN_LIGHT, GREEN_DEEP, WHITE, TEXT, TEXT_SOFT, MUTED, DIM,
)


# ----------------------------------------------------------------------------
# Low-level rounded stroke helpers
# ----------------------------------------------------------------------------
def _scale_pts(c: Canvas, pts):
    return [(int(round(x * c.S)), int(round(y * c.S))) for x, y in pts]


def round_polyline(c: Canvas, layer, pts, color, width, closed=False, dots=True):
    d = ImageDraw.Draw(layer)
    sp = _scale_pts(c, pts)
    line_pts = sp + ([sp[0]] if closed else [])
    w = max(1, int(round(width * c.S)))
    d.line(line_pts, fill=color, width=w, joint="curve")
    if dots:
        r = w / 2.0
        for px, py in (sp if closed else sp):
            d.ellipse((px - r, py - r, px + r, py + r), fill=color)


def arc_round(c: Canvas, cx, cy, r, start, end, color, width, layer=None):
    own = layer is None
    if own:
        layer = c.new_layer()
    d = ImageDraw.Draw(layer)
    box = tuple(int(round(v * c.S)) for v in (cx - r, cy - r, cx + r, cy + r))
    w = int(round(width * c.S))
    d.arc(box, start=start, end=end, fill=color, width=w)
    # round caps
    for deg in (start, end):
        th = math.radians(deg)
        px, py = (cx + r * math.cos(th)) * c.S, (cy + r * math.sin(th)) * c.S
        rr = w / 2.0
        d.ellipse((px - rr, py - rr, px + rr, py + rr), fill=color)
    if own:
        c.composite(layer)


def draw_diamond(c: Canvas, cx, cy, rx, ry, fill, layer=None, outline=None, width=1.0):
    pts = [(cx, cy - ry), (cx + rx, cy), (cx, cy + ry), (cx - rx, cy)]
    if layer is None:
        layer = c.new_layer()
    d = ImageDraw.Draw(layer)
    d.polygon(_scale_pts(c, pts), fill=fill)
    if outline:
        d.line(_scale_pts(c, pts + [pts[0]]), fill=outline, width=max(1, int(round(width * c.S))))
    return layer


def draw_sparkle(c: Canvas, cx, cy, r, color, alpha_val=255, glow=False):
    pts = []
    for i in range(8):
        ang = -math.pi / 2 + i * math.pi / 4
        rad = r if i % 2 == 0 else r * 0.24
        pts.append((cx + rad * math.cos(ang), cy + rad * math.sin(ang)))
    layer = c.new_layer()
    ImageDraw.Draw(layer).polygon(_scale_pts(c, pts), fill=alpha(color, alpha_val))
    if glow:
        c.composite(layer, blur=max(2, r * 0.35))
    c.composite(layer)


def draw_corner_brackets(c: Canvas, box, length, width, color, corners="all", layer=None):
    x0, y0, x1, y1 = box
    own = layer is None
    if own:
        layer = c.new_layer()
    segs = {
        "tl": [(x0, y0 + length), (x0, y0), (x0 + length, y0)],
        "tr": [(x1 - length, y0), (x1, y0), (x1, y0 + length)],
        "bl": [(x0, y1 - length), (x0, y1), (x0 + length, y1)],
        "br": [(x1 - length, y1), (x1, y1), (x1, y1 - length)],
    }
    keys = segs.keys() if corners == "all" else corners.split("-")
    for k in keys:
        round_polyline(c, layer, segs[k], color, width)
    if own:
        c.composite(layer)


def paste_rounded_image(c: Canvas, source: Path | Image.Image, x, y, w, h, radius):
    img = Image.open(source) if isinstance(source, (str, Path)) else source
    img = img.convert("RGBA")
    S = c.S
    tw, th = int(round(w * S)), int(round(h * S))
    img = img.resize((tw, th), Image.Resampling.LANCZOS)
    mask = Image.new("L", (tw, th), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, tw - 1, th - 1), radius=int(round(radius * S)), fill=255)
    layer = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    layer.paste(img, (0, 0))
    layer.putalpha(mask)
    c.img.alpha_composite(layer, (int(round(x * S)), int(round(y * S))))


# ----------------------------------------------------------------------------
# Vector glyphs (64-unit design box centred on cx, cy)
# ----------------------------------------------------------------------------
def draw_glyph(c: Canvas, kind: str, cx: float, cy: float, size: float, color, stroke: float = 3.3):
    layer = c.new_layer()
    d = ImageDraw.Draw(layer)
    k = size / 64.0
    sw = max(1, int(round(stroke * k * c.S)))

    def P(x, y):
        return (int(round((cx + x * k) * c.S)), int(round((cy + y * k) * c.S)))

    def line(pts, width=sw, closed=False, rounded=True):
        sp = [P(x, y) for x, y in pts]
        d.line(sp + ([sp[0]] if closed else []), fill=color, width=width, joint="curve")
        if rounded:
            r = width / 2.0
            for px, py in sp:
                d.ellipse((px - r, py - r, px + r, py + r), fill=color)

    def ell(x0, y0, x1, y1, width=sw, fill=None):
        d.ellipse((*P(x0, y0), *P(x1, y1)), outline=None if fill is not None else color,
                  fill=fill, width=0 if fill is not None else width)

    def rrect(x0, y0, x1, y1, rad, width=sw, fill=None):
        d.rounded_rectangle((*P(x0, y0), *P(x1, y1)), radius=int(round(rad * k * c.S)),
                            outline=None if fill is not None else color, fill=fill,
                            width=0 if fill is not None else width)

    def polygon(pts, fill=None, width=sw, closed=True):
        sp = [P(x, y) for x, y in pts]
        if fill is not None:
            d.polygon(sp, fill=fill)
        if width:
            line(pts, width, closed=closed)

    if kind == "search":
        ell(-19, -20, 11, 10)
        line([(4, 4), (20, 20)], width=int(round(sw * 1.2)))
    elif kind == "gem":
        pts = [(0, -21), (19, -4), (0, 21), (-19, -4)]
        polygon(pts, fill=None, width=sw)
        line([(-19, -4), (19, -4)], width=int(round(sw * 0.82)))
        line([(0, -21), (-8, -4), (0, 21)], width=int(round(sw * 0.78)), rounded=False)
        line([(0, -21), (8, -4)], width=int(round(sw * 0.78)), rounded=False)
    elif kind == "stats":
        for x, ytop in [(-14, 10), (0, -5), (14, -20)]:
            line([(x, ytop), (x, 21)], width=int(round(sw * 1.7)))
    elif kind == "chevrons-up":
        line([(-16, 3), (0, -12), (16, 3)], width=int(round(sw * 1.22)))
        line([(-16, 19), (0, 4), (16, 19)], width=int(round(sw * 1.22)))
    elif kind == "arrow-up":
        line([(-15, 6), (0, -11), (15, 6)], width=int(round(sw * 1.15)))
        line([(0, -11), (0, 21)], width=int(round(sw * 1.15)))
    elif kind == "target":
        ell(-21, -21, 21, 21, width=int(round(sw * 0.95)))
        ell(-11, -11, 11, 11, width=int(round(sw * 0.95)))
        ell(-3.5, -3.5, 3.5, 3.5, fill=color)
    elif kind == "bag":
        rrect(-18, -8, 18, 21, 6, width=sw)
        rrect(-8, -20, 8, -5, 6, width=sw)
        ell(-2.8, 4.2, 2.8, 9.8, fill=color)
    elif kind == "shield":
        sp = _shield_points(cx, cy + 1, 38 * k, 44 * k)
        layer2 = c.new_layer()
        pts_norm = [((x - cx) / k, (y - (cy + 1)) / k) for x, y in sp]
        del layer2
        line(pts_norm, width=sw, closed=True)
        line([(-8, 1), (0, 9), (11, -7)], width=int(round(sw * 1.1)))
    elif kind == "globe":
        ell(-21, -21, 21, 21, width=sw)
        ell(-9, -21, 9, 21, width=int(round(sw * 0.82)))
        line([(-21, 0), (21, 0)], width=int(round(sw * 0.82)))
    elif kind == "terminal":
        rrect(-23, -17, 23, 17, 5, width=sw)
        line([(-12, -6), (-5, 0), (-12, 6)], width=int(round(sw * 0.95)))
        line([(1, 7), (12, 7)], width=int(round(sw * 0.95)))
    elif kind == "info":
        ell(-21, -21, 21, 21, width=sw)
        ell(-3, -14, 3, -8, fill=color)
        line([(0, -3), (0, 13)], width=int(round(sw * 1.08)))
    elif kind == "check":
        line([(-15, 1), (-4, 12), (16, -11)], width=int(round(sw * 1.25)))
    elif kind == "grid":
        for x0, y0 in [(-19, -19), (4, -19), (-19, 4), (4, 4)]:
            rrect(x0, y0, x0 + 15, y0 + 15, 3.5, width=int(round(sw * 0.92)))
    elif kind == "sliders":
        for y in (-13, 0, 13):
            line([(-21, y), (21, y)], width=int(round(sw * 0.82)))
        for x, y in [(7, -13), (-8, 0), (3, 13)]:
            ell(x - 4.6, y - 4.6, x + 4.6, y + 4.6, fill=color)
    elif kind == "tie":
        top, bot = [], []
        for i in range(21):
            x = -20 + i * 2
            dy = 5.2 * math.sin((x + 20) / 40 * 2 * math.pi)
            top.append((x, -5.5 + dy))
            bot.append((x, 5.5 + dy))
        line(top, width=int(round(sw * 1.05)))
        line(bot, width=int(round(sw * 1.05)))
    elif kind == "sparkle":
        pts = []
        for i in range(8):
            ang = -math.pi / 2 + i * math.pi / 4
            rad = 23 if i % 2 == 0 else 6
            pts.append((rad * math.cos(ang), rad * math.sin(ang)))
        polygon(pts, fill=color, width=0)
    elif kind == "link":
        rrect(-22, -9, 2, 11, 9, width=sw)
        rrect(-2, -11, 22, 9, 9, width=sw)
        line([(-8, 0), (8, 0)], width=int(round(sw * 0.9)))
    else:
        raise ValueError(f"unknown glyph {kind}")
    c.composite(layer)


def draw_item_glyph(c: Canvas, kind: str, cx: float, cy: float, size: float, color, color2=None, stroke: float = 2.6):
    """Simple abstract item silhouettes used ONLY in the schematic bag illustration."""
    layer = c.new_layer()
    d = ImageDraw.Draw(layer)
    k = size / 64.0
    sw = max(1, int(round(stroke * k * c.S)))
    color2 = color2 or color

    def P(x, y):
        return (int(round((cx + x * k) * c.S)), int(round((cy + y * k) * c.S)))

    def line(pts, width=sw, closed=False, fill=None):
        width = max(1, int(round(width)))
        sp = [P(x, y) for x, y in pts]
        d.line(sp + ([sp[0]] if closed else []), fill=fill or color, width=width, joint="curve")
        r = width / 2.0
        for px, py in sp:
            d.ellipse((px - r, py - r, px + r, py + r), fill=fill or color)

    def poly(pts, fill):
        d.polygon([P(x, y) for x, y in pts], fill=fill)

    def ell(x0, y0, x1, y1, fill=None, outline=None, width=sw):
        width = max(1, int(round(width)))
        d.ellipse((*P(x0, y0), *P(x1, y1)), fill=fill, outline=outline, width=width)

    if kind == "ring":
        ell(-18, -4, 18, 24, outline=color, width=int(round(sw * 1.55)))
        poly([(0, -22), (9, -13), (0, -4), (-9, -13)], color2)
        line([(-8, -13), (0, -22), (8, -13)], width=sw * 0.8, fill=color2)
    elif kind == "helm":
        # dome
        pts = [(-17, 14), (-17, 1), (-12, -11), (0, -20), (12, -11), (17, 1), (17, 14)]
        line(pts, width=sw, closed=True)
        line([(-17, 6), (17, 6)], width=sw * 0.85, fill=color2)
        line([(-14, 15), (-5, 23), (0, 25), (5, 23), (14, 15)], width=sw, fill=color)
    elif kind == "blade":
        line([(17, -18), (-11, 11)], width=int(round(sw * 2.1)), fill=color2)
        line([(-16, 4), (-4, 16)], width=int(round(sw * 1.4)), fill=color)
        line([(-12, 12), (-18, 18)], width=int(round(sw * 1.25)), fill=color)
        ell(-21, 15, -13, 23, fill=color)
    elif kind == "chest":
        pts = [(-18, -15), (-8, -20), (-4, -12), (4, -12), (8, -20), (18, -15), (13, -3), (10, -4),
               (10, 20), (-10, 20), (-10, -4), (-13, -3)]
        line(pts, width=sw, closed=True)
        line([(0, -11), (0, 18)], width=sw * 0.8, fill=color2)
        line([(-10, 4), (10, 4)], width=sw * 0.8, fill=color2)
    elif kind == "boots":
        pts = [(-11, -21), (-1, -21), (-1, -3), (11, 7), (19, 12), (19, 20), (-11, 20)]
        line(pts, width=sw, closed=True)
        line([(-11, 14), (19, 14)], width=sw * 0.85, fill=color2)
        line([(-1, -11), (9, -11)], width=sw * 0.8, fill=color2)
    elif kind == "gem":
        pts = [(0, -21), (17, -4), (0, 21), (-17, -4)]
        poly(pts, alpha(color, 96))
        line(pts, width=sw, closed=True)
        line([(-17, -4), (17, -4)], width=sw * 0.8, fill=color2)
        line([(0, -21), (-7, -4), (0, 21)], width=sw * 0.72, fill=color2)
    elif kind == "trinket":
        pts = []
        for i in range(8):
            ang = -math.pi / 2 + i * math.pi / 4
            rad = 21 if i % 2 == 0 else 6.5
            pts.append((rad * math.cos(ang), rad * math.sin(ang)))
        poly(pts, alpha(color, 96))
        line(pts, width=sw * 0.95, closed=True)
        ell(-4, -4, 4, 4, fill=color2)
    elif kind == "cloak":
        pts = [(-12, -19), (10, -19), (18, 19), (2, 12), (-18, 19)]
        line(pts, width=sw, closed=True)
        line([(0, -17), (1, 10)], width=sw * 0.78, fill=color2)
    else:
        raise ValueError(kind)
    c.composite(layer)


def draw_icon_tile(c: Canvas, x, y, size, kind, accent, glyph_stroke=3.4):
    r = size * 0.27
    c.rrect_gradient(
        (x, y, x + size, y + size), r,
        [mix(NAVY_800, accent, 0.30), mix(NAVY_900, accent, 0.10)],
        direction="diag",
        outline=alpha(accent, 150), outline_width=1.5,
    )
    # top gloss line
    gl = c.new_layer()
    ImageDraw.Draw(gl).line(_scale_pts(c, [(x + size * 0.22, y + 1.8), (x + size * 0.78, y + 1.8)]),
                            fill=alpha(mix(accent, WHITE, 0.45), 115), width=max(1, int(size * 0.025 * c.S)))
    c.composite(gl)
    draw_glyph(c, kind, x + size / 2, y + size / 2, size * 0.56, mix(accent, WHITE, 0.42), stroke=glyph_stroke)


# ----------------------------------------------------------------------------
# Brand chrome: pills, top bar, footer
# ----------------------------------------------------------------------------
def draw_pill(c: Canvas, text, *, y, x=None, right=None, cx=None, size=15.0, font="mono", tracking=1.35,
              fg=TEXT_SOFT, bg=(11, 22, 39), border=LINE, pad_x=17, h=34, dot=None, dot_r=3.5,
              font_override=None):
    tw = c.text_width(text, font_override or font, size, tracking)
    extra = (dot_r * 2 + 9) if dot else 0
    w = tw + extra + pad_x * 2
    if right is not None:
        x = right - w
    elif cx is not None:
        x = cx - w / 2
    elif x is None:
        x = 0
    c.rr((x, y, x + w, y + h), h / 2, fill=bg, outline=border, width=1.3)
    tx = x + pad_x
    if dot:
        c.ellipse((tx, y + h / 2 - dot_r, tx + dot_r * 2, y + h / 2 + dot_r), fill=dot)
        tx += dot_r * 2 + 9
    c.text(tx, y + h / 2, text, font_override or font, size, fg, anchor="lm", tracking=tracking)
    return (x, y, x + w, y + h, w)


def draw_topbar(c: Canvas, right_text="WORLD OF WARCRAFT · RETAIL", accent=GOLD, right_dot=CYAN):
    # brand lockup
    draw_brand_mark(c, 88, 44, 46, shadow=False)
    x = 145
    c.text(x, 55, "QFX", "din-bold", 24, GOLD, anchor="la", tracking=0.6)
    x += c.text_width("QFX", "din-bold", 24, 0.6) + 15
    c.rrect_gradient((x, 59, x + 1.6, 77), 0.8, [(90, 112, 148), (50, 70, 102)], "v")
    x += 15
    c.text(x, 54.5, "GEARBRIEF", "din-bold", 23, WHITE, anchor="la", tracking=2.4)
    draw_pill(c, right_text, right=1512, y=50, h=36, size=15.0, tracking=1.4,
              fg=TEXT_SOFT, bg=(10, 20, 36), border=LINE, dot=right_dot, pad_x=16)


def draw_footer(c: Canvas, left_text, right_text, accent=GOLD, right_color=TEXT_SOFT, left_color=MUTED, left_font="mono"):
    # hairline
    c.rrect_gradient((88, 836, 1512, 837.4), 0.7, [alpha(LINE, 90), alpha(LINE, 230), alpha(LINE, 90)], "h")
    # left accent mark
    draw_diamond_wrap = c.new_layer()
    d = ImageDraw.Draw(draw_diamond_wrap)
    pts = [(95, 854), (100, 860), (95, 866), (90, 860)]
    d.polygon(_scale_pts(c, pts), fill=accent)
    c.composite(draw_diamond_wrap)
    c.text(112, 860, left_text, left_font, 15.2, left_color, anchor="lm", tracking=1.55)
    c.text(1512, 860, right_text, "mono", 15.2, right_color, anchor="rm", tracking=1.55)


def draw_kicker(c: Canvas, text, accent=GOLD, y=124, x=88):
    # short line + caps label
    c.rrect_gradient((x, y + 8, x + 28, y + 11.4), 1.7, [accent, mix(accent, WHITE, 0.25)], "h")
    c.text(x + 42, y, text, "din-bold", 18.5, accent, anchor="la", tracking=2.35)


def draw_header_pill(c: Canvas, text, accent=CYAN, right=1512, y=124):
    draw_pill(c, text, right=right, y=y, h=31, size=13.2, tracking=1.35,
              fg=mix(accent, WHITE, 0.45), bg=mix(NAVY_900, accent, 0.10), border=alpha(accent, 140),
              pad_x=14, dot=accent, dot_r=3.0)


def draw_divider(c: Canvas, x0, x1, y, color=LINE_SOFT, thickness=1.2):
    c.rrect_gradient((x0, y, x1, y + thickness), thickness / 2, [alpha(color, 110), alpha(color, 235), alpha(color, 110)], "h")


# ----------------------------------------------------------------------------
# Background decor for feature pages
# ----------------------------------------------------------------------------
def draw_page_backdrop(c: Canvas, accent=CYAN, variant="left"):
    """Extra soft arcs and registration marks, kept near the edges."""
    layer = c.new_layer()
    if variant == "left":
        arc_round(c, 88, 840, 260, 270, 360, alpha(accent, 48), 1.4, layer)
        arc_round(c, 88, 840, 300, 278, 342, alpha(GOLD, 44), 1.2, layer)
    c.composite(layer)
