"""Draws art/surface/decals.png, the atlas of surface/decals.gd: 4 x 4 cells of 256 px, RGBA.

Everything is drawn here from noise and shapes (original, no source images):
  0 oil stain        1 tyre skid         2 manhole cover     3 drain grate
  4 crack            5 repair patch      6 water stain       7 chewing gum
  8 poster           9 stickers         10 warning label    11 rust run
 12 soot / scorch   13 blood (Zombie)   14 alien residue   15 dirt scuffs
Run: python tools/make_surface_decals.py
"""
import math
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

S = 256
rng = np.random.default_rng(16)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art", "surface", "decals.png")


def fbm(size, scale, octaves=5, seed=0):
    r = np.random.default_rng(seed)
    out = np.zeros((size, size), np.float32)
    amp, total = 1.0, 0.0
    for o in range(octaves):
        n = max(2, int(scale * 2 ** o))
        g = r.random((n + 1, n + 1)).astype(np.float32)
        img = Image.fromarray((g * 255).astype(np.uint8)).resize((size, size), Image.BICUBIC)
        out += amp * np.asarray(img, np.float32) / 255.0
        total += amp
        amp *= 0.5
    return out / total


def radial(size, cx=0.5, cy=0.5, sx=1.0, sy=1.0):
    y, x = np.mgrid[0:size, 0:size].astype(np.float32) / size
    return np.sqrt(((x - cx) / sx) ** 2 + ((y - cy) / sy) ** 2) * 2.0


def rgba(col, alpha):
    a = np.clip(alpha, 0, 1)
    h, w = a.shape
    out = np.zeros((h, w, 4), np.float32)
    col = np.asarray(col, np.float32)
    if col.ndim == 1:
        out[..., :3] = col
    else:
        out[..., :3] = col
    out[..., 3] = a
    return out


def oil(seed):
    n = fbm(S, 3, seed=seed)
    d = radial(S, sx=0.72, sy=0.58) + (n - 0.5) * 0.9
    a = np.clip((1.0 - d) * 2.2, 0, 1) ** 1.2 * 0.85 * np.clip((1.0 - radial(S)) * 4, 0, 1)
    core = np.clip((0.55 - d) * 3, 0, 1)
    sheen = fbm(S, 6, seed=seed + 3)
    col = np.stack([0.05 + 0.05 * sheen, 0.045 + 0.03 * sheen, 0.04 + 0.06 * sheen * core], -1)
    return rgba(col, a)


def skid(seed):
    y, x = np.mgrid[0:S, 0:S].astype(np.float32) / S
    n = fbm(S, 8, seed=seed)
    a = np.zeros((S, S), np.float32)
    for c in (0.3, 0.7):
        bend = c + 0.05 * np.sin(y * 3.0 + seed)
        band = np.clip(1.0 - np.abs(x - bend) / 0.09, 0, 1)
        a = np.maximum(a, band)
    tread = 0.75 + 0.25 * np.sin(y * 180.0)
    fade = np.clip(np.minimum(y, 1 - y) * 6.0, 0, 1)
    a = a * tread * fade * (0.45 + 0.55 * n) * 0.8
    return rgba((0.03, 0.03, 0.03), a)


def manhole(seed):
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse((14, 14, S - 14, S - 14), fill=(52, 50, 47, 255))
    d.ellipse((26, 26, S - 26, S - 26), fill=(70, 67, 62, 255))
    for k in range(-5, 6):
        y0 = S // 2 + k * 18
        half = int(math.sqrt(max(0.0, (S / 2 - 34) ** 2 - (k * 18) ** 2)))
        d.rectangle((S // 2 - half, y0 - 3, S // 2 + half, y0 + 3), fill=(48, 46, 43, 255))
    d.ellipse((S // 2 - 30, S // 2 - 30, S // 2 + 30, S // 2 + 30), fill=(62, 60, 56, 255))
    d.rectangle((S // 2 - 44, S // 2 - 6, S // 2 + 44, S // 2 + 6), fill=(58, 55, 52, 255))
    a = np.asarray(img, np.float32) / 255.0
    n = fbm(S, 10, seed=seed)
    a[..., :3] *= (0.7 + 0.5 * n)[..., None]
    rust = fbm(S, 4, seed=seed + 1)
    a[..., 0] += 0.06 * rust
    a[..., 1] += 0.025 * rust
    return a


def grate(seed):
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle((30, 6, S - 30, S - 6), fill=(60, 58, 55, 255))
    for k in range(9):
        x0 = 44 + k * 20
        d.rectangle((x0, 20, x0 + 9, S - 20), fill=(8, 8, 8, 255))
    a = np.asarray(img, np.float32) / 255.0
    n = fbm(S, 9, seed=seed)
    a[..., :3] *= (0.75 + 0.45 * n)[..., None]
    return a


def crack(seed):
    img = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(img)
    r = np.random.default_rng(seed)

    base = 0.0

    def branch(x, y, ang, length, width, depth):
        for _ in range(int(length)):
            ang += r.normal(0, 0.3) - (ang - base) * 0.25
            if not (4 < x < S - 4 and 4 < y < S - 4):
                return
            nx, ny = x + math.cos(ang) * 6, y + math.sin(ang) * 6
            d.line((x, y, nx, ny), fill=255, width=max(1, int(width)))
            x, y = nx, ny
            width *= 0.985
            if depth < 3 and r.random() < 0.06:
                branch(x, y, ang + r.choice([-1, 1]) * r.uniform(0.6, 1.2), length * 0.4, width * 0.7, depth + 1)

    branch(10, S * 0.5, 0.0, 44, 5, 0)
    a = np.asarray(img.filter(ImageFilter.GaussianBlur(0.8)), np.float32) / 255.0
    return rgba((0.03, 0.028, 0.026), a * 0.9)


def patch(seed):
    n = fbm(S, 12, seed=seed)
    y, x = np.mgrid[0:S, 0:S].astype(np.float32) / S
    edge = np.minimum(np.minimum(x, 1 - x), np.minimum(y, 1 - y))
    wob = fbm(S, 5, seed=seed + 2) * 0.06
    a = np.clip((edge - 0.04 - wob) * 60, 0, 1)
    seam = np.clip(1.0 - np.abs(edge - 0.05 - wob) * 80, 0, 1)
    v = 0.13 + 0.08 * n
    col = np.stack([v, v * 0.98, v * 0.95], -1)
    col *= (1.0 - 0.6 * seam)[..., None]
    return rgba(col, np.maximum(a * 0.8, seam * 0.9))


def water(seed):
    n = fbm(S, 3, seed=seed)
    d = radial(S, sx=1.0, sy=0.75) + (n - 0.5) * 0.8
    a = np.clip((1.0 - d) * 1.5, 0, 1) * 0.5
    ring = np.clip(1.0 - np.abs(d - 0.85) * 12, 0, 1) * 0.35
    return rgba((0.16, 0.14, 0.11), np.maximum(a, ring))


def gum(seed):
    r = np.random.default_rng(seed)
    a = np.zeros((S, S), np.float32)
    for _ in range(26):
        cx, cy, rad = r.uniform(0.08, 0.92), r.uniform(0.08, 0.92), r.uniform(0.012, 0.03)
        d = radial(S, cx, cy, rad * 2, rad * 2 * r.uniform(0.7, 1.3))
        a = np.maximum(a, np.clip((1 - d) * 4, 0, 1) * r.uniform(0.5, 0.9))
    return rgba((0.12, 0.115, 0.11), a)


def poster(seed):
    r = np.random.default_rng(seed)
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for k in range(3):
        x0, y0 = 14 + k * 78 + int(r.integers(-4, 4)), 18 + int(r.integers(0, 20))
        w, h = 68, 150 + int(r.integers(0, 50))
        hue = r.random()
        base = tuple(int(c) for c in (np.array(colorsys_hsv(hue, 0.45, 0.62)) * 255))
        d.rectangle((x0, y0, x0 + w, y0 + h), fill=base + (255,))
        d.rectangle((x0 + 6, y0 + 8, x0 + w - 6, y0 + 52), fill=(232, 226, 212, 255))
        accent = tuple(int(c) for c in (np.array(colorsys_hsv((hue + 0.5) % 1, 0.7, 0.5)) * 255))
        d.ellipse((x0 + 14, y0 + 64, x0 + w - 14, y0 + 64 + w - 28), fill=accent + (255,))
        for line in range(4):
            yy = y0 + 64 + w - 20 + line * 12
            d.rectangle((x0 + 8, yy, x0 + 8 + int(r.integers(30, w - 16)), yy + 5), fill=(30, 28, 26, 255))
    a = np.asarray(img, np.float32) / 255.0
    n = fbm(S, 14, seed=seed)
    tear = fbm(S, 6, seed=seed + 5)
    a[..., 3] *= np.clip((tear - 0.25) * 6, 0, 1)
    a[..., :3] *= (0.72 + 0.35 * n)[..., None]
    a[..., :3] = a[..., :3] * 0.75 + 0.18   # faded by sun and rain
    return a


def colorsys_hsv(h, s, v):
    import colorsys
    return colorsys.hsv_to_rgb(h, s, v)


def stickers(seed):
    r = np.random.default_rng(seed)
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for _ in range(22):
        cx, cy = int(r.integers(20, S - 20)), int(r.integers(20, S - 20))
        sz = int(r.integers(10, 26))
        col = tuple(int(c * 255) for c in colorsys_hsv(r.random(), r.uniform(0.3, 0.85), r.uniform(0.5, 0.95))) + (255,)
        if r.random() < 0.5:
            d.rectangle((cx - sz, cy - sz // 2, cx + sz, cy + sz // 2), fill=col)
            d.rectangle((cx - sz + 4, cy - 3, cx + sz - 4, cy + 2), fill=(20, 20, 20, 255))
        else:
            d.ellipse((cx - sz // 1.3, cy - sz // 1.3, cx + sz // 1.3, cy + sz // 1.3), fill=col)
    a = np.asarray(img, np.float32) / 255.0
    a[..., :3] *= (0.75 + 0.3 * fbm(S, 10, seed=seed))[..., None]
    return a


def warning(seed):
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle((28, 40, S - 28, S - 40), fill=(214, 168, 30, 255))
    d.rectangle((38, 50, S - 38, S - 50), outline=(24, 22, 20, 255), width=6)
    d.polygon([(S // 2, 70), (S // 2 + 52, 160), (S // 2 - 52, 160)], fill=(24, 22, 20, 255))
    d.polygon([(S // 2, 88), (S // 2 + 36, 150), (S // 2 - 36, 150)], fill=(214, 168, 30, 255))
    d.rectangle((S // 2 - 5, 104, S // 2 + 5, 132), fill=(24, 22, 20, 255))
    d.rectangle((S // 2 - 5, 138, S // 2 + 5, 145), fill=(24, 22, 20, 255))
    for k in range(4):
        d.rectangle((60, 176 + k * 9, S - 60 - k * 22, 180 + k * 9), fill=(24, 22, 20, 255))
    a = np.asarray(img, np.float32) / 255.0
    a[..., :3] *= (0.7 + 0.4 * fbm(S, 12, seed=seed))[..., None]
    return a


def rust_run(seed):
    y, x = np.mgrid[0:S, 0:S].astype(np.float32) / S
    n = fbm(S, 6, seed=seed)
    cols = fbm(S, 16, seed=seed + 1)
    width = 0.18 + 0.1 * np.sin(y * 4.0)
    a = np.clip(1.0 - np.abs(x - 0.5 - (n - 0.5) * 0.25) / width, 0, 1)
    a *= np.clip((1.0 - y) * 1.6, 0, 1) * np.clip(y * 8.0, 0, 1)
    a *= 0.4 + 0.6 * cols
    return rgba(np.stack([0.30 + 0.1 * n, 0.13 + 0.05 * n, 0.05 + 0.02 * n], -1), a * 0.85)


def soot(seed):
    n = fbm(S, 4, seed=seed)
    d = radial(S, sx=0.75, sy=0.75) + (n - 0.5) * 0.9
    a = np.clip((1.0 - d) * 1.8, 0, 1) ** 0.8 * 0.9 * np.clip((1.0 - radial(S)) * 4, 0, 1)
    return rgba((0.02, 0.018, 0.016), a)


def blood(seed):
    r = np.random.default_rng(seed)
    n = fbm(S, 4, seed=seed)
    d = radial(S, sx=1.0, sy=0.7) + (n - 0.5) * 1.1
    a = np.clip((0.75 - d) * 3, 0, 1)
    for _ in range(18):
        cx, cy, rad = r.uniform(0.1, 0.9), r.uniform(0.1, 0.9), r.uniform(0.01, 0.04)
        a = np.maximum(a, np.clip((1 - radial(S, cx, cy, rad * 2, rad * 2)) * 3, 0, 1))
    col = np.stack([0.20 + 0.08 * n, 0.015 + 0.01 * n, 0.012 + 0.01 * n], -1)
    return rgba(col, a * 0.92)


def alien(seed):
    y, x = np.mgrid[0:S, 0:S].astype(np.float32) / S
    n = fbm(S, 5, seed=seed)
    v = 1.0 - np.abs(fbm(S, 4, seed=seed + 7) * 2 - 1)
    veins = np.clip((v - 0.82) * 9, 0, 1)
    blob = np.clip((1.0 - radial(S) - (n - 0.5) * 0.8) * 2, 0, 1)
    a = np.maximum(blob * 0.7, veins) * np.clip((1.0 - radial(S)) * 3, 0, 1)
    col = np.stack([0.10 + 0.25 * veins, 0.30 + 0.5 * veins, 0.18 + 0.25 * veins], -1) * (0.5 + 0.5 * n)[..., None]
    return rgba(col, a)


def scuffs(seed):
    r = np.random.default_rng(seed)
    a = np.zeros((S, S), np.float32)
    y, x = np.mgrid[0:S, 0:S].astype(np.float32) / S
    for _ in range(14):
        cx, cy = r.uniform(0.15, 0.85), r.uniform(0.15, 0.85)
        ang = r.uniform(0, math.pi)
        u = (x - cx) * math.cos(ang) + (y - cy) * math.sin(ang)
        v = -(x - cx) * math.sin(ang) + (y - cy) * math.cos(ang)
        a = np.maximum(a, np.clip(1 - np.sqrt((u / 0.1) ** 2 + (v / 0.025) ** 2), 0, 1) * r.uniform(0.3, 0.7))
    return rgba((0.10, 0.085, 0.07), a * fbm(S, 12, seed=seed))


CELLS = [oil, skid, manhole, grate, crack, patch, water, gum, poster, stickers, warning, rust_run, soot, blood, alien, scuffs]
atlas = np.zeros((S * 4, S * 4, 4), np.float32)
for i, fn in enumerate(CELLS):
    cell = fn(100 + i)
    # A transparent margin so mipmaps never bleed one cell into the next.
    m = np.ones((S, S), np.float32)
    m[:4, :] = m[-4:, :] = m[:, :4] = m[:, -4:] = 0
    cell[..., 3] *= m
    r, c = divmod(i, 4)
    atlas[r * S:(r + 1) * S, c * S:(c + 1) * S] = cell
Image.fromarray((np.clip(atlas, 0, 1) * 255).astype(np.uint8), "RGBA").save(OUT)
print("wrote", os.path.normpath(OUT))
