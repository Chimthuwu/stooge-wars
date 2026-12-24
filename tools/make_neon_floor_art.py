# Neon Shores' floors and ceilings, tileable: the wave promenade, terrazzo, the aquarium's mosaic and
# a coffered ceiling. Original work.
#   python -I tools/make_neon_floor_art.py art/neon
import math, random, sys
from PIL import Image, ImageDraw, ImageFilter

OUT = sys.argv[1]
N = 512


def stones(colour_at, size, joint, wobble, seed):
    """Little square setts, each its own shade of whatever colour the pattern has there."""
    rng = random.Random(seed)
    img = Image.new("RGB", (N, N), joint)
    d = ImageDraw.Draw(img)
    for y in range(0, N, size):
        for x in range(0, N, size):
            r, g, b = colour_at((x + size / 2) / N, (y + size / 2) / N)
            k = 1 + rng.uniform(-wobble, wobble)
            d.rectangle((x + 1, y + 1, x + size - 2, y + size - 2), fill=tuple(max(0, min(255, int(c * k))) for c in (r, g, b)))
    return img


def promenade(u, v):
    wave = 0.13 * math.sin(u * math.tau)
    band = (v + wave) % 0.5
    if band < 0.17:
        return (122, 104, 116)
    if band < 0.2:
        return (214, 120, 120)
    return (232, 216, 200)


def mosaic(u, v):
    wave = 0.06 * math.sin(u * math.tau * 2) + 0.03 * math.sin(u * math.tau)
    band = (v + wave) % 0.25
    if band < 0.035:
        return (150, 214, 220)
    if band < 0.09:
        return (44, 116, 150)
    return (28, 66, 100)


def terrazzo():
    rng = random.Random(4)
    img = Image.new("RGB", (N, N), (226, 210, 198))
    d = ImageDraw.Draw(img)
    chips = [(196, 130, 122), (120, 140, 140), (246, 240, 232), (170, 146, 128), (206, 176, 120), (90, 92, 104)]
    for _ in range(1500):
        x, y, r = rng.randrange(N), rng.randrange(N), rng.uniform(1.5, 6)
        turn = rng.uniform(0, 3)
        shape = [(math.cos(turn + k * 1.35) * r * rng.uniform(0.6, 1.1), math.sin(turn + k * 1.35) * r * rng.uniform(0.5, 1)) for k in range(5)]
        colour = rng.choice(chips)
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                d.polygon([(x + ox + a, y + oy + b) for a, b in shape], fill=colour)
    for k in (0, N // 2):       # brass strips between the slabs
        d.rectangle((k, 0, k + 2, N), fill=(168, 132, 78))
        d.rectangle((0, k, N, k + 2), fill=(168, 132, 78))
    return img


def ceiling():
    img = Image.new("RGB", (N, N), (238, 228, 218))
    d = ImageDraw.Draw(img)
    half = N // 2
    for x in (0, half):
        for y in (0, half):
            for inset, shade in ((10, 150), (16, 196), (26, 214), (34, 170), (40, 226)):
                d.rectangle((x + inset, y + inset, x + half - inset, y + half - inset), fill=(shade, int(shade * 0.96), int(shade * 0.92)))
            d.line((x + 40, y + half - 40, x + half - 40, y + half - 40), fill=(250, 244, 236), width=4)
            d.line((x + half - 40, y + 40, x + half - 40, y + half - 40), fill=(250, 244, 236), width=4)
    return img.filter(ImageFilter.GaussianBlur(0.8))


stones(promenade, 16, (150, 138, 132), 0.07, 1).save(OUT + "/promenade.png")
stones(mosaic, 8, (16, 36, 56), 0.14, 2).save(OUT + "/mosaic.png")
terrazzo().save(OUT + "/terrazzo.png")
ceiling().save(OUT + "/ceiling.png")
