"""The decals of the Zombie Apocalypse, drawn here (original work).   python tools/make_zombie_art.py
   hand.png hands dragged down a wall | drip.png blood run down a wall | smear.png a body dragged
   sigil.png the ritual circle | scrawl.png tally marks and circles | wounds.png tiling gore for bodies"""
import os, math, random
from PIL import Image, ImageDraw, ImageFilter
import numpy as np
OUT = os.path.join(os.path.dirname(__file__), "..", "zombie", "art")
random.seed(66); N = np.random.default_rng(66)

def field(size, cells):
    g = Image.fromarray((N.random((cells, cells)) * 255).astype("uint8")).resize((size, size), Image.BICUBIC)
    return np.asarray(g, float) / 255
def fbm(size):
    return sum(field(size, c) * w for c, w in ((5, .4), (11, .28), (27, .18), (70, .14)))
def stamp(mask, name, dark=(60, 3, 4), light=(120, 8, 8), cut=0.0, wear=0.55):
    a = np.asarray(mask.filter(ImageFilter.GaussianBlur(1.1)), float) / 255; s = a.shape[0]
    f = fbm(s); a = np.clip(a * 1.35 - wear * (f < 0.42) * 0.55 - cut, 0, 1)
    c = np.stack([dark[i] + (light[i] - dark[i]) * f for i in range(3)] + [a * 255], -1)
    Image.fromarray(c.clip(0, 255).astype("uint8"), "RGBA").save(os.path.join(OUT, name))
def new(s=512): 
    im = Image.new("L", (s, s), 0); return im, ImageDraw.Draw(im)
def blob(d, x, y, r, v=255): d.ellipse((x - r, y - r, x + r, y + r), fill=v)

# Blood thrown at a wall: one ragged burst (a warped field, never a ring of circles), a spray of drops
# drawn out along the way they flew, and runs that start inside the burst and end in a bead.
def burst(name, seed, lean, runs, s=512):
    R = random.Random(seed); G = np.random.default_rng(seed)
    f = lambda c: np.asarray(Image.fromarray((G.random((c, c)) * 255).astype("uint8")).resize((s, s), Image.BICUBIC), float) / 255 - .5
    y, x = np.mgrid[0:s, 0:s].astype(float); cx, cy = s * .5, s * .27
    wx = x + f(6) * 90 + f(17) * 46 + f(48) * 16; wy = y + f(6) * 70 + f(17) * 40 + f(48) * 16
    dx, dy = wx - cx, wy - cy; a = np.arctan2(dy, dx)
    spike = sum(np.cos(a * k + R.uniform(0, 6.28)) * w for k, w in ((5, .10), (9, .10), (17, .09), (31, .07)))
    d = np.hypot((dx - dy * lean) / 1.25, dy) / (s * .135) - spike * 1.5
    im = Image.fromarray((np.clip((1.05 - d) * 5, 0, 1) * 255).astype("uint8"), "L"); q = ImageDraw.Draw(im)
    for _ in range(150):
        an = R.uniform(0, 6.283); r = s * (.12 + abs(R.gauss(0, .13))); px, py = cx + math.cos(an) * r * 1.35, cy + math.sin(an) * r * .95
        if not (12 < px < s - 12 and 12 < py < s - 12): continue
        w = max(.8, R.uniform(.8, 4.4) * (1.2 - r / (s * .5))); L = w * R.uniform(1, 4)
        for k in range(8): u = k / 7; blob(q, px + math.cos(an) * L * u, py + math.sin(an) * L * u, w * (1 - .7 * u))
    for _ in range(runs):
        px = cx + R.gauss(0, s * .085); py = cy + R.uniform(0, s * .06); end = min(s - 14, py + s * (.12 + abs(R.gauss(0, .24)))); w = R.uniform(1.3, 4.2)
        while py < end:
            blob(q, px, py, w * (.75 + .25 * math.sin(py * .05))); py += 1.0; px += R.gauss(0, .16)
        for k in range(8): blob(q, px, py + k * w * .3, w * (1.45 - abs(k - 3) * .14))
    global N; keep = N; N = np.random.default_rng(seed + 1); stamp(im, name, (52, 2, 3), (104, 6, 6), wear=.22); N = keep

def hand(d, x, y, s, tilt, drag):
    c, q = math.cos(tilt), math.sin(tilt)
    P = lambda a, b: (x + (a * c - b * q) * s, y + (a * q + b * c) * s)
    for a, b, r in ((0, 0, 26), (-12, 8, 20), (12, 8, 20), (0, 18, 20)): px, py = P(a, b); blob(d, px, py, r * s)
    for a, L in ((-24, 48), (-9, 58), (7, 56), (21, 46)):
        for k in range(12):
            u = k / 11; px, py = P(a * (1 + .25 * u), -16 - L * u); blob(d, px, py, (8.5 - 2 * u) * s)
    for k in range(10):
        u = k / 9; px, py = P(26 + 24 * u, 6 - 20 * u); blob(d, px, py, (9 - 2 * u) * s)
    if drag:
        for a in (-24, -8, 8, 22):
            px, py = P(a, 10)
            for k in range(60):
                u = k / 59; blob(d, px + math.sin(u * 4 + a) * 3, py + u * drag, 7 * s * (1 - .6 * u), int(230 * (1 - u) ** .7))

def main():
    os.makedirs(OUT, exist_ok=True)
    im, d = new(); hand(d, 160, 150, 1.05, -.2, 260); hand(d, 350, 200, 1.0, .25, 230); stamp(im, "hand.png")
    im, d = new()
    for _ in range(26): blob(d, 256 + random.gauss(0, 95), 60 + random.gauss(0, 22), random.uniform(10, 42))
    for _ in range(17):
        x = 256 + random.gauss(0, 95); L = random.uniform(120, 420); w = random.uniform(3, 9)
        for k in range(int(L)):
            blob(d, x + math.sin(k * .02 + x) * 3, 60 + k, w * (1 - .55 * k / L))
        blob(d, x, 60 + L, w * .95)
    stamp(im, "drip.png", wear=.3)
    im, d = new()
    for _ in range(46):
        x = 256 + random.gauss(0, 62); w = random.uniform(3, 15); y0 = random.uniform(0, 80); y1 = random.uniform(380, 512)
        d.line([(x + math.sin(y * .012) * 26, y) for y in np.linspace(y0, y1, 24)], fill=random.randint(120, 255), width=int(w))
    stamp(im, "smear.png", wear=.9)
    # The ritual ground: rings, the five-pointed star, marks that belong to no alphabet, an eye.
    s = 1024; im, d = new(s); c = s / 2
    ring = lambda r, w: d.ellipse((c - r, c - r, c + r, c + r), outline=255, width=w)
    ring(488, 13); ring(400, 9); ring(130, 8)
    pts = [(c + 400 * math.sin(2 * math.pi * k / 5), c - 400 * math.cos(2 * math.pi * k / 5)) for k in range(5)]
    for k in range(5): d.line([pts[k], pts[(k + 2) % 5]], fill=255, width=14)
    for k in range(20):
        a = 2 * math.pi * k / 20; r = 444; x, y = c + r * math.sin(a), c - r * math.cos(a)
        q = [(x + random.uniform(-26, 26), y + random.uniform(-26, 26)) for _ in range(random.randint(3, 5))]
        d.line(q, fill=255, width=7)
        if k % 3 == 0: d.ellipse((x - 12, y - 12, x + 12, y + 12), outline=255, width=5)
    d.ellipse((c - 104, c - 52, c + 104, c + 52), outline=255, width=9); blob(d, c, c, 34); blob(d, c, c, 15, 0)
    for _ in range(70): a = random.uniform(0, 6.28); r = random.uniform(60, 500); blob(d, c + r * math.cos(a), c + r * math.sin(a), random.uniform(2, 9))
    stamp(im, "sigil.png", (70, 2, 2), (140, 8, 5), wear=.45)
    im, d = new()
    for row in range(5):
        for g in range(5):
            x, y = 40 + g * 92 + random.uniform(-6, 6), 40 + row * 92
            for k in range(4): d.line([(x + k * 15, y + random.uniform(-5, 5)), (x + k * 15 + random.uniform(-6, 6), y + 62)], fill=255, width=6)
            if row * 5 + g < 22: d.line([(x - 8, y + 50), (x + 56, y + 10)], fill=255, width=6)
    stamp(im, "scrawl.png", (26, 22, 20), (70, 20, 16), wear=.6)
    # wet gore that lies over a zombie's own texture; alpha is a height the game cuts at a level
    f = fbm(512); g = fbm(512)
    a = (f - f.min()) / (f.max() - f.min())
    rgb = np.stack([48 + 92 * g, 2 + 9 * g, 4 + 8 * g, a * 255], -1)
    Image.fromarray(rgb.clip(0, 255).astype("uint8"), "RGBA").save(os.path.join(OUT, "wounds.png"))
if __name__ == "__main__":
    main()
    burst("drip.png", 21, .15, 13); burst("spray.png", 34, .9, 5)
