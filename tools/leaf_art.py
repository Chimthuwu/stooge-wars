# Draws the two leaf pictures the open world's trees are made of (dream/dress.gd): a spray on a twig, and a
# tile of leaves lying over each other. Grey, so any tree can tint them.   python tools/leaf_art.py
import math, random
from PIL import Image, ImageDraw, ImageFilter
R = random.Random(41)
N = 1536

def leaf(d, x, y, a, long, wide, v, wrap=False):
    ca, sa = math.cos(a), math.sin(a)
    def at(t, s): return (x + ca * t * long - sa * s * wide, y + sa * t * long + ca * s * wide)
    edge = [(t / 14, math.sin(math.pi * (t / 14) ** 0.8) * (1 - 0.25 * t / 14)) for t in range(15)]
    warm = R.uniform(0.86, 1.0)
    for side, shade in ((1, 1.0), (-1, 0.80)):
        pts = [at(t, side * s) for t, s in edge] + [at(1, 0), at(0, 0)]
        c = int(255 * min(1, v * shade))
        d.polygon(pts, fill=(int(c * warm), c, int(c * 0.82), 255))
        for k in range(2, 9):   # veins
            t = k / 10
            s = math.sin(math.pi * (t + 0.12) ** 0.8) * 0.8
            d.line([at(t, 0), at(t + 0.12, side * s)], fill=(int(c * 0.86), int(c * 0.88), int(c * 0.7), 255), width=2)
    c = int(255 * min(1, v * 1.18))
    d.line([at(0, 0), at(0.97, 0)], fill=(c, c, int(c * 0.8), 255), width=4)

def spray():
    im = Image.new('RGBA', (N, N), (120, 130, 95, 0)); d = ImageDraw.Draw(im)
    twigs = []
    for k in range(9):
        a = -math.pi / 2 + (k - 4) * 0.25 + R.uniform(-0.08, 0.08)
        x, y = N * 0.5, N * 0.93
        long = N * R.uniform(0.62, 0.8) * (1 - 0.07 * abs(k - 4))
        pts = []
        for i in range(22):
            pts.append((x, y, a)); a += R.uniform(-0.05, 0.05) + (k - 4) * 0.006
            x += math.cos(a) * long / 22; y += math.sin(a) * long / 22
        twigs.append(pts)
    jobs = []
    for pts in twigs:
        d.line([p[:2] for p in pts], fill=(105, 82, 58, 255), width=9)
        for i in range(4, 22):
            for side in (-1, 1):
                if R.random() < 0.1: continue
                x, y, a = pts[i]
                jobs.append((x, y, a + side * R.uniform(0.5, 1.1), N * R.uniform(0.085, 0.125), N * R.uniform(0.020, 0.029), R.uniform(0.42, 0.95)))
        jobs.append((*pts[-1], N * 0.12, N * 0.027, 0.95))
    jobs.sort(key=lambda j: j[5])
    for j in jobs: leaf(d, *j)
    return im.resize((512, 512), Image.LANCZOS)

def tile():
    im = Image.new('RGBA', (N, N), (90, 100, 70, 0)); d = ImageDraw.Draw(im)
    many = 620
    for k in range(many):
        v = 0.28 + 0.68 * k / many + R.uniform(-0.06, 0.06)
        x, y, a = R.uniform(0, N), R.uniform(0, N), R.uniform(0, math.tau)
        l, w = N * R.uniform(0.075, 0.115), N * R.uniform(0.019, 0.028)
        state = R.getstate()
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                if -200 < x + ox < N + 200 and -200 < y + oy < N + 200:
                    R.setstate(state); leaf(d, x + ox, y + oy, a, l, w, v)
    return im.resize((512, 512), Image.LANCZOS)

for name, im in (('leaf_spray', spray()), ('leaf_tile', tile())):
    im.save('art/tex/%s.png' % name)
    open('art/tex/%s.png.import' % name, 'w').write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://art/tex/%s.png"\n\n[params]\n\ncompress/mode=2\nmipmaps/generate=true\nprocess/fix_alpha_border=true\n' % name)
    print(name, sum(1 for p in im.getchannel('A').tobytes() if p > 128) / 512 / 512)
