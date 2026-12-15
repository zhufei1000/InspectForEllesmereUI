"""Build the QFX GearBrief 1600x900 gallery artwork.

Usage: python build_gallery.py [cover inspection bag recommendations compatibility]
Without arguments all pages are rendered.
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

from brandlib import (
    Canvas, make_studio_background, draw_brand_mark,
    alpha, mix, gradient_rgba, _shield_points, get_font,
    ROOT, NAVY_950, NAVY_900, NAVY_850, NAVY_800, NAVY_700, CARD, CARD_SOFT,
    LINE, LINE_SOFT, GOLD, GOLD_LIGHT, GOLD_PALE, GOLD_DEEP, GOLD_SHADE,
    CYAN, CYAN_LIGHT, CYAN_PALE, CYAN_DEEP, CYAN_SHADE,
    GREEN, GREEN_LIGHT, GREEN_DEEP, WHITE, TEXT, TEXT_SOFT, MUTED, DIM,
)
from gallerylib import (
    draw_glyph, draw_item_glyph, draw_icon_tile, draw_pill, draw_topbar, draw_footer,
    draw_kicker, draw_header_pill, draw_divider, draw_page_backdrop, draw_sparkle,
    arc_round, round_polyline, draw_corner_brackets, paste_rounded_image, _scale_pts,
)

S = 2
OUT = ROOT


# ============================================================================
# 01 — COVER / OVERVIEW (generated brand graphic)
# ============================================================================
def page_cover():
    bg = make_studio_background(1600, 900, S=S, gold_pos=(1090, 390), cyan_pos=(1440, 720),
                                gold_strength=0.18, cyan_strength=0.16, grid=True)
    c = Canvas(1600, 900, S=S, bg=bg)
    HX, HY = 1206, 458

    # --- hero halo: luminous arcs, orbit dots, ticks -------------------------
    layer = c.new_layer()
    arc_round(c, HX, HY, 322, 203, 297, alpha(GOLD, 145), 2.6, layer)
    arc_round(c, HX, HY, 322, 23, 111, alpha(CYAN, 145), 2.6, layer)
    arc_round(c, HX, HY, 256, 197, 254, alpha(GOLD_LIGHT, 72), 1.4, layer)
    arc_round(c, HX, HY, 398, 308, 352, alpha(GOLD_LIGHT, 76), 1.5, layer)
    arc_round(c, HX, HY, 398, 126, 171, alpha(CYAN_LIGHT, 76), 1.5, layer)
    arc_round(c, HX, HY, 402, 194, 250, alpha(LINE, 175), 1.1, layer)
    # orbit dots
    for start, end, col in [(112, 170, CYAN), (360, 402, CYAN), (214, 250, GOLD), (178, 190, GOLD)]:
        for ang in range(start, end, 5):
            th = math.radians(ang)
            for rr in (370,):
                px, py = HX + rr * math.cos(th), HY + rr * math.sin(th)
                r = 1.8
                dx = int(round(px * S - r * S)); dy = int(round(py * S - r * S))
                ImageDraw.Draw(layer).ellipse((dx, dy, dx + int(2 * r * S), dy + int(2 * r * S)), fill=alpha(col, 150))
    # radial tick marks
    for ang in range(0, 360, 15):
        th = math.radians(ang)
        r0, r1 = (351, 361) if ang % 45 else (345, 361)
        ImageDraw.Draw(layer).line(
            [((HX + r0 * math.cos(th)) * S, (HY + r0 * math.sin(th)) * S),
             ((HX + r1 * math.cos(th)) * S, (HY + r1 * math.sin(th)) * S)],
            fill=alpha(mix(CYAN_LIGHT, WHITE, 0.2), 100 if ang % 45 else 165), width=int(1.6 * S))
    c.composite(layer)

    # small crosshair plus marks around the halo
    for px, py in [(HX - 432, HY - 18), (HX + 432, HY + 18), (HX - 302, HY - 306), (HX + 302, HY + 306)]:
        cr = c.new_layer(); d = ImageDraw.Draw(cr)
        d.line([((px - 7) * S, py * S), ((px + 7) * S, py * S)], fill=alpha(CYAN_LIGHT, 115), width=int(1.6 * S))
        d.line([(px * S, (py - 7) * S), (px * S, (py + 7) * S)], fill=alpha(CYAN_LIGHT, 115), width=int(1.6 * S))
        c.composite(cr)

    # sparkles around emblem
    draw_sparkle(c, 920, 208, 17, GOLD_LIGHT, alpha_val=230, glow=True)
    draw_sparkle(c, 1500, 632, 13, CYAN_LIGHT, alpha_val=235, glow=True)
    draw_sparkle(c, 962, 700, 10, CYAN, alpha_val=220, glow=True)
    draw_sparkle(c, 1464, 226, 8, GOLD_PALE, alpha_val=220)
    draw_sparkle(c, 890, 396, 6, GOLD_LIGHT, alpha_val=190)

    # hero mark
    draw_brand_mark(c, HX - 250, HY - 250, 500, glow=True, shadow=True)
    draw_pill(c, "STANDALONE  ·  ELLESMEREUI OPTIONAL", cx=HX, y=737, h=36, size=14.6, tracking=1.45,
              fg=TEXT_SOFT, bg=(10, 21, 38), border=LINE, dot=CYAN, dot_r=3.2)

    # --- top bar --------------------------------------------------------------
    draw_topbar(c, "WORLD OF WARCRAFT · RETAIL", right_dot=CYAN)

    # --- left copy column -----------------------------------------------------
    draw_kicker(c, "RETAIL GEAR COMPANION", GOLD, y=196, x=92)
    head_size = 94
    y1, y2, y3 = 242, 342, 442
    c.text(92, y1, "SEE YOUR GEAR.", "din-bold", head_size, WHITE, anchor="la", tracking=0.4)
    c.text(92, y2, "FIND YOUR NEXT", "din-bold", head_size, WHITE, anchor="la", tracking=0.4)
    c.gradient_text(92, y3, "UPGRADE.", "din-bold", head_size, [GOLD_PALE, GOLD_LIGHT, GOLD, GOLD_DEEP], "diag",
                    anchor="la", tracking=0.4)
    w3 = c.text_width("UPGRADE.", "din-bold", head_size, 0.4)
    draw_icon_tile(c, 92 + w3 + 34, 470, 62, "chevrons-up", GREEN, glyph_stroke=3.5)

    sub = ("A compact gear inspection companion for World of Warcraft Retail. "
           "Compare per-spec references and spot upgrades worth a closer look.")
    c.paragraph(96, 574, sub, "segoe", 26.5, (198, 212, 234), max_width=716, line_height=39.5)

    # capability chips
    chips = [("INSPECT", GOLD), ("COMPARE", CYAN), ("UPGRADE", GREEN), ("TRACK", GOLD_LIGHT)]
    x = 94
    for label, col in chips:
        box = draw_pill(c, label, x=x, y=735, h=40, size=15.0, tracking=1.5, fg=TEXT, bg=(11, 23, 41),
                        border=LINE, dot=col, dot_r=3.4, pad_x=17)
        x += box[4] + 12

    draw_footer(c, "SEE YOUR GEAR. FIND YOUR NEXT UPGRADE.", "GENERATED BRAND GRAPHIC · 01 / 05", accent=GOLD)
    print("cover headline widths:",
          round(c.text_width("SEE YOUR GEAR.", "din-bold", head_size, 0.4), 1),
          round(c.text_width("FIND YOUR NEXT", "din-bold", head_size, 0.4), 1),
          round(w3, 1))
    return c.save(OUT / "qfx-gearbrief-cover-overview-1600x900.png", (1600, 900))


# ============================================================================
# 02 — GEAR INSPECTION (generated layout + real CurseForge screenshot in frame)
# ============================================================================
def page_gear_inspection():
    bg = make_studio_background(1600, 900, S=S, gold_pos=(1460, 60), cyan_pos=(900, 840),
                                gold_strength=0.10, cyan_strength=0.11, grid=True)
    c = Canvas(1600, 900, S=S, bg=bg)
    draw_topbar(c, "WORLD OF WARCRAFT · RETAIL", right_dot=CYAN)
    draw_page_backdrop(c, CYAN, "left")

    draw_kicker(c, "01 / GEAR INSPECTION", GOLD, y=119, x=88)
    ts = 57
    ty = 150
    p1, p2 = "Every slot. One ", "readable brief."
    c.text(88, ty, p1, "din-bold", ts, WHITE, anchor="la")
    w1 = c.text_width(p1, "din-bold", ts)
    c.gradient_text(88 + w1, ty, p2, "din-bold", ts, [GOLD_PALE, GOLD, GOLD_DEEP], "diag", anchor="la")
    print("inspection title width:", round(w1 + c.text_width(p2, "din-bold", ts), 1), "ends x", round(88 + w1 + c.text_width(p2, "din-bold", ts), 1))

    sub = ("Item level, gems, enchants, upgrade info, durability and stats in one compact panel.")
    c.paragraph(90, 226, sub, "segoe", 25.5, TEXT_SOFT, max_width=820, line_height=36.5)

    rows = [
        ("stats", GOLD, "Item level overview", "Equipped ilvl and every slot in one readable list."),
        ("gem", CYAN, "Gems and enchants", "Socket icons and enchant details beside each item."),
        ("chevrons-up", GOLD, "Upgrade and set info", "Track and rank, crafted quality, tier summaries and markers."),
        ("shield", CYAN, "Stats and durability", "Optional stat overview plus durability for every equipped slot."),
    ]
    row_tops = [328, 423, 518, 613]
    for i, ((kind, accent, title, desc), top) in enumerate(zip(rows, row_tops)):
        draw_icon_tile(c, 88, top, 60, kind, accent)
        c.text(174, top - 1, title, "din-bold", 27, WHITE, anchor="la", tracking=0.2)
        c.text(174, top + 35, desc, "segoe", 21.5, TEXT_SOFT, anchor="la")
        if i < len(rows) - 1:
            draw_divider(c, 174, 866, top + 84, LINE_SOFT, 1.1)

    # info strip
    c.rrect_gradient((88, 720, 866, 778), 16, [(16, 31, 54), (10, 21, 38)], "diag", outline=LINE, outline_width=1.2)
    draw_icon_tile(c, 104, 732, 34, "search", CYAN, glyph_stroke=3.6)
    c.text(152, 749, "Works on other characters you can inspect, too.", "segoe", 21, TEXT, anchor="lm")

    # --- framed real screenshot ----------------------------------------------
    src = ROOT / "sources" / "curseforge-existing-gear-panel-original.png"
    ow, oh = Image.open(src).size  # 425 x 534
    scale = 1.14
    sw, sh = round(ow * scale), round(oh * scale)
    pad = 14
    fw, fh = sw + pad * 2, sh + pad * 2
    fx, fy = 1512 - fw, 149
    sx, sy = fx + pad, fy + pad
    # soft ambient glow, then drop shadow, then gradient metal frame
    gl = c.new_layer()
    ImageDraw.Draw(gl).rounded_rectangle(tuple(int(v * S) for v in (fx - 12, fy - 12, fx + fw + 12, fy + fh + 12)),
                                          radius=int(38 * S), fill=alpha(CYAN_DEEP, 62))
    c.composite(gl, blur=38)
    c.rrect_gradient((fx, fy, fx + fw, fy + fh), 30, [(49, 76, 114), (22, 42, 70), (12, 25, 45)], "diag",
                     shadow=dict(blur=30, offset=(0, 22), color=(0, 0, 0), alpha_val=205),
                     outline=mix(LINE, WHITE, 0.16), outline_width=1.5)
    # inner bevel
    c.rr((fx + 5, fy + 5, fx + fw - 5, fy + fh - 5), 26, outline=(94, 132, 176, 90), width=1.1)
    paste_rounded_image(c, src, sx, sy, sw, sh, 17.5)
    c.rr((sx, sy, sx + sw, sy + sh), 17.5, outline=(5, 11, 21), width=2.0)
    draw_corner_brackets(c, (fx - 9, fy - 9, fx + fw + 9, fy + fh + 9), 38, 2.6, alpha(GOLD, 235), corners="tl")
    draw_corner_brackets(c, (fx - 9, fy - 9, fx + fw + 9, fy + fh + 9), 38, 2.6, alpha(CYAN, 225), corners="br")
    # label tied to the real screenshot
    draw_pill(c, "EXISTING IN-GAME SCREENSHOT", x=fx + 22, y=fy - 17, h=34, size=13.1, tracking=1.25,
              fg=CYAN_LIGHT, bg=(8, 22, 39), border=alpha(CYAN, 185), dot=CYAN, dot_r=3.4, pad_x=15)
    c.text(1512, 801, "Existing CurseForge screenshot · shown uncropped inside a generated frame.",
           "segoe", 17.2, MUTED, anchor="ra")
    print("inspection screenshot placement:", sw, sh, "at", sx, sy, "frame", fx, fy, fw, fh)

    draw_footer(c, "SEE YOUR GEAR. FIND YOUR NEXT UPGRADE.", "REAL UI SCREENSHOT IN FRAME · 02 / 05",
                accent=CYAN, right_color=CYAN_LIGHT)
    return c.save(OUT / "qfx-gearbrief-gear-inspection-1600x900.png", (1600, 900))


# ============================================================================
# 03 — BAG UPGRADE FINDER (generated schematic illustration)
# ============================================================================
def _bag_slot(c, x, y, size, kind, accent, flagged=False, variant=0):
    if flagged:
        gl = c.new_layer()
        ImageDraw.Draw(gl).rounded_rectangle(tuple(int(v * S) for v in (x - 7, y - 7, x + size + 7, y + size + 7)),
                                              radius=int(20 * S), fill=alpha(GREEN, 70))
        c.composite(gl, blur=15)
    base = mix(NAVY_800, accent, 0.17 if not flagged else 0.24)
    c.rrect_gradient((x, y, x + size, y + size), 13,
                     [base, mix(NAVY_900, accent, 0.035)], "diag",
                     outline=alpha(GREEN, 220) if flagged else alpha(accent, 70),
                     outline_width=2.2 if flagged else 1.2)
    # inner lower sheen
    sh = c.new_layer()
    ImageDraw.Draw(sh).arc(tuple(int(v * S) for v in (x + 8, y + 8, x + size - 8, y + size - 8)),
                           200, 340, fill=alpha(mix(accent, WHITE, 0.5), 48 if not flagged else 85),
                           width=int(1.4 * S))
    c.composite(sh)
    draw_item_glyph(c, kind, x + size / 2, y + size / 2, size * 0.56,
                    alpha(mix(accent, WHITE, 0.36), 190 if not flagged else 255),
                    alpha(mix(accent, WHITE, 0.62), 125 if not flagged else 220),
                    stroke=2.7)
    if flagged:
        bx, by = x + size - 10, y + 10
        c.ellipse((bx - 17, by - 17, bx + 17, by + 17), fill=(6, 27, 20), outline=GREEN, width=2.0)
        draw_glyph(c, "chevrons-up", bx, by, 19, GREEN_LIGHT, stroke=3.3)


def page_bag_upgrade():
    bg = make_studio_background(1600, 900, S=S, gold_pos=(1420, 220), cyan_pos=(800, 790),
                                gold_strength=0.105, cyan_strength=0.135, grid=True)
    c = Canvas(1600, 900, S=S, bg=bg)
    draw_topbar(c, "WORLD OF WARCRAFT · RETAIL", right_dot=CYAN)
    draw_page_backdrop(c, GREEN, "left")

    draw_kicker(c, "02 / BAG UPGRADE FINDER", GOLD, y=119, x=88)
    ts = 57
    # title: gold emphasis on "upgrade", white rest
    x = 88
    for txt, col in [("Your next ", WHITE), ("upgrade", None), ("", WHITE)]:
        if txt == "upgrade":
            c.gradient_text(x, 150, txt, "din-bold", ts, [GOLD_PALE, GOLD_LIGHT, GOLD, GOLD_DEEP], "diag",
                            anchor="la")
            x += c.text_width(txt, "din-bold", ts)
        elif txt:
            c.text(x, 150, txt, "din-bold", ts, col, anchor="la")
            x += c.text_width(txt, "din-bold", ts)
    c.text(88, 208, "may already be in your bags.", "din-bold", ts, WHITE, anchor="la")
    print("bag title widths:", round(x - 88, 1), round(c.text_width("may already be in your bags.", "din-bold", ts), 1))

    sub = ("GearBrief flags candidates worth a second look, checked against your spec, "
           "equipped loadout and selected content profile.")
    c.paragraph(90, 286, sub, "segoe", 24.2, TEXT_SOFT, max_width=790, line_height=35)

    rows = [
        ("chevrons-up", GREEN, "Green arrows in your bags", "Blizzard bags, EllesmereUI Bags and Baganator."),
        ("sliders", CYAN, "More than item level", "Spec, equipped loadout and selected Mythic+ or raid profile."),
        ("gem", GOLD, "Track-aware and craft-aware",
         "Top reachable track ilvl and crafted quality where readable."),
        ("shield", CYAN, "Whole-loadout checks", "Weapon combinations, set thresholds and unique-equipped limits."),
    ]
    tops = [378, 462, 546, 632]
    for i, ((kind, accent, title, desc), top) in enumerate(zip(rows, tops)):
        draw_icon_tile(c, 88, top, 54, kind, accent)
        c.text(166, top - 1, title, "din-bold", 24.5, WHITE, anchor="la", tracking=0.15)
        c.paragraph(166, top + 31, desc, "segoe", 20.2, TEXT_SOFT, max_width=704, line_height=24.5)
        if i < len(rows) - 1:
            draw_divider(c, 166, 886, top + 78, LINE_SOFT, 1.0)

    # tolerance command strip
    c.rrect_gradient((88, 712, 886, 772), 16, [(16, 31, 54), (10, 21, 38)], "diag",
                     outline=LINE, outline_width=1.2)
    draw_icon_tile(c, 104, 726, 32, "terminal", GOLD, glyph_stroke=3.8)
    c.text(148, 742, "/gearbrief threshold N", "mono-b", 17.6, GOLD_LIGHT, anchor="lm", tracking=0.0)
    cmdw = c.text_width("/gearbrief threshold N", "mono-b", 17.6, 0.0)
    c.text(148 + cmdw + 11, 742, "· secondary-stat comparison tolerance (0–100)",
           "segoe", 17.9, TEXT_SOFT, anchor="lm")

    # --- right: clearly labelled schematic panel -----------------------------
    px, py, pw, ph = 914, 146, 598, 652
    c.rrect_gradient((px, py, px + pw, py + ph), 30, [(17, 31, 53), (9, 18, 33), (7, 14, 26)], "diag",
                     shadow=dict(blur=28, offset=(0, 18), color=(0, 0, 0), alpha_val=190),
                     outline=LINE, outline_width=1.4)
    # fine inner frame
    c.rr((px + 7, py + 7, px + pw - 7, py + ph - 7), 24, outline=(84, 112, 154, 52), width=1.0)
    # header
    c.ellipse((px + 26, py + 22, px + 34, py + 30), fill=GREEN)
    c.text(px + 42, py + 19, "SCHEMATIC ILLUSTRATION", "mono", 14.0, GREEN_LIGHT, anchor="la", tracking=1.28)
    c.text(px + pw - 26, py + 19, "NOT A GAME SCREENSHOT", "mono", 12.4, DIM, anchor="ra", tracking=1.1)

    # bag card
    bx0, by0, bx1, by1 = px + 24, py + 60, px + pw - 24, py + 298
    c.rrect_gradient((bx0, by0, bx1, by1), 18, [(14, 28, 48), (9, 18, 32)], "diag",
                     outline=LINE, outline_width=1.1)
    c.text(bx0 + 20, by0 + 14, "YOUR BAGS", "mono", 13.0, MUTED, anchor="la", tracking=1.55)
    draw_pill(c, "2 FLAGGED", right=bx1 - 16, y=by0 + 10, h=25, size=11.2, tracking=1.1,
              fg=GREEN_LIGHT, bg=(6, 24, 19), border=alpha(GREEN, 145), dot=GREEN, dot_r=2.7, pad_x=10)
    slots = [
        ("helm", GOLD), ("ring", CYAN), ("blade", (130, 160, 240)), ("chest", GOLD), ("boots", CYAN), ("gem", GREEN),
        ("cloak", (150, 140, 235)), ("trinket", GOLD), ("chest", CYAN), ("ring", GREEN), ("boots", (130, 150, 220)), ("gem", CYAN),
    ]
    flagged = {(0, 1), (1, 3)}
    size, gap = 78, 8
    gx0 = bx0 + 22
    for row in range(2):
        for col in range(6):
            idx = row * 6 + col
            kind, accent = slots[idx]
            _bag_slot(c, gx0 + col * (size + gap), by0 + 48 + row * (size + gap), size, kind, accent,
                      flagged=(row, col) in flagged, variant=idx)

    # connector (flow points down toward the checks)
    cx = px + pw / 2
    con = c.new_layer()
    dcon = ImageDraw.Draw(con)
    dcon.line([(cx * S, (by1 + 4) * S), (cx * S, (by1 + 30) * S)],
              fill=alpha(GREEN, 130), width=int(1.6 * S))
    dcon.ellipse(((cx - 2.3) * S, (by1 + 5) * S, (cx + 2.3) * S, (by1 + 9.6) * S), fill=alpha(GREEN, 220))
    for off in (0, 7):
        dcon.line([((cx - 6) * S, (by1 + 18 + off) * S), (cx * S, (by1 + 24 + off) * S),
                   ((cx + 6) * S, (by1 + 18 + off) * S)], fill=alpha(GREEN, 205), width=int(2.2 * S), joint="curve")
    c.composite(con)

    # check chips 2x2
    chip_labels = ["Spec & loadout", "Track cap & crafted quality", "Set thresholds", "Unique-equipped limits"]
    cw2, chh = (pw - 60) / 2, 56
    for i, label in enumerate(chip_labels):
        row, col = divmod(i, 2)
        cx0 = px + 24 + col * (cw2 + 12)
        cy0 = 480 + row * (chh + 10)
        c.rrect_gradient((cx0, cy0, cx0 + cw2, cy0 + chh), 14, [(14, 28, 47), (10, 21, 37)], "diag",
                         outline=LINE_SOFT, outline_width=1.0)
        c.ellipse((cx0 + 14, cy0 + chh / 2 - 10, cx0 + 34, cy0 + chh / 2 + 10),
                  fill=(8, 27, 35), outline=alpha(CYAN, 170), width=1.4)
        draw_glyph(c, "check", cx0 + 24, cy0 + chh / 2, 13, CYAN_LIGHT, stroke=2.9)
        lines = c.wrap(label, "segoe-sb", 16.2, cw2 - 60)
        lh = 20
        ty = cy0 + chh / 2 - len(lines) * lh / 2 + 1
        for j, ln in enumerate(lines):
            c.text(cx0 + 44, ty + j * lh, ln, "segoe-sb", 16.2, TEXT, anchor="la")

    # illustrative tooltip result
    rx0, ry0, rx1, ry1 = px + 24, 616, px + pw - 24, 768
    c.rrect_gradient((rx0, ry0, rx1, ry1), 18, [(18, 35, 42), (10, 24, 30)], "diag",
                     outline=alpha(GREEN, 155), outline_width=1.4,
                     shadow=dict(blur=18, offset=(0, 10), color=(0, 0, 0), alpha_val=120))
    c.rr((rx0 + 16, ry0 + 14, rx0 + 46, ry0 + 44), 9, fill=(7, 29, 22), outline=alpha(GREEN, 220), width=1.4)
    draw_glyph(c, "chevrons-up", rx0 + 31, ry0 + 29, 17, GREEN_LIGHT, stroke=3.2)
    c.text(rx0 + 58, ry0 + 12, "GEAR UPGRADE", "din-bold", 20, GREEN_LIGHT, anchor="la", tracking=1.15)
    c.text(rx1 - 18, ry0 + 18, "ILLUSTRATIVE TOOLTIP", "mono", 11.6, DIM, anchor="ra", tracking=1.05)
    c.text(rx0 + 16, ry0 + 50, "Flagged for a closer look.", "din-bold", 26.5, WHITE, anchor="la")
    c.text(rx0 + 16, ry0 + 88, "A decision aid — not a DPS simulation or loot promise.",
           "segoe", 17.2, TEXT_SOFT, anchor="la")
    c.text(rx0 + 16, ry0 + 116, "Illustrative tooltip line; not real item data.",
           "segoe", 14.4, MUTED, anchor="la")

    draw_footer(c, "SEE YOUR GEAR. FIND YOUR NEXT UPGRADE.", "SCHEMATIC ILLUSTRATION · 03 / 05",
                accent=GREEN, right_color=GREEN_LIGHT)
    return c.save(OUT / "qfx-gearbrief-bag-upgrade-finder-1600x900.png", (1600, 900))


# ============================================================================
# 04 — RECOMMENDATIONS, STAT TARGETS & TIES (generated schematic illustration)
# ============================================================================
def _small_badge(c, text, x, y, color, font="mono", size=10.8, h=24, tracking=1.0, bg=None):
    tw = c.text_width(text, font, size, tracking)
    w = tw + 24
    c.rr((x, y, x + w, y + h), h / 2, fill=bg or mix(NAVY_900, color, 0.12), outline=alpha(color, 130), width=1.0)
    c.text(x + w / 2, y + h / 2, text, font, size, mix(color, WHITE, 0.35), anchor="mm", tracking=tracking)
    return w


def page_recommendations():
    bg = make_studio_background(1600, 900, S=S, gold_pos=(1400, 120), cyan_pos=(760, 830),
                                gold_strength=0.12, cyan_strength=0.11, grid=True)
    c = Canvas(1600, 900, S=S, bg=bg)
    draw_topbar(c, "WORLD OF WARCRAFT · RETAIL", right_dot=CYAN)
    draw_page_backdrop(c, GOLD, "left")

    draw_kicker(c, "03 / RECOMMENDATIONS & TARGETS", GOLD, y=119, x=88)
    ts = 56
    c.text(88, 150, "Per-spec references.", "din-bold", ts, WHITE, anchor="la")
    c.gradient_text(88, 210, "Personal tracking.", "din-bold", ts, [GOLD_PALE, GOLD_LIGHT, GOLD, GOLD_DEEP], "diag",
                    anchor="la")
    sub = ("Compare per-specialization gear references for Mythic+ and raid, then set your own stat goals.")
    c.paragraph(90, 284, sub, "segoe", 24.2, TEXT_SOFT, max_width=690, line_height=35)

    rows = [
        ("stats", GOLD, "Specialization references", "Mythic+ and Raid views with BIS, TOP1–TOP3 and N/R labels."),
        ("target", CYAN, "Custom stat targets", "Set your own secondary-stat goals and follow progress with a bar."),
        ("tie", GOLD, "Tie marks on your display", "Click a divider to show adjacent stats as tied (≈)."),
    ]
    tops = [380, 456, 532]
    for i, ((kind, accent, title, desc), top) in enumerate(zip(rows, tops)):
        draw_icon_tile(c, 88, top, 54, kind, accent)
        c.text(166, top - 1, title, "din-bold", 24.0, WHITE, anchor="la", tracking=0.15)
        c.paragraph(166, top + 31, desc, "segoe", 19.9, TEXT_SOFT, max_width=655, line_height=24.5)
        if i < len(rows) - 1:
            draw_divider(c, 166, 788, top + 72, LINE_SOFT, 1.0)

    # tracking-aid callout
    c.rrect_gradient((88, 610, 788, 794), 24, [(28, 39, 57), (16, 27, 44)], "diag",
                     shadow=dict(blur=22, offset=(0, 12), color=(0, 0, 0), alpha_val=150),
                     outline=alpha(GOLD, 120), outline_width=1.3)
    c.rrect_gradient((88, 610, 92.5, 794), 2.2, [GOLD, GOLD_DEEP], "v")
    draw_icon_tile(c, 108, 634, 42, "info", GOLD, glyph_stroke=3.4)
    c.text(164, 631, "Tracking aids only", "din-bold", 24.5, GOLD_LIGHT, anchor="la", tracking=0.2)
    c.paragraph(108, 678,
                "Tie marks (≈) change only the displayed priority. Custom targets track your own progress. "
                "Neither retunes reference data or upgrade-finder scoring.",
                "segoe", 18.3, TEXT, max_width=644, line_height=26.5)
    draw_divider(c, 108, 768, 748, alpha(GOLD, 90), 1.0)
    c.text(108, 760, "DISPLAY ONLY  ·  PERSONAL TRACKING  ·  NO SCORING CHANGE",
           "mono", 12.2, MUTED, anchor="la", tracking=1.35)

    # --- right: schematic reference / tracking view --------------------------
    px, py, pw, ph = 826, 146, 686, 652
    c.rrect_gradient((px, py, px + pw, py + ph), 30, [(17, 31, 53), (9, 18, 33), (7, 14, 26)], "diag",
                     shadow=dict(blur=28, offset=(0, 18), color=(0, 0, 0), alpha_val=190),
                     outline=LINE, outline_width=1.4)
    c.rr((px + 7, py + 7, px + pw - 7, py + ph - 7), 24, outline=(84, 112, 154, 52), width=1.0)
    c.ellipse((px + 26, py + 22, px + 34, py + 30), fill=CYAN)
    c.text(px + 42, py + 19, "SCHEMATIC ILLUSTRATION", "mono", 14.0, CYAN_LIGHT, anchor="la", tracking=1.28)
    c.text(px + pw - 26, py + 19, "NOT A GAME SCREENSHOT", "mono", 12.4, DIM, anchor="ra", tracking=1.1)

    x0, x1 = px + 22, px + pw - 22
    card_w = x1 - x0

    # card 1 — reference labels
    y0 = py + 54
    c.rrect_gradient((x0, y0, x1, y0 + 122), 18, [(14, 28, 48), (10, 20, 36)], "diag",
                     outline=LINE_SOFT, outline_width=1.0)
    c.text(x0 + 18, y0 + 14, "SPEC REFERENCE VIEW", "mono", 12.6, GOLD, anchor="la", tracking=1.35)
    # segmented content-type tabs
    tab_y = y0 + 10
    def tab(label, right, active):
        tw = c.text_width(label, "mono-b", 12.2, 0.9)
        w = tw + 24
        xx = right - w
        if active:
            c.rrect_gradient((xx, tab_y, xx + w, tab_y + 27), 8, [mix(NAVY_800, GOLD, 0.28), mix(NAVY_900, GOLD, 0.08)],
                             outline=alpha(GOLD, 170), outline_width=1.1)
            c.text(xx + w / 2, tab_y + 13.5, label, "mono-b", 12.2, GOLD_LIGHT, anchor="mm", tracking=0.9)
        else:
            c.rr((xx, tab_y, xx + w, tab_y + 27), 8, fill=(11, 22, 38), outline=LINE_SOFT, width=1.0)
            c.text(xx + w / 2, tab_y + 13.5, label, "mono-b", 12.2, MUTED, anchor="mm", tracking=0.9)
        return w
    w_raid = tab("RAID", x1 - 18, False)
    tab("MYTHIC+", x1 - 18 - w_raid - 6, True)

    # reference label chips
    labels = [("BIS", GOLD, 92), ("TOP1–TOP3", CYAN, 160), ("N/R", (146, 164, 190), 84)]
    lx = x0 + 18
    for text, col, w in labels:
        c.rrect_gradient((lx, y0 + 50, lx + w, y0 + 92), 10, [mix(NAVY_800, col, 0.25), mix(NAVY_900, col, 0.06)],
                         outline=alpha(col, 150), outline_width=1.2)
        c.text(lx + w / 2, y0 + 70.5, text, "din-bold", 18.2, mix(col, WHITE, 0.38), anchor="mm", tracking=0.3)
        lx += w + 12
    c.text(x0 + 18, y0 + 99, "Specialization reference labels · hover in game for item details.",
           "segoe", 15.6, TEXT_SOFT, anchor="la")

    # card 2 — stat priority with a tie divider
    y0 = py + 190
    c.rrect_gradient((x0, y0, x1, y0 + 184), 18, [(14, 28, 48), (10, 20, 36)], "diag",
                     outline=LINE_SOFT, outline_width=1.0)
    c.text(x0 + 18, y0 + 14, "STAT PRIORITY", "mono", 12.6, MUTED, anchor="la", tracking=1.35)
    _small_badge(c, "DISPLAY NOTE", x1 - 18 - c.text_width("DISPLAY NOTE", "mono", 10.8, 1.0) - 24,
                 y0 + 9, GOLD, h=24)
    stats = [("CRIT", (255, 180, 96)), ("HASTE", (126, 232, 210)), ("MASTERY", (246, 200, 102)),
             ("VERS", (135, 170, 255))]
    tw = 118
    gap = 32
    sx = x0 + (card_w - (4 * tw + 3 * gap)) / 2
    sy = y0 + 48
    chip_cx = []
    for i, (label, accent) in enumerate(stats):
        xx = sx + i * (tw + gap)
        chip_cx.append(xx)
        c.rrect_gradient((xx, sy, xx + tw, sy + 56), 12, [mix(NAVY_800, accent, 0.19), mix(NAVY_900, accent, 0.05)],
                         outline=alpha(accent, 115), outline_width=1.2)
        draw_l = c.new_layer()
        ImageDraw.Draw(draw_l).polygon(_scale_pts(c, [(xx + 18, sy + 22), (xx + 24, sy + 28), (xx + 18, sy + 34),
                                                     (xx + 12, sy + 28)]), fill=accent)
        c.composite(draw_l)
        c.text(xx + 33, sy + 28, label, "din-bold", 17.0, WHITE, anchor="lm", tracking=0.25)
    # connectors
    for i in range(3):
        cx = sx + (i + 1) * tw + i * gap + gap / 2
        if i == 0:
            c.rrect_gradient((cx - 14, sy + 10, cx + 14, sy + 42), 8, [(44, 35, 17), (27, 24, 16)], "v",
                             outline=alpha(GOLD, 190), outline_width=1.2)
            c.text(cx, sy + 26, "≈", "segoe-b", 23, GOLD_LIGHT, anchor="mm")
        else:
            c.text(cx, sy + 26, ">", "segoe-b", 17, DIM, anchor="mm")
    c.text(x0 + 18, y0 + 116, "Click the ≈ divider to mark adjacent stats as tied.",
           "segoe-sb", 16.9, GOLD_LIGHT, anchor="la")
    c.text(x0 + 18, y0 + 143, "Display-only note · reference order and upgrade scoring stay unchanged.",
           "segoe", 14.8, TEXT_SOFT, anchor="la")

    # card 3 — custom stat targets
    y0 = py + 388
    c.rrect_gradient((x0, y0, x1, y0 + 198), 18, [(14, 28, 48), (10, 20, 36)], "diag",
                     outline=LINE_SOFT, outline_width=1.0)
    c.text(x0 + 18, y0 + 14, "CUSTOM STAT TARGETS", "mono", 12.6, MUTED, anchor="la", tracking=1.35)
    _small_badge(c, "PERSONAL TRACKING", x1 - 18 - c.text_width("PERSONAL TRACKING", "mono", 10.8, 1.0) - 24,
                 y0 + 9, CYAN, h=24)
    target_rows = [("Crit", 0.80, GOLD, "28 / 35%"), ("Haste", 0.73, CYAN, "22 / 30%"),
                   ("Mastery", 1.0, GREEN, "27 / 25%")]
    for i, (label, frac, col, value) in enumerate(target_rows):
        ry = y0 + 49 + i * 39
        c.text(x0 + 22, ry + 13, label, "segoe-sb", 16.4, TEXT, anchor="lm")
        bx, bw, bh = x0 + 112, card_w - 220, 9
        c.rrect_gradient((bx, ry + 9, bx + bw, ry + 9 + bh), bh / 2, [(8, 16, 29), (14, 26, 44)], "h",
                         outline=LINE_SOFT, outline_width=0.9)
        c.rrect_gradient((bx, ry + 9, bx + max(14, bw * frac), ry + 9 + bh), bh / 2,
                         [mix(col, WHITE, 0.30), col, mix(col, NAVY_950, 0.30)], "h")
        # end cap spark
        cap_x = bx + max(14, bw * frac)
        c.ellipse((cap_x - 2.2, ry + 9 + bh / 2 - 2.2, cap_x + 2.2, ry + 9 + bh / 2 + 2.2),
                  fill=mix(col, WHITE, 0.55))
        c.text(x1 - 20, ry + 13, value, "mono", 14.4, TEXT_SOFT, anchor="rm", tracking=0.2)
    c.text(x0 + 18, y0 + 168, "Illustrative layout and sample values — not live character data.",
           "segoe", 15.0, MUTED, anchor="la")

    # bottom reminder strip
    sy = py + 602
    c.rrect_gradient((x0, sy, x1, sy + 38), 12, [(22, 32, 46), (15, 24, 37)], "h",
                     outline=alpha(GOLD, 85), outline_width=1.0)
    draw_glyph(c, "info", x0 + 23, sy + 19, 17, GOLD, stroke=3.0)
    c.text(x0 + 44, sy + 19, "Tracking aids only · no effect on reference order or upgrade-finder scoring.",
           "segoe", 15.6, TEXT_SOFT, anchor="lm")

    draw_footer(c, "SEE YOUR GEAR. FIND YOUR NEXT UPGRADE.", "SCHEMATIC ILLUSTRATION · 04 / 05",
                accent=GOLD, right_color=GOLD_LIGHT)
    return c.save(OUT / "qfx-gearbrief-recommendations-stat-targets-1600x900.png", (1600, 900))


# ============================================================================
# 05 — COMPATIBILITY & LANGUAGES (generated overview diagram)
# ============================================================================
def _compat_card(c, box, status, title, desc, accent, glyph):
    x0, y0, x1, y1 = box
    c.rrect_gradient(box, 20, [(16, 30, 50), (10, 20, 36)], "diag",
                     outline=LINE, outline_width=1.15,
                     shadow=dict(blur=16, offset=(0, 9), color=(0, 0, 0), alpha_val=120))
    # accent edge
    c.rrect_gradient((x0, y0 + 16, x0 + 3.2, y1 - 16), 1.6, [accent, mix(accent, NAVY_950, 0.35)], "v")
    c.text(x0 + 20, y0 + 15, status, "mono", 10.6, accent, anchor="la", tracking=1.12)
    draw_glyph(c, glyph, x1 - 32, y0 + 33, 23, alpha(mix(accent, WHITE, 0.28), 190), stroke=2.7)
    c.text(x0 + 20, y0 + 35, title, "din-bold", 20.5, WHITE, anchor="la", tracking=0.1)
    c.paragraph(x0 + 20, y0 + 66, desc, "segoe", 15.7, TEXT_SOFT, max_width=x1 - x0 - 40, line_height=20.4)


def _code_pill(c, x, y, text, color, h=38, size=16.8):
    tw = c.text_width(text, "mono-b", size, 0.05)
    w = tw + 28
    c.rrect_gradient((x, y, x + w, y + h), 9, [(7, 14, 26), (12, 24, 41)], "v",
                     outline=alpha(color, 95), outline_width=1.1)
    c.text(x + 14, y + h / 2, text, "mono-b", size, color, anchor="lm", tracking=0.05)
    return w


def page_compatibility():
    bg = make_studio_background(1600, 900, S=S, gold_pos=(360, 100), cyan_pos=(1370, 760),
                                gold_strength=0.105, cyan_strength=0.14, grid=True)
    c = Canvas(1600, 900, S=S, bg=bg)
    draw_topbar(c, "WORLD OF WARCRAFT · RETAIL", right_dot=CYAN)
    draw_page_backdrop(c, CYAN, "left")

    draw_kicker(c, "04 / COMPATIBILITY & ACCESS", CYAN, y=119, x=88)
    ts = 57
    p1, p2 = "Fits your UI. ", "Built for Retail."
    c.text(88, 150, p1, "din-bold", ts, WHITE, anchor="la")
    w1 = c.text_width(p1, "din-bold", ts)
    c.gradient_text(88 + w1, 150, p2, "din-bold", ts, [CYAN_PALE, CYAN_LIGHT, CYAN, CYAN_DEEP], "diag", anchor="la")
    print("compat title width:", round(w1 + c.text_width(p2, "din-bold", ts), 1))
    c.text(90, 230, "Standalone by default, with optional styling and bag overlays when those addons are enabled.",
           "segoe", 24.0, TEXT_SOFT, anchor="la")

    # --- ecosystem connections (drawn under the cards) -----------------------
    con = c.new_layer()
    d = ImageDraw.Draw(con)
    routes = [
        ([(362, 424), (339, 424), (339, 388), (316, 388)], GOLD),
        ([(662, 424), (685, 424), (685, 388), (708, 388)], CYAN),
        ([(362, 526), (339, 526), (339, 664), (316, 664)], GOLD),
        ([(662, 526), (685, 526), (685, 664), (708, 664)], CYAN),
    ]
    for pts, col in routes:
        sp = _scale_pts(c, pts)
        d.line(sp, fill=alpha(col, 125), width=int(1.5 * S), joint="curve")
        for px, py in (sp[0], sp[-1]):
            r = 3.1 * S
            d.ellipse((px - r, py - r, px + r, py + r), fill=alpha(col, 175))
        # small signal dot at the bend
        px_, py_ = sp[1]
        d.ellipse((px_ - 2.2 * S, py_ - 2.2 * S, px_ + 2.2 * S, py_ + 2.2 * S), fill=alpha(col, 110))
    c.composite(con)

    # --- hub card -------------------------------------------------------------
    hx0, hy0, hx1, hy1 = 362, 352, 662, 614
    gl = c.new_layer()
    dg = ImageDraw.Draw(gl)
    dg.ellipse(((hx0 - 15) * S, (hy0 - 5) * S, (hx0 + 160) * S, (hy0 + 150) * S), fill=alpha(GOLD, 45))
    dg.ellipse(((hx1 - 150) * S, (hy1 - 145) * S, (hx1 + 18) * S, (hy1 + 10) * S), fill=alpha(CYAN, 50))
    c.composite(gl, blur=45)
    c.rrect_gradient((hx0, hy0, hx1, hy1), 28, [(23, 40, 64), (12, 24, 42), (9, 18, 33)], "diag",
                     shadow=dict(blur=24, offset=(0, 15), color=(0, 0, 0), alpha_val=165),
                     outline=mix(LINE, WHITE, 0.10), outline_width=1.5)
    c.rrect_gradient((hx0 + 22, hy0 + 0, hx1 - 22, hy0 + 2.2), 1.1, [alpha(GOLD, 0), GOLD, alpha(CYAN, 160), alpha(CYAN, 0)], "h")
    draw_brand_mark(c, 512 - 50, 376, 100, shadow=True)
    c.text(512, 486, "QFX GearBrief", "din-bold", 29.5, WHITE, anchor="ma", tracking=0.1)
    c.text(512, 526, "Gear assistant for Retail", "segoe", 17.2, TEXT_SOFT, anchor="ma")
    # hub tags
    tags = [("RETAIL ONLY", CYAN), ("STANDALONE", GOLD)]
    tws = [c.text_width(t, "mono", 10.9, 1.2) + 26 for t, _ in tags]
    total = sum(tws) + 8
    tx = 512 - total / 2
    for (label, col), w in zip(tags, tws):
        c.rr((tx, 562, tx + w, 590), 14, fill=mix(NAVY_900, col, 0.10), outline=alpha(col, 125), width=1.0)
        c.text(tx + w / 2, 576, label, "mono", 10.9, mix(col, WHITE, 0.30), anchor="mm", tracking=1.2)
        tx += w + 8

    # --- satellite cards ------------------------------------------------------
    _compat_card(c, (88, 302, 316, 422), "CORE · STANDALONE", "Blizzard UI",
                 "Standalone layout for the default UI.", GOLD, "shield")
    _compat_card(c, (708, 302, 936, 422), "OPTIONAL STYLE", "EllesmereUI",
                 "Optional EllesmereUI styling when enabled.", CYAN, "sparkle")
    _compat_card(c, (88, 642, 316, 762), "OPTIONAL BAGS", "EllesmereUI Bags",
                 "Bag arrow overlays when the bag addon is enabled.", GREEN, "bag")
    _compat_card(c, (708, 642, 936, 762), "OPTIONAL BAGS", "Baganator",
                 "Bag arrow overlays when Baganator is installed.", GREEN, "bag")
    c.text(88, 778, "Optional integrations apply only when the related addon is enabled or installed.",
           "segoe", 15.7, MUTED, anchor="la")

    # --- right panel: languages + commands -----------------------------------
    px, py, pw, ph = 980, 300, 532, 498
    c.rrect_gradient((px, py, px + pw, py + ph), 30, [(17, 31, 53), (9, 18, 33), (7, 14, 26)], "diag",
                     shadow=dict(blur=28, offset=(0, 18), color=(0, 0, 0), alpha_val=190),
                     outline=LINE, outline_width=1.4)
    c.rr((px + 7, py + 7, px + pw - 7, py + ph - 7), 24, outline=(84, 112, 154, 52), width=1.0)
    c.text(px + 26, py + 22, "LANGUAGES & COMMANDS", "mono", 14.0, CYAN_LIGHT, anchor="la", tracking=1.5)
    c.text(px + pw - 26, py + 23, "RETAIL · EN / ZH-CN / ZH-TW", "mono", 11.4, MUTED, anchor="ra", tracking=1.0)

    chips = [("EN", "English", "segoe-sb", 146), ("简中", "简体中文", "zh", 156), ("繁中", "繁體中文", "zh", 156)]
    cx = px + 26
    for code, label, lfont, w in chips:
        c.rrect_gradient((cx, py + 58, cx + w, py + 108), 12, [(15, 30, 50), (10, 21, 38)], "diag",
                         outline=LINE, outline_width=1.0)
        c.text(cx + 14, py + 66, code, "mono" if code == "EN" else "zh-b", 12.4, GOLD, anchor="la", tracking=0.6)
        c.text(cx + 14, py + 86, label, lfont, 16.6, WHITE, anchor="la")
        cx += w + 10
    c.paragraph(px + 26, py + 120,
                "Russian settings are partially translated; unlisted text falls back to English.",
                "segoe", 16.4, TEXT_SOFT, max_width=474, line_height=22.8)
    draw_divider(c, px + 26, px + pw - 26, py + 180, LINE_SOFT, 1.1)

    c.text(px + 26, py + 196, "SLASH COMMANDS", "mono", 13.4, GOLD, anchor="la", tracking=1.4)
    cmd1_y = py + 220
    cw1 = _code_pill(c, px + 26, cmd1_y, "/gearbrief", GOLD_LIGHT)
    # small primary-command marker
    badge_x = px + 26 + cw1 + 10
    c.rr((badge_x, cmd1_y + 9, badge_x + 66, cmd1_y + 29), 10, fill=mix(NAVY_900, GOLD, 0.13),
         outline=alpha(GOLD, 130), width=1.0)
    c.text(badge_x + 33, cmd1_y + 19, "PRIMARY", "mono", 9.8, GOLD_LIGHT, anchor="mm", tracking=1.1)
    c.text(px + 26, cmd1_y + 48, "Open settings — or the QFX Addon Manager page when installed.",
           "segoe", 15.7, TEXT_SOFT, anchor="la")
    cmd2_y = py + 310
    _code_pill(c, px + 26, cmd2_y, "/gearbrief threshold N", CYAN_LIGHT)
    c.text(px + 26, cmd2_y + 48, "Set the secondary-stat comparison tolerance (0–100).",
           "segoe", 15.7, TEXT_SOFT, anchor="la")
    draw_divider(c, px + 26, px + pw - 26, py + 390, LINE_SOFT, 1.1)

    notes = [
        "Retail only — see the Files tab for supported versions.",
        "Install folder: QFXGearBrief.",
        "No external tools or extra libraries are needed.",
    ]
    for i, note in enumerate(notes):
        yy = py + 406 + i * 24
        c.ellipse((px + 28, yy + 5, px + 34, yy + 11), fill=CYAN)
        c.text(px + 42, yy, note, "segoe", 15.2, TEXT_SOFT, anchor="la")

    draw_footer(c,
                "UNOFFICIAL ADDON · NOT AFFILIATED WITH BLIZZARD ENTERTAINMENT, ELLESMEREUI OR BAGANATOR",
                "GENERATED COMPATIBILITY OVERVIEW · 05 / 05", accent=CYAN, right_color=CYAN_LIGHT)
    return c.save(OUT / "qfx-gearbrief-compatibility-overview-1600x900.png", (1600, 900))


# ============================================================================
# CLI
# ============================================================================
PAGES = {
    "cover": page_cover,
    "inspection": page_gear_inspection,
    "bag": page_bag_upgrade,
    "recommendations": page_recommendations,
    "compatibility": page_compatibility,
}


def main(argv):
    names = argv[1:] or list(PAGES.keys())
    for name in names:
        if name not in PAGES:
            print("not implemented yet:", name)
            continue
        print("rendering", name)
        PAGES[name]()
    print("done")


if __name__ == "__main__":
    main(sys.argv)
