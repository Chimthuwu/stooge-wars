"""Draws the livery decal atlas: art/liveries/decals.png (2048 x 1024, sixteen 512 x 256 cells).

Everything here is original: a stroked block alphabet defined below, no font files, no outside artwork.
Run:  python -I tools/make_livery_art.py
Cell order is the one in livery/livery.gd (DECAL_*). Text is fictional team and brand names.
"""
import math
import os
import sys

from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art", "liveries")
CELL_W, CELL_H = 512, 256
COLS, ROWS = 4, 4

# Letters in a unit box: x 0..1, y 0..1 (y grows downward). Each glyph is a list of polylines.
G = {
    "A": [[(0, 1), (.5, 0), (1, 1)], [(.2, .66), (.8, .66)]],
    "B": [[(0, 0), (.7, 0), (.95, .14), (.95, .36), (.7, .5), (0, .5)], [(.7, .5), (1, .64), (1, .86), (.75, 1), (0, 1), (0, 0)]],
    "C": [[(1, .2), (.72, 0), (.3, 0), (0, .25), (0, .75), (.3, 1), (.72, 1), (1, .8)]],
    "D": [[(0, 0), (.55, 0), (1, .25), (1, .75), (.55, 1), (0, 1), (0, 0)]],
    "E": [[(1, 0), (0, 0), (0, 1), (1, 1)], [(0, .5), (.8, .5)]],
    "F": [[(1, 0), (0, 0), (0, 1)], [(0, .5), (.72, .5)]],
    "G": [[(1, .2), (.72, 0), (.3, 0), (0, .25), (0, .75), (.3, 1), (.72, 1), (1, .8), (1, .55), (.55, .55)]],
    "H": [[(0, 0), (0, 1)], [(1, 0), (1, 1)], [(0, .5), (1, .5)]],
    "I": [[(.5, 0), (.5, 1)], [(.2, 0), (.8, 0)], [(.2, 1), (.8, 1)]],
    "J": [[(1, 0), (1, .75), (.72, 1), (.3, 1), (0, .75)]],
    "K": [[(0, 0), (0, 1)], [(1, 0), (0, .58)], [(.3, .42), (1, 1)]],
    "L": [[(0, 0), (0, 1), (1, 1)]],
    "M": [[(0, 1), (0, 0), (.5, .58), (1, 0), (1, 1)]],
    "N": [[(0, 1), (0, 0), (1, 1), (1, 0)]],
    "O": [[(.3, 0), (.7, 0), (1, .25), (1, .75), (.7, 1), (.3, 1), (0, .75), (0, .25), (.3, 0)]],
    "P": [[(0, 1), (0, 0), (.75, 0), (1, .2), (1, .4), (.75, .6), (0, .6)]],
    "Q": [[(.3, 0), (.7, 0), (1, .25), (1, .75), (.7, 1), (.3, 1), (0, .75), (0, .25), (.3, 0)], [(.6, .7), (1, 1.08)]],
    "R": [[(0, 1), (0, 0), (.75, 0), (1, .2), (1, .4), (.75, .6), (0, .6)], [(.5, .6), (1, 1)]],
    "S": [[(1, .16), (.75, 0), (.25, 0), (0, .2), (.1, .42), (.9, .58), (1, .8), (.75, 1), (.25, 1), (0, .84)]],
    "T": [[(0, 0), (1, 0)], [(.5, 0), (.5, 1)]],
    "U": [[(0, 0), (0, .75), (.25, 1), (.75, 1), (1, .75), (1, 0)]],
    "V": [[(0, 0), (.5, 1), (1, 0)]],
    "W": [[(0, 0), (.25, 1), (.5, .4), (.75, 1), (1, 0)]],
    "X": [[(0, 0), (1, 1)], [(1, 0), (0, 1)]],
    "Y": [[(0, 0), (.5, .5), (1, 0)], [(.5, .5), (.5, 1)]],
    "Z": [[(0, 0), (1, 0), (0, 1), (1, 1)]],
    "0": [[(.3, 0), (.7, 0), (1, .25), (1, .75), (.7, 1), (.3, 1), (0, .75), (0, .25), (.3, 0)]],
    "1": [[(.25, .2), (.6, 0), (.6, 1)]],
    "2": [[(0, .2), (.3, 0), (.7, 0), (1, .22), (.9, .5), (0, 1), (1, 1)]],
    "3": [[(0, .1), (.3, 0), (.75, 0), (1, .2), (.8, .46), (.4, .5), (.85, .54), (1, .8), (.75, 1), (.3, 1), (0, .9)]],
    "4": [[(.8, 1), (.8, 0), (0, .68), (1, .68)]],
    "5": [[(1, 0), (.1, 0), (0, .45), (.6, .4), (1, .62), (.9, .9), (.55, 1), (0, .9)]],
    "6": [[(.9, .1), (.55, 0), (.2, .15), (0, .5), (0, .8), (.3, 1), (.7, 1), (1, .78), (.85, .5), (.5, .45), (.1, .6)]],
    "7": [[(0, 0), (1, 0), (.4, 1)]],
    "8": [[(.3, .5), (0, .3), (.2, 0), (.8, 0), (1, .3), (.7, .5), (1, .72), (.8, 1), (.2, 1), (0, .72), (.3, .5)]],
    "9": [[(.1, .9), (.45, 1), (.8, .85), (1, .5), (1, .2), (.7, 0), (.3, 0), (0, .22), (.15, .5), (.5, .55), (.9, .4)]],
    "-": [[(.1, .5), (.9, .5)]],
    ".": [[(.5, .98), (.5, 1)]],
}

SKEW = 0.18


def text_width(s, h, gap=0.22):
    w = 0.0
    for ch in s:
        w += h * (0.12 if ch == " " else (0.34 if ch in "I1.-" else 0.66)) + h * gap * 0.5
    return w


def draw_text(img, s, x, y, h, fill, outline=None, outline_w=0, shadow=None, skew=SKEW, gap=0.22):
    """Stroked letters; x, y is the top-left of the first one. Returns the right edge."""
    stroke = max(2, int(h * 0.19))
    d = ImageDraw.Draw(img)
    cx = x
    for ch in s:
        if ch == " ":
            cx += h * 0.12 + h * gap * 0.5
            continue
        paths = G.get(ch)
        w = h * (0.34 if ch in "I1.-" else 0.66)
        if paths:
            for layer in ((shadow, 1), (outline, 2), (fill, 0)):
                col, kind = layer
                if col is None:
                    continue
                extra = outline_w * 2 if kind == 2 else 0
                ox = oy = 0
                if kind == 1:
                    ox, oy = h * 0.07, h * 0.07
                    extra = outline_w * 2
                for path in paths:
                    pts = [(cx + px * w + (1.0 - py) * h * skew + ox, y + py * h + oy) for px, py in path]
                    d.line(pts, fill=col, width=stroke + int(extra), joint="curve")
                    r = (stroke + extra) / 2.0
                    for p in (pts[0], pts[-1]):
                        d.ellipse((p[0] - r, p[1] - r, p[0] + r, p[1] + r), fill=col)
        cx += w + h * gap * 0.5
    return cx


def centred(img, s, cy, h, fill, outline=None, outline_w=0, shadow=None, left=0, right=CELL_W, **kw):
    sk = kw.get("skew", SKEW)
    while text_width(s, h) + h * sk + outline_w * 2 + 8 > (right - left) - 24 and h > 20:
        h *= 0.97
    tw = text_width(s, h)
    x = left + (right - left - tw) * 0.5
    draw_text(img, s, x, cy - h * 0.5, h, fill, outline, outline_w, shadow, **kw)


def cell(index):
    return Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))


def slash(img, x0, y0, w, h, fill, lean=0.35):
    d = ImageDraw.Draw(img)
    d.polygon([(x0 + h * lean, y0), (x0 + h * lean + w, y0), (x0 + w, y0 + h), (x0, y0 + h)], fill=fill)


def banner(img, x0, y0, x1, y1, fill, lean=0.18):
    d = ImageDraw.Draw(img)
    k = (y1 - y0) * lean
    d.polygon([(x0 + k, y0), (x1, y0), (x1 - k, y1), (x0, y1)], fill=fill)


def star4(img, cx, cy, r, fill):
    d = ImageDraw.Draw(img)
    pts = []
    for i in range(8):
        a = math.pi / 4 * i - math.pi / 2
        rad = r if i % 2 == 0 else r * 0.28
        pts.append((cx + math.cos(a) * rad, cy + math.sin(a) * rad))
    d.polygon(pts, fill=fill)


def heart(img, cx, cy, r, fill):
    d = ImageDraw.Draw(img)
    d.ellipse((cx - r, cy - r * 0.9, cx, cy + r * 0.1), fill=fill)
    d.ellipse((cx, cy - r * 0.9, cx + r, cy + r * 0.1), fill=fill)
    d.polygon([(cx - r * 0.97, cy - r * 0.2), (cx + r * 0.97, cy - r * 0.2), (cx, cy + r * 1.0)], fill=fill)


def build():
    cells = []

    # 0 STOOGE: yellow on black, three slashes under it
    c = cell(0)
    centred(c, "STOOGE", 108, 118, (255, 214, 28, 255), (12, 12, 14, 255), 7)
    for i in range(3):
        slash(c, 120 + i * 90, 188, 60, 26, (12, 12, 14, 255))
    cells.append(c)

    # 1 CHIMI: white and hot pink with sparkles and hearts
    c = cell(1)
    centred(c, "CHIMI", 112, 122, (255, 255, 255, 255), (255, 60, 150, 255), 8, skew=0.1)
    heart(c, 66, 206, 20, (255, 60, 150, 255))
    heart(c, 446, 206, 20, (255, 60, 150, 255))
    star4(c, 442, 38, 24, (255, 255, 255, 255))
    star4(c, 70, 40, 16, (255, 120, 190, 255))
    star4(c, 256, 212, 11, (255, 255, 255, 255))
    cells.append(c)

    # 2 HELLMAN: ember orange, black outline, a bolt
    c = cell(2)
    centred(c, "HELLMAN", 112, 106, (255, 120, 24, 255), (14, 8, 8, 255), 7)
    d = ImageDraw.Draw(c)
    d.polygon([(214, 188), (300, 188), (270, 214), (306, 214), (210, 250), (240, 216), (206, 216)], fill=(255, 210, 40, 255))
    cells.append(c)

    # 3 GREEDO: lime, deep green outline, three triangles
    c = cell(3)
    centred(c, "GREEDO", 108, 112, (170, 255, 70, 255), (10, 60, 24, 255), 7)
    d = ImageDraw.Draw(c)
    for i in range(3):
        x = 164 + i * 70
        d.polygon([(x, 214), (x + 56, 214), (x + 28, 176)], fill=(10, 60, 24, 255))
    cells.append(c)

    # 4 DIXON: white on a navy banner, red rule
    c = cell(4)
    banner(c, 16, 40, 496, 176, (14, 28, 80, 255))
    centred(c, "DIXON", 108, 84, (255, 255, 255, 255), None, 0)
    d = ImageDraw.Draw(c)
    d.rectangle((52, 192, 460, 204), fill=(220, 40, 40, 255))
    d.rectangle((52, 212, 460, 220), fill=(255, 255, 255, 255))
    cells.append(c)

    # 5 GOOCH: brown, orange drips
    c = cell(5)
    centred(c, "GOOCH", 92, 112, (92, 54, 24, 255), (255, 168, 40, 255), 6, skew=0.1)
    d = ImageDraw.Draw(c)
    for x, ln in [(110, 56), (190, 34), (262, 70), (336, 40), (408, 58)]:
        d.rounded_rectangle((x - 9, 150, x + 9, 150 + ln), 9, fill=(255, 168, 40, 255))
        d.ellipse((x - 14, 150 + ln - 8, x + 14, 150 + ln + 20), fill=(255, 168, 40, 255))
    cells.append(c)

    # 6 GLEEGACK: teal, purple outline, bubbles
    c = cell(6)
    centred(c, "GLEEGACK", 118, 96, (60, 235, 205, 255), (70, 30, 120, 255), 6, skew=0.08)
    d = ImageDraw.Draw(c)
    for x, y, r in [(70, 52, 14), (100, 30, 9), (446, 214, 15), (410, 232, 8), (60, 214, 8)]:
        d.ellipse((x - r, y - r, x + r, y + r), outline=(70, 30, 120, 255), width=5)
    cells.append(c)

    # 7 SLOOMA: mint with a wave
    c = cell(7)
    centred(c, "SLOOMA", 100, 112, (190, 255, 220, 255), (30, 140, 120, 255), 6, skew=0.06)
    d = ImageDraw.Draw(c)
    pts = [(30 + i * 8, 200 + math.sin(i * 0.5) * 12) for i in range(58)]
    d.line(pts, fill=(30, 140, 120, 255), width=10, joint="curve")
    d.line([(x, y + 22) for x, y in pts], fill=(190, 255, 220, 255), width=7, joint="curve")
    cells.append(c)

    # 8 DOZ: white, ZZZ, moon
    c = cell(8)
    centred(c, "DOZ", 134, 130, (245, 248, 255, 255), (20, 24, 70, 255), 7, skew=0.05, left=0, right=410)
    draw_text(c, "Z", 394, 54, 40, (170, 190, 255, 255), (20, 24, 70, 255), 3)
    draw_text(c, "Z", 432, 26, 52, (170, 190, 255, 255), (20, 24, 70, 255), 3)
    d = ImageDraw.Draw(c)
    d.ellipse((420, 120, 476, 176), fill=(255, 236, 160, 255))
    d.ellipse((436, 112, 492, 168), fill=(0, 0, 0, 0))
    cells.append(c)

    # 9 PETA: cyan, a binary strip
    c = cell(9)
    centred(c, "PETA", 98, 118, (60, 232, 255, 255), (6, 40, 60, 255), 7)
    draw_text(c, "0101 1010 0110", 36, 188, 34, (6, 40, 60, 255), None, 0, skew=0.0, gap=0.5)
    cells.append(c)

    # 10 sponsors A: three fictional brand badges
    c = cell(10)
    d = ImageDraw.Draw(c)
    banner(c, 10, 8, 500, 78, (250, 250, 250, 255), 0.1)
    centred(c, "NOVA OIL", 43, 44, (200, 24, 40, 255), None, 0)
    banner(c, 10, 92, 500, 162, (16, 16, 18, 255), 0.1)
    centred(c, "VOLT", 127, 44, (255, 220, 0, 255), None, 0)
    banner(c, 10, 176, 500, 246, (30, 90, 200, 255), 0.1)
    centred(c, "KAIJU TIRES", 211, 44, (255, 255, 255, 255), None, 0)
    cells.append(c)

    # 11 sponsors B (retro)
    c = cell(11)
    d = ImageDraw.Draw(c)
    d.rounded_rectangle((16, 12, 496, 118), 20, fill=(250, 238, 200, 255), outline=(150, 60, 20, 255), width=6)
    centred(c, "ZENITH", 65, 58, (150, 60, 20, 255), None, 0, skew=0.0)
    d.rounded_rectangle((16, 134, 496, 244), 20, fill=(150, 60, 20, 255))
    centred(c, "APEX 86", 189, 58, (250, 238, 200, 255), None, 0, skew=0.0)
    cells.append(c)

    # 12 drift team
    c = cell(12)
    centred(c, "KAZE", 82, 118, (255, 255, 255, 255), (230, 30, 80, 255), 7, skew=0.25)
    draw_text(c, "DRIFT TEAM", 90, 164, 46, (14, 14, 18, 255), None, 0, skew=0.25, gap=0.4)
    slash(c, 20, 214, 140, 18, (230, 30, 80, 255), 0.6)
    slash(c, 340, 214, 140, 18, (230, 30, 80, 255), 0.6)
    cells.append(c)

    # 13 cyber
    c = cell(13)
    d = ImageDraw.Draw(c)
    d.rectangle((14, 14, 498, 242), outline=(60, 240, 255, 255), width=5)
    centred(c, "ZERO-1", 90, 100, (60, 240, 255, 255), None, 0, skew=0.0)
    d.rectangle((40, 158, 470, 166), fill=(255, 60, 200, 255))
    draw_text(c, "NEON GRID RACING", 56, 190, 30, (255, 60, 200, 255), None, 0, skew=0.0, gap=0.45)
    cells.append(c)

    # 14 graffiti tag
    c = cell(14)
    centred(c, "RIOT", 120, 150, (255, 230, 40, 255), (16, 12, 24, 255), 9, shadow=(255, 50, 120, 255), skew=0.3)
    cells.append(c)

    # 15 hazard badge
    c = cell(15)
    d = ImageDraw.Draw(c)
    d.rounded_rectangle((20, 40, 492, 216), 18, fill=(255, 200, 20, 255), outline=(16, 16, 18, 255), width=8)
    centred(c, "CAUTION", 100, 62, (16, 16, 18, 255), None, 0, skew=0.0)
    draw_text(c, "UNIT 07", 150, 150, 44, (16, 16, 18, 255), None, 0, skew=0.0, gap=0.4)
    cells.append(c)

    atlas = Image.new("RGBA", (CELL_W * COLS, CELL_H * ROWS), (0, 0, 0, 0))
    for i, img in enumerate(cells):
        atlas.paste(img, ((i % COLS) * CELL_W, (i // COLS) * CELL_H))
    return atlas


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    atlas = build()
    path = os.path.join(OUT, "decals.png")
    atlas.save(path)
    print("wrote", os.path.abspath(path), atlas.size)
