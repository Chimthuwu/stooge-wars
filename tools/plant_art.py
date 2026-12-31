# Draws the pictures the open world's plants are made of (dream/dress.gd, dream/bloom.gd): one fern frond, a
# clump of grass, a spruce bough, and a flower head. Near grey-green, so a plant can tint them.   python tools/plant_art.py
import math, random
from PIL import Image, ImageDraw
R = random.Random(7)

def blade(d, x, y, a, long, wide, v, tone=(0.80, 1.0, 0.62), bend=0.0, rib=True):
    pts_l, pts_r, mid = [], [], []
    for i in range(13):
        t = i / 12
        w = wide * math.sin(math.pi * min(1, t * 0.86 + 0.14)) ** 0.8 * (1 - t ** 5)
        b = a + bend * t
        mid.append((x, y))
        pts_l.append((x - math.sin(b) * w, y + math.cos(b) * w)); pts_r.append((x + math.sin(b) * w, y - math.cos(b) * w))
        x += math.cos(b) * long / 12; y += math.sin(b) * long / 12
    for side, shade in ((pts_l, 1.0), (pts_r, 0.76)):
        c = 255 * min(1, v * shade)
        d.polygon(side + mid[::-1], fill=tuple(int(min(255, c * k)) for k in tone) + (255,))
    if rib:
        c = 255 * min(1, v * 1.2)
        d.line(mid, fill=tuple(int(min(255, c * k)) for k in tone) + (255,), width=3)

def frond():
    # Root at the bottom, tip at the top; leaflets in pairs, each cut into its own small ones.
    W, H = 1024, 3072
    im = Image.new('RGBA', (W, H), (105, 130, 80, 0)); d = ImageDraw.Draw(im)
    n = 44
    for i in range(n):
        t = i / (n - 1)
        y = H * (0.93 - 0.90 * t)
        long = W * 0.47 * math.sin(math.pi * min(1, 0.20 + t * 0.80)) ** 0.75 * (1 - 0.55 * t) * 1.18 + 16
        for s in (-1, 1):
            a = -math.pi / 2 + s * (1.28 - 0.55 * t + R.uniform(-0.05, 0.05))
            l = min(long * R.uniform(0.92, 1.05), W * 0.49)
            v = R.uniform(0.50, 0.80) + 0.12 * t
            m = max(5, int(l / 24))
            for k in range(m):
                u = (k + 0.5) / m
                bx, by = W / 2 + math.cos(a) * l * u, y + math.sin(a) * l * u - 22 * u * u
                for q in (-1, 1): blade(d, bx, by, a + q * 1.05, 40 * (1 - u * 0.72) * (1 - 0.35 * t) + 9, 11 * (1 - 0.5 * u), v * R.uniform(0.86, 1.1), rib=False)
            blade(d, W / 2, y, a, l, 6, v * 0.8, rib=False)
    d.line([(W / 2, H * 0.995), (W / 2, H * 0.03)], fill=(120, 112, 66, 255), width=13)
    return im.resize((256, 768), Image.LANCZOS)

def grass():
    N = 1536
    im = Image.new('RGBA', (N, N), (110, 125, 75, 0)); d = ImageDraw.Draw(im)
    for k in range(120):
        u = k / 119
        a = -math.pi / 2 + R.gauss(0, 0.30)
        x = N / 2 + R.gauss(0, 0.13) * N
        tone = (R.uniform(0.82, 1.05), 1.0, R.uniform(0.45, 0.66))
        blade(d, x, N * 1.0, a, N * R.uniform(0.40, 0.93), N * R.uniform(0.006, 0.012), 0.34 + 0.58 * u, tone, R.uniform(-0.6, 0.6))
    return im.resize((512, 512), Image.LANCZOS)

def bough():
    W, H = 1024, 1536
    im = Image.new('RGBA', (W, H), (90, 110, 85, 0)); d = ImageDraw.Draw(im)
    def twig(x, y, a, long, dense, v):
        steps = int(long / dense)
        for i in range(steps):
            t = i / steps
            px, py = x + math.cos(a) * long * t, y + math.sin(a) * long * t
            for s in (-1, 1):
                for j in range(2):
                    b = a + s * R.uniform(0.35, 0.95); l = R.uniform(34, 58) * (1 - 0.45 * t)
                    c = 255 * v * R.uniform(0.6, 1.1)
                    d.line([(px, py), (px + math.cos(b) * l, py + math.sin(b) * l)], fill=(int(c * 0.78), int(min(255, c)), int(c * 0.80), 255), width=5)
        d.line([(x, y), (x + math.cos(a) * long, y + math.sin(a) * long)], fill=(92, 74, 54, 255), width=7)
    for i in range(15):
        t = i / 14
        for s in (-1, 1): twig(W / 2, H * (0.95 - 0.74 * t), -math.pi / 2 + s * R.uniform(0.72, 0.95), W * 0.60 * (1 - 0.78 * t) * (0.55 + 0.45 * min(1, t * 5)), 9, R.uniform(0.45, 0.72))
    twig(W / 2, H * 0.98, -math.pi / 2, H * 0.93, 9, 0.75)
    return im.resize((512, 768), Image.LANCZOS)

def flower():
    N = 1024
    im = Image.new('RGBA', (N, N), (200, 200, 200, 0)); d = ImageDraw.Draw(im)
    for ring, (many, long, v) in enumerate(((9, 0.47, 0.66), (8, 0.36, 0.82), (6, 0.24, 0.97))):
        for k in range(many):
            a = math.tau * k / many + ring * 0.35 + R.uniform(-0.07, 0.07)
            blade(d, N / 2, N / 2, a, N * long * R.uniform(0.93, 1.03), N * 0.095 * (1 - 0.12 * ring), v * R.uniform(0.93, 1.05), (1.0, 0.97, 0.98), R.uniform(-0.15, 0.15))
    for k in range(150):
        r, a = N * 0.055 * math.sqrt(R.random()), R.uniform(0, math.tau)
        x, y = N / 2 + r * math.cos(a), N / 2 + r * math.sin(a); c = R.uniform(0.6, 1)
        d.ellipse([x - 7, y - 7, x + 7, y + 7], fill=(int(240 * c), int(180 * c), int(60 * c), 255))
    return im.resize((256, 256), Image.LANCZOS)

for name, im in (('frond', frond()), ('grass_clump', grass()), ('bough', bough()), ('flower', flower())):
    im.save('art/tex/%s.png' % name)
    open('art/tex/%s.png.import' % name, 'w').write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://art/tex/%s.png"\n\n[params]\n\ncompress/mode=2\nmipmaps/generate=true\nprocess/fix_alpha_border=true\n' % name)
