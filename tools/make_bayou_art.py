# Bayou Butchery's own pictures: the family portraits, each generation further along. Original work.
#   python -I tools/make_bayou_art.py art/bayou
import os, random, sys
from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
W, H = 512, 656


def blob(d, x, y, rx, ry, fill, outline=None, width=1):
    d.ellipse([x - rx, y - ry, x + rx, y + ry], fill=fill, outline=outline, width=width)


def portrait(i):
    """One sitter, facing the camera. `k` runs from 0 (only just) to 1 (all the way)."""
    rng = random.Random(70 + i)
    k = i / 4.0
    baby = i == 4
    img = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(img)
    for y in range(H):
        d.line([(0, y), (W, y)], fill=int(62 + 34 * (1 - abs(y - H * 0.4) / H)))
    blob(d, W / 2, H * 0.38, 210, 260, 104)
    img = img.filter(ImageFilter.GaussianBlur(50))
    d = ImageDraw.Draw(img)
    cx = W / 2
    # Shoulders in their Sunday best, or a christening gown.
    d.polygon([(cx - 210, H), (cx - 150, 470), (cx - 50, 430), (cx + 50, 430), (cx + 150, 470), (cx + 210, H)], fill=196 if baby else 34)
    if not baby:
        d.polygon([(cx - 52, 432), (cx, 560), (cx + 52, 432)], fill=186)
        d.polygon([(cx - 14, 452), (cx + 14, 452), (cx + 24, 590), (cx, 620), (cx - 24, 590)], fill=48)
    skin = 176
    head_w = 112 + 46 * k
    head_y = 300 + 24 * k
    # Ears: small and high at first, then flaps.
    for side in (-1, 1):
        ex = cx + side * (head_w - 6)
        d.polygon([(ex - side * 22, head_y - 46), (ex + side * (20 + 76 * k), head_y - 70 - 92 * k), (ex + side * 8, head_y + 8)], fill=skin - 12, outline=80)
    blob(d, cx, head_y, head_w, 138 - 10 * k, skin)
    blob(d, cx, head_y + 60, head_w * (0.62 + 0.3 * k), 86, skin)
    # Hair, or what is left of it.
    if i < 3:
        d.pieslice([cx - head_w - 6, head_y - 160, cx + head_w + 6, head_y + 40], 185, 355, fill=40 if i != 1 else 56)
        blob(d, cx, head_y - 50, head_w - 14, 76, skin)
    else:
        for _ in range(46):
            x = cx + rng.uniform(-head_w * 0.6, head_w * 0.6)
            d.line([(x, head_y - 118), (x + rng.uniform(-10, 10), head_y - 150 - rng.random() * 14)], fill=70, width=2)
    # Eyes: set wider and smaller with every generation, and too bright.
    for side in (-1, 1):
        x = cx + side * (44 + 30 * k)
        blob(d, x, head_y - 24, 24 - 8 * k, 14 - 3 * k, 214, 60, 3)
        blob(d, x, head_y - 24, 8, 8, 22)
        blob(d, x - 3, head_y - 27, 2, 2, 255)
        d.line([(x - 28, head_y - 46 + side * 3), (x + 28, head_y - 46 - side * 3)], fill=58, width=7)
    # The nose becoming the thing.
    nose_w = 24 + 52 * k
    nose_h = 18 + 30 * k
    nose_y = head_y + 40
    if k < 0.2:
        d.line([(cx, head_y - 20), (cx - 10, nose_y), (cx + 14, nose_y + 6)], fill=104, width=5)
    else:
        blob(d, cx, nose_y, nose_w, nose_h, skin - 14, 76, 4)
    for side in (-1, 1):
        blob(d, cx + side * nose_w * 0.42, nose_y + 2, 4 + 9 * k, 6 + 12 * k, 30)
    mouth_y = head_y + 98
    d.arc([cx - 40 - 34 * k, mouth_y - 30, cx + 40 + 34 * k, mouth_y + 14], 20, 160, fill=50, width=7)
    for side in (-1, 1):
        if i >= 2:
            x = cx + side * (30 + 26 * k)
            d.polygon([(x - 7, mouth_y + 8), (x + side * 8 * k, mouth_y - 16 - 34 * k), (x + 9, mouth_y + 8)], fill=228, outline=90)
    if baby:
        d.arc([cx - 190, 110, cx + 190, 520], 180, 360, fill=220, width=34)
    # Age the print: grain, spots, a vignette, sepia, and a crack or two.
    img = img.filter(ImageFilter.GaussianBlur(1.3))
    grain = Image.effect_noise((W, H), 34).point(lambda v: v - 128 + 128)
    img = ImageChops.add(img, grain, 1.0, -128)
    vignette = Image.new("L", (W, H), 0)
    blob(ImageDraw.Draw(vignette), W / 2, H * 0.45, 260, 340, 255)
    vignette = vignette.filter(ImageFilter.GaussianBlur(70))
    img = ImageChops.multiply(img, vignette.point(lambda v: 60 + v * 195 // 255))
    d = ImageDraw.Draw(img)
    for _ in range(90):
        x, y = rng.randrange(W), rng.randrange(H)
        blob(d, x, y, rng.random() * 2.5, rng.random() * 2.5, rng.choice([30, 230]))
    for _ in range(3):
        x, y = rng.randrange(W), 0
        while y < H:
            nx, ny = x + rng.randrange(-24, 25), y + rng.randrange(20, 60)
            d.line([(x, y), (nx, ny)], fill=200, width=1)
            x, y = nx, ny
            if rng.random() < 0.2:
                break
    sepia = Image.merge("RGB", [img.point(lambda v: min(255, int(v * 1.05 + 14))), img.point(lambda v: int(v * 0.90 + 6)), img.point(lambda v: int(v * 0.66))])
    # The frame.
    f = ImageDraw.Draw(sepia)
    for n, colour in [(0, (50, 32, 14)), (10, (128, 96, 40)), (24, (70, 46, 18)), (32, (20, 12, 4))]:
        f.rectangle([n, n, W - 1 - n, H - 1 - n], outline=colour, width=10 if n < 24 else 8)
    sepia.save(os.path.join(OUT, "portrait%d.png" % i))


for i in range(5):
    portrait(i)
open(os.path.join(OUT, "CREDITS.txt"), "w").write("Family portraits for Bayou Butchery: original, generated by tools/make_bayou_art.py.\n")
print("done")
