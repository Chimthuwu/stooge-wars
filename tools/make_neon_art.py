# Neon Shores' own pictures: the evening sky, the sand, and the billboards. Original work.
#   python -I tools/make_neon_art.py <fontdir> art/neon
import random, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

FONTS, OUT = sys.argv[1], sys.argv[2]


def sky():
    """Coastal dusk: indigo overhead, magenta and apricot over the sea, lit cloud bars, a low sun to the south."""
    W, H = 2048, 1024
    stops = [(0.0, (28, 30, 92)), (0.24, (58, 66, 148)), (0.37, (150, 82, 160)), (0.44, (240, 104, 140)),
             (0.5, (255, 190, 128)), (0.56, (70, 92, 130)), (1.0, (24, 40, 66))]
    column = Image.new("RGB", (1, H))
    for y in range(H):
        t = y / (H - 1)
        for (a, ca), (b, cb) in zip(stops, stops[1:]):
            if a <= t <= b:
                k = (t - a) / (b - a)
                column.putpixel((0, y), tuple(int(p + (q - p) * k) for p, q in zip(ca, cb)))
                break
    img = column.resize((W, H))
    rng = random.Random(44)
    for colour, alpha, count, low, high in [((88, 62, 138), 170, 80, 220, 440), ((255, 122, 150), 190, 90, 350, 495),
                                            ((255, 206, 150), 215, 60, 430, 505)]:
        mask = Image.new("L", (W, H), 0)
        d = ImageDraw.Draw(mask)
        for _ in range(count):
            x, y = rng.randrange(W), rng.randrange(low, high)
            w, h = rng.randrange(60, 320), rng.randrange(5, 20)
            for _k in range(6):
                dx, dy, r = rng.randrange(-w // 2, w // 2), rng.randrange(-h // 2, h // 2), rng.uniform(0.3, 0.7)
                for wrap in (-W, 0, W):
                    d.ellipse([x + dx - w * r + wrap, y + dy - h * r, x + dx + w * r + wrap, y + dy + h * r], fill=alpha)
        img.paste(colour, (0, 0), mask.filter(ImageFilter.GaussianBlur(7)))
    d = ImageDraw.Draw(img)
    stars = random.Random(5)
    for _ in range(500):
        d.point((stars.randrange(W), stars.randrange(0, 270)), fill=(210, 214, 255))
    for r, c in [(62, (255, 150, 130)), (48, (255, 190, 140)), (36, (255, 236, 196))]:
        d.ellipse([1024 - r, 482 - r, 1024 + r, 482 + r], fill=c)
    for k in range(5):
        d.rectangle([950, 494 + k * 9, 1100, 497 + k * 9], fill=(240, 110, 140))
    return img.filter(ImageFilter.GaussianBlur(1.2))


def sand():
    rng = random.Random(8)
    img = Image.new("RGB", (512, 512), (214, 184, 140))
    d = ImageDraw.Draw(img)
    for _ in range(26000):
        x, y = rng.randrange(512), rng.randrange(512)
        v = rng.randrange(-30, 30)
        d.point((x, y), fill=(214 + v, 184 + v, 140 + v))
    for _ in range(90):
        x, y, w = rng.randrange(512), rng.randrange(512), rng.randrange(20, 90)
        d.arc([x, y, x + w, y + w // 3], 200, 340, fill=(194, 164, 122), width=2)
    return img.filter(ImageFilter.SMOOTH)


def billboard(seed, top, bottom, title, sub, ink):
    W, H = 768, 384
    img = Image.new("RGB", (W, H), top)
    d = ImageDraw.Draw(img)
    for y in range(H):
        k = y / H
        d.line([(0, y), (W, y)], fill=tuple(int(a + (b - a) * k) for a, b in zip(top, bottom)))
    rng = random.Random(seed)
    cx = rng.randrange(520, 640)
    d.ellipse([cx - 130, 70, cx + 130, 330], fill=(255, 216, 130))
    for k in range(8):
        d.rectangle([cx - 140, 210 + k * 17, cx + 140, 216 + k * 17], fill=tuple(int(a + (b - a) * (210 + k * 17) / H) for a, b in zip(top, bottom)))
    for x in (cx - 150, cx + 130):
        d.line([(x, 340), (x + 24, 130)], fill=(30, 20, 54), width=14)
        for a in range(7):
            ex, ey = x + 24 + rng.randrange(-90, 90), 130 + rng.randrange(-36, 46)
            d.line([(x + 24, 130), ((x + 24 + ex) // 2, min(ey, 110)), (ex, ey)], fill=(30, 20, 54), width=9)
    big = ImageFont.truetype(FONTS + "/Bangers-Regular.ttf", 118)
    while d.textlength(title, font=big) > W - 90:
        big = ImageFont.truetype(FONTS + "/Bangers-Regular.ttf", big.size - 4)
    d.text((34, 66), title, font=big, fill=(30, 20, 54))
    d.text((28, 60), title, font=big, fill=ink)
    small = ImageFont.truetype(FONTS + "/PermanentMarker-Regular.ttf", 40)
    d.text((32, 232), sub, font=small, fill=(255, 244, 222))
    d.rectangle([8, 8, W - 9, H - 9], outline=(255, 244, 222), width=8)
    return img


BOARDS = [((255, 90, 140), (90, 40, 140), "SUNSET SODA", "drink the horizon", (255, 236, 120)),
          ((20, 150, 170), (20, 40, 100), "MANTA WORLD", "walk under the sea", (140, 255, 230)),
          ((120, 40, 160), (30, 16, 70), "CLUB UNDERTOW", "until the tide turns", (255, 110, 210)),
          ((250, 140, 80), (150, 40, 110), "HOTEL MIRAGE", "rooms with a long view", (255, 248, 210)),
          ((30, 100, 190), (16, 24, 80), "PIER FERRY", "last boat never leaves", (130, 220, 255)),
          ((240, 70, 90), (80, 20, 70), "COAST GP", "coming to the boulevard", (200, 255, 90))]

for i, spec in enumerate(BOARDS):
    billboard(i + 3, *spec).save("%s/board_%d.png" % (OUT, i))
sky().save("%s/sky.jpg" % OUT, quality=92)
sand().save("%s/sand.jpg" % OUT, quality=92)
with open("%s/CREDITS.txt" % OUT, "w") as f:
    f.write("sky.jpg, sand.jpg and board_*.png are original, painted by tools/make_neon_art.py\n"
            "(fonts: Bangers OFL, Permanent Marker Apache 2.0).\n"
            "nature/  Kenney \"Nature Kit\" (kenney.nl), CC0, via opengameart.org/content/nature-kit.\n"
            "boats/   Kenney \"Watercraft Kit\" (kenney.nl), CC0, via opengameart.org/content/watercraft-pack.\n")
print("painted")
