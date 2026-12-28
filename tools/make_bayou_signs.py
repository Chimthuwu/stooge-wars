"""Bake original sign faces. Run from the root on Windows with Pillow,
then run godot --headless --path . --script res://tools/bake_bayou_signs.gd.
Only the atlas, no font files, ships with the game.
"""
import json
import random
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

# Written legend and physical panel dimensions in metres.
BOARDS = [
    ("SOUTHERN DISCOMFORT", 7.2, 1.35),
    ("1889", 0.88, 0.25),
    ("1921", 0.88, 0.25),
    ("1954", 0.88, 0.25),
    ("1987", 0.88, 0.25),
    ("BABY", 0.88, 0.25),
    ("BLESS THIS LITTER", 3.9, 0.6),
    ("JUNIOR", 1.5, 0.5),
    ("PORKATORY", 10.4, 2.15),
    ("ABANDON HOPE\nALL WHO ENTREE", 5.2, 1.15),
    ("NURSERY\nWIPE YOUR TROTTERS", 3.5, 0.95),
    ("THE HOG GOSPEL", 7.7, 1.04),
    ("SUNDAY SERVICE . BRING A SIDE\nOR BE ONE", 7.1, 0.67),
    ("HERE LIES MAMAW\nAND MOST OF PAWPAW", 1.32, 0.5),
    ("DELIVERANCE\nBAIT . AIRBOATS . NO REFUNDS", 16.6, 2.4),
    ("THE HILLS HAVE HOGS", 12.5, 1.85),
    ("GAS . BAIT . AMMO . KIN", 9.2, 1.12),
    ("CAJUN DINER\nTODAYS SPECIAL: TOURIST", 8.6, 1.5),
    ("SWINE\nCOUNTRY", 7.7, 3.35),
    ("THE FAMILY BOX\n8 PC  .  2 SIDES\nDONT ASK", 4.54, 1.16),
    ("BISCUITS\nRED BEANS\nSLOP (LARGE)", 4.54, 1.16),
    ("KIDS EAT\nWHAT THEY\nARE GIVEN", 4.54, 1.16),
    ("WE DONT SERVE OUTSIDERS\nWE SERVE THEM", 4.9, 0.92),
    ("EMPLOYEES MUST\nWASH THE EVIDENCE", 3.1, 0.88),
    ("HE IS IN THE WALLS", 3.5, 0.45),
    ("COUSINS", 2.25, 0.64),
    ("NOW SERVING: YOU", 7.6, 1.05),
    ("ORDER HERE\nOR ELSE", 1.16, 0.6),
    ("DRIVE THRU\nDONT STOP", 2.9, 1.06),
    ("PEN 1: GOOD BOYS\nPEN 2: NEPHEWS", 3.45, 1.04),
    ("FEED\n(FORMERLY THE MANAGER)", 4.8, 1.15),
    ("BAYOU BUTCHERY", 13.2, 2.0),
    ("LAST POOPIES STANDING", 7.5, 1.18),
    ("BAIT", 3.1, 0.77),
    ("BUNKS", 3.1, 0.77),
    ("SMOKE", 3.1, 0.77),
    ("WELCOME TO\nSWINE COUNTRY\nPOP. YES", 4.35, 1.75),
    ("YOU ARE LEAVING\nSWINE COUNTRY\nNO YOU ARENT", 4.35, 1.75),
    ("ALLIGATORS\nDO NOT FEED\nTHE ALLIGATORS COUSINS", 4.35, 1.75),
    ("THE HOGFATHER\nSEES YOU", 4.35, 1.75),
    ("POOPIES", 8.56, 2.38),
    ("LOUISIANA KITCHEN", 8.56, 1.1),
]
W, H = 640, 192
OUT = Path(".godot")
FONT = Path("C:/Windows/Fonts")
atlas = Image.new("RGB", (W * 4, H * 11))
index = {}
for n, (words, width, height) in enumerate(BOARDS):
    rng = random.Random(131 + n)
    # Enamel, bone, greasy diner red, poison green and soot.
    bg, ink, trim, face = [
        ("#173e3c", "#f8e5b0", "#db7534", "RockwellNovaCond-Bold"),
        ("#d6ba82", "#531b17", "#343128", "georgiab"),
        ("#541915", "#ffdd94", "#efa836", "impact"),
        ("#293127", "#e7dba4", "#a37845", "bahnschrift"),
        ("#342323", "#f6c195", "#d65335", "GeorgiaPro-CondBlack"),
    ][n % 5]
    if 1 <= n <= 5 or n == 13:
        bg, ink, trim, face = "#2c2824", "#eacf94", "#a48654", "georgiab"
    if n in (19, 20, 21, 40, 41):
        bg, ink, trim, face = "#931b10", "#fff3bb", "#ffb830", "RockwellNova-ExtraBoldItalic"
    if n in (36, 37, 38, 39):
        bg, ink, trim, face = "#204335", "#efdfb2", "#c3ab7c", "bahnschrift"
    if n == 0:
        bg, ink, trim = "#231828", "#ffbb76", "#e15849"
    if n == 8:
        bg, ink, trim = "#d8bf94", "#881c12", "#4c3228"
    if n == 11:
        bg, ink, trim = "#2e1d21", "#ffedbe", "#c59855"
    if n == 14:
        bg, ink, trim = "#154347", "#f5e3b3", "#db6238"
    pic = Image.new("RGB", (W, H), bg)
    d = ImageDraw.Draw(pic, "RGBA")
    for j in range(1900):
        x, y = rng.randrange(W), rng.randrange(H)
        d.line((x, y, x + rng.randrange(4, 150), y + rng.randrange(-1, 2)), (12, 5, 2, rng.randrange(5, 43)))
    for inset, thick in [(9, 4), (17, 1)]:
        d.rounded_rectangle((inset, inset, W-inset, H-inset), 12, outline=trim, width=thick)

    def letter(text, box, font, colour, shade=False):
        font = ImageFont.truetype(str(FONT / (font + ".ttf")), 130)
        mask = Image.new("L", (3200, 220))
        ImageDraw.Draw(mask).text((5, 0), text, font=font, fill=255)
        x, y, w, h = box
        mask = mask.crop(mask.getbbox()).resize((w, h), Image.Resampling.LANCZOS)
        if shade:
            pic.paste("#270c0a", (x+4, y+6), mask)
            pic.paste(trim, (x+2, y+3), mask)
        pic.paste(colour, (x, y), mask)

    if n == 0:  # broken neon tubing and a tiny roadside starburst
        d.polygon([(74, 24), (80, 75), (122, 55), (93, 96), (119, 129),
                   (79, 112), (69, 165), (60, 109), (23, 131), (48, 92),
                   (25, 58), (63, 74)], fill=trim)
        d.ellipse((60, 80, 88, 108), fill=ink)
        letter("Southern", (161, 26, 338, 67), "georgiaz", ink, True)
        letter("D I S C O M F O R T", (114, 107, 488, 53), "impact", "#ff8071", True)
        d.line((125, 99, 585, 99), fill="#70c9c2", width=3)
    elif n == 8:
        for x in (66, 574):
            d.polygon([(x, 32), (x+37, 97), (x, 160), (x-37, 97)], fill=trim)
            d.line((x, 56, x, 132), bg, 7)
            d.line((x-18, 83, x+18, 83), bg, 7)
        letter(words, (108, 39, 424, 107), "GeorgiaPro-CondBlack", ink)
        for x in (141, 230, 354, 514):
            d.line((x, 32, x, 153), bg, 3)
    elif n == 11:
        for x in (65, 575):
            for a in range(0, 360, 30):
                d.arc((x-34, 39, x+34, 151), a, a+18, trim, 4)
            d.line((x, 56, x, 132), ink, 6)
            d.line((x-16, 84, x+16, 84), ink, 6)
        letter("T H E", (260, 28, 120, 28), "georgiab", trim)
        letter("Hog Gospel", (110, 61, 420, 92), "GeorgiaPro-BlackItalic", ink, True)
    elif n == 14:
        # Bass in profile, forked tail, gill, fin and eye.
        d.polygon([(29, 43), (75, 75), (109, 50), (158, 57), (192, 83), (156, 96),
                   (188, 105), (101, 124), (72, 105), (28, 134), (46, 89)], fill=ink)
        d.polygon([(83, 65), (99, 31), (134, 51)], fill=trim)
        d.ellipse((148, 68, 160, 80), fill=bg)
        d.arc((122, 58, 145, 111), 75, 275, bg, 4)
        letter("DELIVERANCE", (198, 36, 404, 80), "RockwellNova-ExtraBoldItalic", ink, True)
        d.rectangle((44, 134, 595, 166), fill=trim)
        letter("BAIT   /   AIRBOATS   /   NO REFUNDS", (71, 137, 500, 26), "impact", "#fff5ca")
    else:
        lines = words.split("\n")
        line_h = 142 // len(lines)
        for i, line in enumerate(lines):
            w = min(550, int(112 * len(line) * height / width + 205))
            letter(line, ((W-w)//2, 27 + line_h*i, w, line_h-10),
                   face if i == 0 else "impact", ink, n in (17, 31, 40))
    # Pin rust, paint chips, rain runs and moss along the bottom edge.
    for x in (25, W-25):
        for y in (25, H-25):
            d.line((x, y, x-2, y+38), (94, 30, 10, 120), 4)
            d.ellipse((x-7, y-7, x+7, y+7), fill="#582b1b")
            d.ellipse((x-4, y-5, x+4, y+3), fill="#998471")
            d.line((x-2, y-3, x+2, y+1), "#402418", 2)
    for i in range(3200):
        x, y = rng.randrange(W), rng.randrange(H)
        edge = min(x, y, W-x, H-y)
        if edge < 17 or i % 4 == 0:
            d.line((x, y, x+rng.randrange(1, 9), y+rng.randrange(-1, 3)),
                   (64, 33, 15, rng.randrange(55, 220)), rng.choice([1, 1, 2, 3]))
    for i in range(280):
        x, y = rng.randrange(W), H-int(rng.expovariate(.12))
        d.ellipse((x, y, x+6, y+7), (61, 75, 29, 113))
    for i in range(15):
        d.rectangle((i, i, W-i, H-i), outline=(10, 5, 4, 175-i*10))
    x, y = n % 4 * W, n // 4 * H
    atlas.paste(pic, (x, y))
    index[words] = [x, y, width, height]
atlas.save(OUT / "bayou_boards.png")
(OUT / "bayou_boards.json").write_text(json.dumps(index))
