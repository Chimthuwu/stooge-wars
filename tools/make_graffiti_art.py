"""Paints the graffiti the arenas share into art/graffiti/ (all original lettering treatments).

python -I tools/make_graffiti_art.py <folder with the fonts> art/graffiti

Every picture is lettering on nothing: the wall it is put on is the background. One writer, one style;
piece_* is their big work, tag_* the same name written fast, stencil_* cut and sprayed.
"""
import math
import random
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

FONTS, OUT = sys.argv[1], sys.argv[2]
INK = (22, 19, 30)
W, H = 1024, 512


def font(name, size):
    return ImageFont.truetype("%s/%s.ttf" % (FONTS, name), size)


def letters(word, face, size, overlap=0.0, tilt=0.0, bounce=0.0, grow=0.0, seed=1, squash=1.0):
    """A list of masks, one per letter, set along the middle of the canvas and fitted to it."""
    rng = random.Random(seed)
    while True:
        f = font(face, size)
        steps = [f.getlength(c) * (1 - overlap) for c in word]
        if sum(steps) < W - 170 or size < 60:
            break
        size -= 6
    x = (W - sum(steps)) / 2
    out = []
    for i, c in enumerate(word):
        k = 1 + (grow if i % 2 == 0 else -grow)
        g = font(face, int(size * k))
        layer = Image.new("L", (W, H), 0)
        y = H / 2 + (bounce if i % 2 else -bounce) * size + rng.uniform(-0.03, 0.03) * size
        ImageDraw.Draw(layer).text((x + steps[i] / 2, y), c, font=g, fill=255, anchor="mm")
        layer = layer.rotate(rng.uniform(-tilt, tilt), Image.BICUBIC, center=(x + steps[i] / 2, y))
        out.append(layer)
        x += steps[i]
    if squash != 1.0:
        out = [m.resize((W, int(H * squash))).crop((0, int(H * (squash - 1) / 2), W, int(H * (squash - 1) / 2) + H)) for m in out]
    return out


def bend(mask, shape):
    """Push a mask up and down along its length: shape(u) gives (offset, height scale) for u in -1..1."""
    a = np.asarray(mask)
    h, w = a.shape[:2]
    u = np.linspace(-1, 1, w)
    off, scale = np.vectorize(shape)(u)
    ys = np.arange(h)[:, None]
    src = (ys - h / 2 - off[None, :] * h) / scale[None, :] + h / 2
    src = np.clip(np.rint(src), 0, h - 1).astype(int)
    return Image.fromarray(a[src, np.arange(w)[None, :]])


def lean(mask, k):
    return mask.transform(mask.size, Image.AFFINE, (1, k, -k * H / 2, 0, 1, 0), Image.BICUBIC)


def fat(mask, r):
    while r > 0:
        step = min(r, 5)
        mask = mask.filter(ImageFilter.MaxFilter(step * 2 + 1))
        r -= step
    return mask.filter(ImageFilter.GaussianBlur(1.2)).point(lambda v: 255 if v > 127 else 0)


def join(masks):
    out = Image.new("L", masks[0].size, 0)
    for m in masks:
        out = ImageChops.lighter(out, m)
    return out


def shift(mask, dx, dy):
    out = Image.new(mask.mode, mask.size, 0)
    out.paste(mask, (dx, dy))
    return out


def fade(stops, size=None, top=0.18, bottom=0.82):
    size = size or (W, H)
    y = np.clip((np.linspace(0, 1, size[1]) - top) / (bottom - top), 0, 1) * (len(stops) - 1)
    i = np.minimum(y.astype(int), len(stops) - 2)
    t = (y - i)[:, None]
    s = np.array(stops, float)
    row = s[i] * (1 - t) + s[i + 1] * t
    return Image.fromarray(np.repeat(row[:, None, :], size[0], 1).astype(np.uint8))


def lay(img, mask, paint):
    if isinstance(paint, tuple):
        paint = Image.new("RGB", img.size, paint)
    img.paste(paint.convert("RGBA"), (0, 0), mask)


def edge_light(mask, dx, dy, r=0):
    m = ImageChops.subtract(mask, shift(mask, dx, dy))
    return fat(m, r) if r else m


def drip(img, rng, mask, colour, count, longest=90, wide=(4, 9)):
    d = ImageDraw.Draw(img)
    a = np.asarray(mask) > 128
    cols = np.nonzero(a.any(0))[0]
    for _ in range(count):
        x = int(rng.choice(cols.tolist()))
        y = int(np.nonzero(a[:, x])[0].max())
        r = rng.randint(*wide) / 2
        n = rng.randint(longest // 4, longest)
        d.rounded_rectangle([x - r, y - 8, x + r, y + n], r, fill=colour + (255,))
        d.ellipse([x - r * 1.5, y + n - r * 2, x + r * 1.5, y + n + r], fill=colour + (255,))


def grain(size, scale, seed):
    rng = np.random.default_rng(seed)
    out = np.zeros((size[1], size[0]))
    for k, weight in ((scale, 1.0), (scale // 3, 0.6), (3, 0.35)):
        small = rng.random((size[1] // k + 2, size[0] // k + 2)) * 255
        out += weight * np.asarray(Image.fromarray(small.astype(np.uint8)).resize(size, Image.BICUBIC), float) / 255
    return out / 1.95


def weather(img, amount, seed):
    """Old paint: flaked off in patches, thinner towards the bottom."""
    a = np.asarray(img).copy()
    g = grain(img.size, 42, seed) + np.linspace(0.06, -0.06, img.size[1])[:, None]
    a[..., 3] = np.where(g < np.quantile(g, amount), 0, a[..., 3])
    return Image.fromarray(a)


def dull(img, k):
    a = np.asarray(img).astype(float)
    grey = a[..., :3].mean(-1, keepdims=True)
    a[..., :3] = (grey + (a[..., :3] - grey) * k) * (0.86 + 0.14 * k)
    return Image.fromarray(a.astype(np.uint8))


def canvas(h=H):
    return Image.new("RGBA", (W, h), (0, 0, 0, 0))


# ---------------------------------------------------------------- the writers
def hellman():
    """Blackletter gone sharp: every foot and shoulder drawn out to a point, lit from under."""
    img = canvas()
    ms = letters("Hellman", "UnifrakturCook-Bold", 340, 0.02, 2, 0.0, 0.0, 3)
    m = lean(join(ms), 0.12)
    m = bend(m, lambda u: (0.05 * u * u - 0.02, 1.1 + 0.16 * u * u))
    spikes = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(spikes)
    a = np.asarray(m) > 128
    cols = np.nonzero(a.any(0))[0]
    rng = random.Random(5)
    for x in range(int(cols[0]) + 12, int(cols[-1]) - 6, 46):
        c = np.nonzero(a[:, x])[0]
        if len(c) < 20:
            continue
        lo, hi = int(c.max()), int(c.min())
        n = rng.randint(34, 80)
        d.polygon([(x - 11, lo - 12), (x + 11, lo - 12), (x - 8, lo + n)], fill=255)
        if rng.random() < 0.55:
            d.polygon([(x - 9, hi + 12), (x + 9, hi + 12), (x + 14, hi - n * 0.8)], fill=255)
    m = ImageChops.lighter(m, spikes)
    lay(img, shift(fat(m, 12), 10, 12), (120, 16, 22))
    lay(img, fat(m, 10), INK)
    lay(img, m, fade([(250, 238, 206), (250, 178, 60), (214, 52, 34)], top=0.25, bottom=0.8))
    lay(img, ImageChops.multiply(edge_light(m, 4, 5), m), (255, 252, 236))
    return img


def greedo():
    """Fat bubbles leaning on each other, each letter over the last."""
    img = canvas()
    ms = letters("GREEDO", "Chango-Regular", 330, 0.06, 8, 0.05, 0.05, 8, 1.15)
    whole = fat(join(ms), 14)
    lay(img, shift(fat(whole, 6), 8, 10), (232, 60, 130))
    lay(img, fat(whole, 5), (232, 60, 130))
    fill = fade([(214, 246, 92), (88, 204, 84), (20, 128, 96)])
    for m in ms:
        f = fat(m, 2)
        lay(img, fat(f, 7), INK)
        lay(img, f, fill)
        low = ImageChops.multiply(edge_light(f, -8, -10), f)
        lay(img, low, (14, 96, 84))
        shine = ImageChops.multiply(ImageChops.subtract(shift(f, 9, 10), shift(f, 14, 18)), f)
        shine = ImageChops.multiply(shine, Image.fromarray(np.where(np.arange(H)[:, None] < H * 0.47, 255, 0).astype(np.uint8).repeat(W, 1)))
        lay(img, shine, (250, 255, 226))
    return img


def dixon():
    """Chrome and black, done in one pass at night."""
    img = canvas()
    ms = letters("DIXON", "Knewave-Regular", 400, 0.05, 5, 0.03, 0.05, 12)
    m = lean(join(ms), 0.18)
    m = bend(m, lambda u: (0.06 * u, 1.05 + 0.12 * u))
    for k in range(30, 0, -2):
        lay(img, shift(fat(m, 7), -k, k // 2), INK)
    lay(img, fat(m, 9), INK)
    chrome = fade([(246, 250, 255), (176, 192, 210), (92, 108, 134), (232, 238, 244), (150, 164, 184)], top=0.24, bottom=0.78)
    lay(img, m, chrome)
    lay(img, ImageChops.multiply(edge_light(m, 5, 6), m), (255, 255, 255))
    rng = random.Random(2)
    drip(img, rng, fat(m, 9), INK, 5, 70, (4, 7))
    return img


def gooch():
    """Two lazy eyes in the Os, everything swollen."""
    img = canvas()
    ms = letters("GOOCH", "Chango-Regular", 330, 0.12, 7, 0.06, 0.08, 21)
    ms = [bend(m, lambda u: (0, 1.16 - 0.2 * abs(u))) for m in ms]
    whole = fat(join(ms), 8)
    lay(img, shift(fat(whole, 8), 0, 14), (70, 34, 96))
    lay(img, fat(whole, 8), (70, 34, 96))
    order = [0, 4, 1, 3, 2]
    fill = fade([(255, 226, 206), (255, 150, 150), (232, 82, 128)])
    for i in order:
        f = fat(ms[i], 3)
        lay(img, fat(f, 8), INK)
        lay(img, f, fill)
        lay(img, ImageChops.multiply(edge_light(f, 6, 8), f), (255, 246, 236))
    d = ImageDraw.Draw(img)
    for i, look in ((1, 7), (2, -8)):
        ys, xs = np.nonzero(np.asarray(ms[i]) > 128)
        cx, cy = xs.mean(), ys.mean()
        d.ellipse([cx - 45, cy - 50, cx + 45, cy + 50], fill=(255, 252, 240), outline=INK, width=8)
        d.ellipse([cx + look - 16, cy + 2, cx + look + 16, cy + 36], fill=INK)
        d.pieslice([cx - 49, cy - 54, cx + 49, cy + 46], 180, 360, fill=(255, 150, 150), outline=INK, width=8)
    return img


def gleegack():
    """Wildstyle: letters cut on the slant, locked together, arrows off both ends, slime running out."""
    img = canvas()
    ms = letters("GLEEGACK", "Bangers-Regular", 330, -0.03, 6, 0.06, 0.05, 33)
    ms = [lean(m, 0.2 if i % 2 else 0.04) for i, m in enumerate(ms)]
    arrows = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(arrows)
    d.line([(150, 352), (92, 392), (112, 300), (66, 262)], fill=255, width=26, joint="curve")
    d.polygon([(34, 236), (112, 238), (66, 306)], fill=255)
    d.line([(866, 180), (930, 128), (914, 214), (958, 250)], fill=255, width=26, joint="curve")
    d.polygon([(996, 282), (916, 272), (968, 208)], fill=255)
    ms.append(arrows)
    whole = join(ms)
    for k in range(28, 0, -2):
        lay(img, shift(fat(whole, 6), k, k), (52, 20, 92))
    lay(img, fat(whole, 14), (238, 252, 226))
    lay(img, fat(whole, 9), INK)
    fill = fade([(240, 255, 110), (126, 226, 60), (16, 158, 110)])
    for m in ms:
        lay(img, fat(m, 5), INK)
        lay(img, m, fill)
        lay(img, ImageChops.multiply(edge_light(m, -7, -9), m), (12, 112, 92))
        lay(img, ImageChops.multiply(edge_light(m, 4, 4), m), (252, 255, 214))
    drip(img, random.Random(9), whole, (126, 226, 60), 8, 110, (6, 12))
    return img


def slooma():
    """Slow, heavy and melting."""
    img = canvas()
    ms = letters("SLOOMA", "RubikWetPaint-Regular", 300, 0.02, 3, 0.02, 0.05, 14)
    m = bend(fat(join(ms), 3), lambda u: (0.06 * math.sin(u * 4.2) - 0.05, 1.18))
    rng = random.Random(4)
    run = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    drip(run, rng, m, (255, 255, 255), 16, 130, (8, 17))
    m = ImageChops.lighter(m, run.split()[3])
    lay(img, shift(fat(m, 9), 9, 7), (24, 60, 128))
    lay(img, fat(m, 8), INK)
    lay(img, m, fade([(122, 246, 232), (96, 124, 246), (170, 60, 214), (240, 78, 180)], top=0.2, bottom=0.95))
    lay(img, ImageChops.multiply(edge_light(m, 6, 5), m), (232, 255, 255))
    return img


def doz():
    """Three blocks rolled on from a ladder, thrown back into the wall."""
    img = canvas()
    ms = letters("DOZ", "Bungee-Regular", 420, 0.0, 0, 0.0, 0.0, 1, 1.12)
    m = join(ms)
    side = m
    for k in range(64, 0, -2):
        lay(img, shift(fat(m, 3), k, -k // 2), (196, 58, 30) if k > 6 else INK)
        side = ImageChops.lighter(side, shift(m, k, -k // 2))
    lay(img, fat(m, 7), INK)
    lay(img, m, (250, 196, 40))
    a = np.asarray(m) > 0
    y, x = np.mgrid[0:H, 0:W]
    stripe = Image.fromarray((((x + y) // 34 % 2 == 0) & a & (y > H * 0.52)).astype(np.uint8) * 255)
    lay(img, stripe, INK)
    lay(img, ImageChops.multiply(edge_light(m, 6, 6), m), (255, 240, 190))
    return img


def chimi():
    """A brush name with its tail dragged back under it."""
    img = canvas()
    m = join(letters("Chimi", "SedgwickAveDisplay-Regular", 400, 0.0, 0, 0.0, 0.0, 1))
    m = fat(lean(m, 0.1), 7)
    tail = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(tail)
    pts = [(W * (0.86 - 0.7 * t), H * 0.8 + math.sin(t * 5.4) * 20 + 22 * t) for t in np.linspace(0, 1, 40)]
    for i, (px, py) in enumerate(pts):
        r = 17 * math.sin(math.pi * (0.12 + 0.86 * i / 39)) + 3
        d.ellipse([px - r, py - r * 0.7, px + r, py + r * 0.7], fill=255)
    m = ImageChops.lighter(m, tail)
    lay(img, shift(fat(m, 4), 15, 13), (20, 122, 128))
    lay(img, fat(m, 7), (255, 246, 226))
    lay(img, m, fade([(255, 126, 44), (238, 54, 62)]))
    return img


def peta(colour=(206, 40, 44), word="PETA", second=INK):
    """Cut from card: hard bridges, a halo of overspray, the second colour out of register."""
    img = canvas()
    m = join(letters(word, "SairaStencilOne-Regular", 380, 0.0, 0, 0.0, 0.0, 1))
    halo = np.asarray(m.filter(ImageFilter.GaussianBlur(20)), float) / 255
    dust = np.random.default_rng(6).random((H, W))
    lay(img, Image.fromarray(((dust < halo * 0.42) * 255).astype(np.uint8)), colour)
    lay(img, shift(m, -9, 8), second)
    lay(img, m, colour)
    return weather(img, 0.07, 3)


def skull(d, cx, cy, s):
    bone = (246, 238, 214)
    d.ellipse([cx - s, cy - s * 1.05, cx + s, cy + s * 0.65], fill=bone, outline=INK, width=int(s * 0.09))
    d.rounded_rectangle([cx - s * 0.55, cy + s * 0.35, cx + s * 0.55, cy + s * 1.05], s * 0.16, fill=bone, outline=INK, width=int(s * 0.09))
    d.rectangle([cx - s * 0.5, cy + s * 0.3, cx + s * 0.5, cy + s * 0.55], fill=bone)
    for k in (-1, 1):
        d.polygon([(cx + k * s * 0.14, cy - s * 0.02), (cx + k * s * 0.72, cy - s * 0.3), (cx + k * s * 0.66, cy + s * 0.26), (cx + k * s * 0.28, cy + s * 0.32)], fill=INK)
        d.ellipse([cx + k * s * 0.42 - s * 0.08, cy - s * 0.04, cx + k * s * 0.42 + s * 0.08, cy + s * 0.12], fill=(230, 44, 40))
    d.polygon([(cx, cy + s * 0.22), (cx - s * 0.12, cy + s * 0.46), (cx + s * 0.12, cy + s * 0.46)], fill=INK)
    for k in range(-2, 3):
        d.line([(cx + k * s * 0.2, cy + s * 0.62), (cx + k * s * 0.2, cy + s * 0.98)], fill=INK, width=int(s * 0.06))


def skullfuck():
    """Two decks of torn metal lettering either side of the thing itself."""
    global H
    H = 640
    img = canvas(H)
    top = join(letters("SKULL", "MetalMania-Regular", 330, 0.02, 4, 0.02, 0.04, 6))
    low = join(letters("FUCK", "MetalMania-Regular", 330, 0.02, 4, 0.02, 0.04, 7))
    top = shift(top.resize((760, 475)), 0, 0)
    low = low.resize((760, 475))
    m = Image.new("L", (W, H), 0)
    m.paste(top, (262, -72), top)
    second = Image.new("L", (W, H), 0)
    second.paste(low, (262, 212), low)
    m = lean(ImageChops.lighter(m, second), 0.06)
    for k in range(20, 0, -2):
        lay(img, shift(fat(m, 9), k, k), (128, 14, 24))
    lay(img, fat(m, 10), INK)
    lay(img, m, fade([(255, 255, 250), (206, 212, 220), (238, 74, 58), (150, 14, 28)], top=0.1, bottom=0.95))
    lay(img, ImageChops.multiply(edge_light(m, 4, 4), m), (255, 255, 255))
    drip(img, random.Random(3), m, (190, 26, 34), 7, 60, (5, 9))
    d = ImageDraw.Draw(img)
    skull(d, 196, 300, 158)
    H = 512
    return img


HANDS = {
    "hellman": ("Hellman", "PirataOne-Regular", (226, 62, 46)), "greedo": ("Greedo", "SedgwickAveDisplay-Regular", (120, 220, 90)),
    "dixon": ("DIXON", "RockSalt-Regular", (232, 236, 242)), "gooch": ("gooch", "Knewave-Regular", (255, 140, 170)),
    "gleegack": ("Gleegack", "PermanentMarker-Regular", (188, 240, 70)), "slooma": ("slooma", "SedgwickAveDisplay-Regular", (112, 150, 255)),
    "doz": ("DOZ!", "RubikSprayPaint-Regular", (250, 196, 50)), "chimi": ("chimi", "RockSalt-Regular", (255, 128, 60)),
    "peta": ("peta", "PermanentMarker-Regular", (240, 240, 232)), "skullfuck": ("SKULLFUCK", "RubikSprayPaint-Regular", (240, 70, 64)),
}


def tag(key, seed):
    """The name in one colour and one breath, on 512 x 256."""
    rng = random.Random(seed)
    word, face, colour = HANDS[key]
    w, h = 512, 256
    size = 200
    while font(face, size).getlength(word) > w - 80 or font(face, size).getbbox(word, anchor="mm")[3] > 84:
        size -= 4
    m = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(m)
    d.text((w / 2, h / 2 - 8), word, font=font(face, size), fill=255, anchor="mm", stroke_width=3 if face.startswith("Rock") else 0)
    kind = seed % 4
    base = h * 0.8
    if kind == 0:
        pts = [(60 + 390 * t, base + 12 * math.sin(t * 9)) for t in np.linspace(0, 1, 30)]
        d.line(pts, fill=255, width=9, joint="curve")
    elif kind == 1:
        d.line([(70, base), (440, base - 16)], fill=255, width=9)
        d.line([(110, base + 20), (380, base + 7)], fill=255, width=7)
    elif kind == 2:
        d.arc([30, 20, 482, 236], 20, 158, fill=255, width=9)
    m = m.rotate(rng.uniform(2, 7), Image.BICUBIC)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    lay(img, m.point(lambda v: 255 if v > 110 else 0), colour)
    dr = np.asarray(m) > 128
    d = ImageDraw.Draw(img)
    cols = np.nonzero(dr.any(0))[0].tolist()
    for _ in range(3):
        x = rng.choice(cols)
        y = int(np.nonzero(dr[:, x])[0].max())
        d.line([(x, y - 4), (x, min(h - 4, y + rng.randint(14, 46)))], fill=colour + (255,), width=4)
    return img


def save(img, name):
    # Clear pixels keep the colour beside them, so mipmaps do not draw a dark fringe.
    a = np.asarray(img).copy()
    if a[..., 3].any():
        rgb = Image.fromarray(a[..., :3])
        solid = a[..., 3] > 0
        blur = np.asarray(Image.fromarray(np.where(solid[..., None], a[..., :3], 0).astype(np.uint8)).filter(ImageFilter.BoxBlur(9)), float)
        weight = np.asarray(Image.fromarray((solid * 255).astype(np.uint8)).filter(ImageFilter.BoxBlur(9)), float)[..., None] / 255
        spread = np.where(weight > 0.004, blur / np.maximum(weight, 0.004), a[..., :3][solid].mean(0))
        a[..., :3] = np.where(solid[..., None], np.asarray(rgb), np.clip(spread, 0, 255)).astype(np.uint8)
    Image.fromarray(a).save("%s/%s.png" % (OUT, name), optimize=True)


ONLY = sys.argv[3:]
PIECES = {"hellman": hellman, "greedo": greedo, "dixon": dixon, "gooch": gooch, "gleegack": gleegack, "slooma": slooma,
          "doz": doz, "chimi": chimi, "peta": peta, "skullfuck": skullfuck}

if __name__ == "__main__":
    for n, (key, paint) in enumerate(PIECES.items()):
        if ONLY and key not in ONLY:
            continue
        big = paint()
        save(big, "piece_" + key)
        save(tag(key, n), "tag_" + key)
        if key in ("hellman", "gleegack", "doz", "dixon"):
            # The same wall ten years on.
            save(weather(dull(big, 0.55), 0.3, 11 + n), "old_" + key)
    save(peta((236, 232, 220), "DOZ", (40, 90, 150)), "stencil_doz")
    save(peta((250, 176, 40), "GOOCH", INK), "stencil_gooch")
    print("painted")
