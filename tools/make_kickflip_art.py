"""Paints Kickflip District's murals, posters and stickers into art/kickflip/ (all original).

python -I tools/make_kickflip_art.py <folder with the OFL fonts> art/kickflip
"""
import math
import random
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

FONTS, OUT = sys.argv[1], sys.argv[2]
INK = (24, 20, 34)
PALETTES = [
    [(255, 72, 110), (255, 190, 60), (35, 30, 70)],
    [(40, 205, 190), (200, 240, 80), (30, 25, 60)],
    [(150, 90, 230), (255, 110, 190), (20, 20, 45)],
    [(255, 140, 40), (255, 235, 120), (60, 25, 45)],
    [(70, 150, 255), (110, 240, 220), (25, 20, 55)],
    [(235, 60, 55), (250, 240, 220), (30, 30, 35)],
]


def font(name, size):
    return ImageFont.truetype("%s/%s.ttf" % (FONTS, name), size)


def fitted(text, name, width, height):
    size = height
    while size > 12:
        f = font(name, size)
        box = f.getbbox(text)
        if box[2] - box[0] <= width:
            return f
        size -= 4
    return font(name, size)


def vertical(size, top, bottom):
    grad = Image.new("RGB", (1, 64))
    for y in range(64):
        t = y / 63
        grad.putpixel((0, y), tuple(int(a + (b - a) * t) for a, b in zip(top, bottom)))
    return grad.resize(size)


def eye(draw, cx, cy, w, iris):
    pts = [(cx - w, cy)]
    for i in range(1, 16):
        t = i / 16
        pts.append((cx - w + 2 * w * t, cy - math.sin(math.pi * t) * w * 0.55))
    pts.append((cx + w, cy))
    for i in range(15, 0, -1):
        t = i / 16
        pts.append((cx - w + 2 * w * t, cy + math.sin(math.pi * t) * w * 0.55))
    draw.polygon(pts, fill=(250, 246, 230), outline=INK, width=max(3, int(w * 0.07)))
    r = w * 0.4
    draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=iris, outline=INK, width=max(2, int(w * 0.04)))
    draw.ellipse([cx - r * 0.35, cy - r * 0.75, cx + r * 0.35, cy + r * 0.75], fill=INK)
    draw.ellipse([cx - r * 0.55, cy - r * 0.6, cx - r * 0.15, cy - r * 0.2], fill=(255, 255, 255))


def speckle(img, rng, colour, count, spread, centre):
    d = ImageDraw.Draw(img)
    for _ in range(count):
        x = rng.gauss(centre[0], spread)
        y = rng.gauss(centre[1], spread * 0.6)
        r = rng.random() ** 3 * 7 + 1
        d.ellipse([x - r, y - r, x + r, y + r], fill=colour)


def drips(draw, rng, mask, colour, count):
    w, h = mask.size
    px = mask.load()
    done = 0
    for _ in range(count * 8):
        x = rng.randrange(20, w - 20)
        for y in range(h - 2, 0, -1):
            if px[x, y] > 128:
                length = rng.randrange(20, 90)
                wide = rng.randrange(4, 10)
                draw.rounded_rectangle([x - wide / 2, y - 6, x + wide / 2, y + length], wide / 2, fill=colour)
                draw.ellipse([x - wide, y + length - wide, x + wide, y + length + wide], fill=colour)
                done += 1
                break
        if done >= count:
            break


def piece(word, tag, palette, seed, with_eye):
    """A wildstyle wall: clouds behind, chunky outlined letters with a 3D drop, sparks and a tag."""
    rng = random.Random(seed)
    W, H = 1024, 512
    fill, second, back = palette
    img = Image.new("RGBA", (W, H), back + (255,))
    d = ImageDraw.Draw(img)
    for _ in range(46):
        x, y = rng.randrange(-60, W + 60), rng.randrange(-40, H + 40)
        r = rng.randrange(30, 120)
        c = rng.choice([fill, second, back, back])
        c = tuple(int(v * rng.uniform(0.35, 0.65)) for v in c)
        d.ellipse([x - r, y - r, x + r, y + r], fill=c + (255,))
    for _ in range(14):
        a = rng.uniform(0, math.tau)
        d.polygon([(W / 2, H / 2), (W / 2 + math.cos(a) * 700, H / 2 + math.sin(a) * 700),
                   (W / 2 + math.cos(a + 0.07) * 700, H / 2 + math.sin(a + 0.07) * 700)], fill=second + (40,))
    f = fitted(word, "Bangers-Regular", W - (330 if with_eye else 120), 330)
    widths = [f.getlength(ch) for ch in word]
    total = sum(widths) + 4 * (len(word) - 1)
    x = (W - total) / 2 - (100 if with_eye else 0)
    letters = Image.new("L", (W, H), 0)
    for i, ch in enumerate(word):
        layer = Image.new("L", (int(widths[i]) + 120, H), 0)
        ImageDraw.Draw(layer).text((60, H / 2), ch, font=f, fill=255, anchor="lm")
        layer = layer.rotate(rng.uniform(-9, 9), resample=Image.BICUBIC, center=(60 + widths[i] / 2, H / 2))
        letters.paste(255, (int(x) - 60, int(rng.uniform(-22, 18))), layer)
        x += widths[i] + 4
    for off in range(26, 0, -2):
        d.bitmap((off, off), letters.filter(ImageFilter.MaxFilter(9)), fill=INK + (255,))
    d.bitmap((0, 0), letters.filter(ImageFilter.MaxFilter(21)), fill=(255, 250, 240, 255))
    d.bitmap((0, 0), letters.filter(ImageFilter.MaxFilter(11)), fill=INK + (255,))
    body = vertical((W, H), second, fill)
    bd = ImageDraw.Draw(body)
    for i in range(-H, W, 46):
        bd.line([(i, H), (i + H, 0)], fill=tuple(min(255, v + 45) for v in fill), width=9)
    for _ in range(26):
        bx, by, r = rng.randrange(W), rng.randrange(H), rng.randrange(8, 26)
        bd.ellipse([bx - r, by - r, bx + r, by + r], outline=(255, 255, 255), width=4)
    img.paste(body, (0, 0), letters)
    shine = ImageChops.subtract(letters, ImageChops.offset(letters, 9, 9))
    img.paste((255, 255, 255), (0, 0), shine)
    d = ImageDraw.Draw(img)
    drips(d, rng, letters, fill, 7)
    if with_eye:
        eye(d, W - 150, H * 0.42, 120, second)
    for _ in range(9):
        sx, sy, r = rng.randrange(40, W - 40), rng.randrange(30, H - 30), rng.randrange(10, 30)
        d.polygon([(sx - r, sy), (sx - r / 6, sy - r / 6), (sx, sy - r), (sx + r / 6, sy - r / 6), (sx + r, sy),
                   (sx + r / 6, sy + r / 6), (sx, sy + r), (sx - r / 6, sy + r / 6)], fill=(255, 255, 255))
    d.text((W - 40, H - 30), tag, font=font("PermanentMarker-Regular", 46), fill=(255, 255, 255), anchor="rs",
           stroke_width=3, stroke_fill=INK)
    speckle(img, rng, fill + (255,), 220, 150, (rng.randrange(150, W - 150), H - 90))
    return img.convert("RGB")


def throwup(word, palette, seed, spray="RubikSprayPaint-Regular"):
    """A quick tag on a clear ground, for bare concrete."""
    rng = random.Random(seed)
    W, H = 512, 256
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    f = fitted(word, spray, W - 60, 170)
    d.text((W / 2, H / 2 - 10), word, font=f, fill=palette[0] + (255,), anchor="mm", stroke_width=9, stroke_fill=INK + (255,))
    d.text((W / 2 - 4, H / 2 - 14), word, font=f, fill=palette[1] + (255,), anchor="mm")
    y = H - 46
    pts = [(40 + i * 54, y + rng.uniform(-14, 14)) for i in range(9)]
    d.line(pts, fill=palette[0] + (255,), width=11, joint="curve")
    d.polygon([(pts[-1][0] + 26, pts[-1][1]), (pts[-1][0] - 6, pts[-1][1] - 20), (pts[-1][0] - 6, pts[-1][1] + 20)], fill=palette[0] + (255,))
    return img


def poster(title, sub, when, palette, seed):
    rng = random.Random(seed)
    W, H = 384, 512
    fill, second, back = palette
    img = Image.new("RGB", (W, H), second if seed % 2 else back)
    d = ImageDraw.Draw(img)
    ink = back if seed % 2 else second
    kind = seed % 3
    if kind == 0:
        for r in range(260, 20, -34):
            d.ellipse([W / 2 - r, 230 - r, W / 2 + r, 230 + r], outline=fill, width=16)
    elif kind == 1:
        eye(d, W / 2, 235, 150, fill)
    else:
        for i in range(12):
            d.rectangle([i * 34, 130 + rng.randrange(0, 190), i * 34 + 24, 340], fill=fill)
    d.rectangle([0, 0, W, 118], fill=ink)
    d.text((W / 2, 60), title, font=fitted(title, "Bangers-Regular", W - 30, 96), fill=second if seed % 2 else back, anchor="mm")
    d.rectangle([0, 350, W, H], fill=fill)
    d.text((W / 2, 400), sub, font=fitted(sub, "PermanentMarker-Regular", W - 36, 52), fill=back, anchor="mm")
    d.text((W / 2, 465), when, font=fitted(when, "Bangers-Regular", W - 36, 40), fill=(250, 246, 235), anchor="mm")
    d.rectangle([3, 3, W - 4, H - 4], outline=(250, 246, 235), width=6)
    for _ in range(900):
        x, y = rng.randrange(W), rng.randrange(H)
        d.point((x, y), fill=(230, 225, 215))
    return img


def stickers(seed):
    rng = random.Random(seed)
    W, H = 512, 256
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    words = ["NYUK", "SKATE OR EAT", "POKE!", "WOOB", "LOCALS", "3 STOOGES LEFT", "GRIP", "OI!", "SLAB", "NO PARKING"]
    for i in range(16):
        pal = rng.choice(PALETTES)
        tile = Image.new("RGBA", (130, 74), (0, 0, 0, 0))
        d = ImageDraw.Draw(tile)
        shape = rng.randrange(3)
        if shape == 0:
            d.rounded_rectangle([4, 8, 126, 66], 12, fill=pal[0], outline=(250, 250, 250), width=5)
        elif shape == 1:
            d.ellipse([10, 3, 120, 71], fill=pal[1], outline=INK, width=5)
        else:
            d.polygon([(8, 14), (122, 4), (116, 62), (14, 70)], fill=pal[2], outline=(250, 250, 250))
        word = rng.choice(words)
        d.text((65, 37), word, font=fitted(word, "Bangers-Regular", 98, 34), fill=(255, 255, 255), anchor="mm",
               stroke_width=2, stroke_fill=INK)
        tile = tile.rotate(rng.uniform(-24, 24), expand=True, resample=Image.BICUBIC)
        img.alpha_composite(tile, (rng.randrange(0, W - tile.width), rng.randrange(0, max(1, H - tile.height))))
    return img


def sky():
    """A sunset all round: blue overhead, rose and gold to the horizon, long lit cloud bars."""
    W, H = 2048, 1024
    stops = [(0.0, (42, 74, 150)), (0.26, (92, 122, 196)), (0.38, (190, 142, 190)), (0.45, (250, 160, 130)),
             (0.5, (255, 206, 130)), (0.56, (150, 100, 110)), (1.0, (60, 46, 66))]
    column = Image.new("RGB", (1, H))
    for y in range(H):
        t = y / (H - 1)
        for (a, ca), (b, cb) in zip(stops, stops[1:]):
            if a <= t <= b:
                k = (t - a) / (b - a)
                column.putpixel((0, y), tuple(int(p + (q - p) * k) for p, q in zip(ca, cb)))
                break
    img = column.resize((W, H))
    rng = random.Random(17)
    for layer, (colour, count, low, high) in enumerate([((120, 92, 150), 70, 230, 440), ((255, 150, 130), 90, 340, 490),
                                                       ((255, 222, 160), 60, 420, 505)]):
        mask = Image.new("L", (W, H), 0)
        d = ImageDraw.Draw(mask)
        for _ in range(count):
            x, y = rng.randrange(W), rng.randrange(low, high)
            w, h = rng.randrange(60, 300), rng.randrange(5, 22)
            for k in range(6):
                dx, dy, r = rng.randrange(-w // 2, w // 2), rng.randrange(-h // 2, h // 2), rng.uniform(0.3, 0.7)
                for wrap in (-W, 0, W):
                    d.ellipse([x + dx - w * r + wrap, y + dy - h * r, x + dx + w * r + wrap, y + dy + h * r], fill=150 + layer * 30)
        img.paste(colour, (0, 0), mask.filter(ImageFilter.GaussianBlur(7)))
    d = ImageDraw.Draw(img)
    for r, c in [(70, (255, 196, 140)), (50, (255, 222, 160)), (36, (255, 246, 214))]:
        d.ellipse([430 - r, 468 - r, 430 + r, 468 + r], fill=c)
    return img.filter(ImageFilter.GaussianBlur(1.5))


PIECES = [("KICKFLIP", "est. whenever", 0, False), ("SHRED", "by the pool crew", 1, True), ("NYUK", "moe was here", 3, False),
          ("GRIND", "outfall boys", 2, True), ("DEEP END", "no lifeguard", 4, False), ("BAIL", "get up again", 5, True),
          ("STOOGE", "wars w/ love", 1, False), ("LOUD", "B-side club", 2, False)]
THROWS = ["SNOUT", "VOLT", "KRUMB", "ZAP!", "OOF", "DRIFT"]
POSTERS = [("SLAB JAM", "bring your own board", "SATURDAY NOON"), ("THE BAILS", "live in the basin", "DOORS 9PM"),
           ("WAX ATTACK", "record fair", "SUN 11-6"), ("NIGHT LAPS", "illegal. obviously.", "CANAL 1AM"),
           ("GRIP CO.", "decks trucks wheels", "THE STRIP"), ("NOODLES", "after the session", "OPEN LATE")]

for i, (word, tag, pal, has_eye) in enumerate(PIECES):
    piece(word, tag, PALETTES[pal], 40 + i, has_eye).save("%s/mural_%d.png" % (OUT, i), optimize=True)
for i, word in enumerate(THROWS):
    throwup(word, PALETTES[i % len(PALETTES)], 70 + i,
            "RubikWetPaint-Regular" if i % 2 else "RubikSprayPaint-Regular").save("%s/tag_%d.png" % (OUT, i), optimize=True)
for i, (a, b, c) in enumerate(POSTERS):
    poster(a, b, c, PALETTES[(i * 2 + 1) % len(PALETTES)], i).save("%s/poster_%d.png" % (OUT, i), optimize=True)
for i in range(3):
    stickers(90 + i).save("%s/stickers_%d.png" % (OUT, i), optimize=True)
sky().save("%s/sky.jpg" % OUT, quality=92)
print("painted")
