"""Pack Redline City's free ground with lots: buildings along the roads, then everything behind and
between them, so no bare ground is left. Writes vault/redline_lots.gd.
  1. godot_console --headless --path . --script res://tools/redline_grid.gd -- <grid.json>
  2. python tools/make_redline_lots.py <grid.json> [picture.png]
Cells are 4 m. A lot is [x0, x1, z0, z1, yaw, kind, quarter]; yaw turns its front (+Z) to the road."""
import json, math, random, sys
G = json.load(open(sys.argv[1]))
C, X0, Z0 = 4, -520, -380
NX, NZ = len(G[0]), len(G)
# Kept for the hand-built places (vault/redline_venues.gd).
RES = [(-10, 40, 78, 122), (178, 288, -112, 70), (180, 288, 128, 260), (-206, -94, 214, 288), (-60, 78, 214, 288),
       (-428, -336, 30, 196), (-300, -60, -350, -292), (336, 426, -292, -70),
       (-460, -420, 4, 176)]
free = [[False] * NX for _ in range(NZ)]
near = [[False] * NX for _ in range(NZ)]
for j in range(NZ):
    for i in range(NX):
        x, z = X0 + (i + .5) * C, Z0 + (j + .5) * C
        ok = G[j][i] >= 5.2 and X0 + 4 < x < -X0 - 4 and Z0 + 4 < z < 372
        ok = ok and not any(a < x < b and c < z < d for a, b, c, d in RES)
        free[j][i] = ok
R = random.Random(77)
lots = []
def fits(i, j, w, h):
    return i >= 0 and j >= 0 and i + w <= NX and j + h <= NZ and all(free[b][a] for b in range(j, j + h) for a in range(i, i + w))
def take(i, j, w, h, gap):
    for b in range(max(0, j - gap), min(NZ, j + h + gap)):
        for a in range(max(0, i - gap), min(NX, i + w + gap)):
            free[b][a] = False
def road(i, j, w, h):
    """How near each side is to a road: (clearance, yaw)."""
    best = (99, 0)
    for yaw, cells in ((0, [(a, j + h) for a in range(i, i + w)]), (180, [(a, j - 1) for a in range(i, i + w)]),
                       (90, [(i + w, b) for b in range(j, j + h)]), (270, [(i - 1, b) for b in range(j, j + h)])):
        v = [G[b][a] for a, b in cells if 0 <= a < NX and 0 <= b < NZ]
        if v:
            best = min(best, (sum(v) / len(v), yaw))
    return best
def quarter(x, z):
    if z > 300: return "south"
    if x < -326: return "west"
    if z < -245: return "north"
    if x > 326: return "east"
    return "core"
# ---- buildings along the streets
spots = []
for w, h in [(8, 6), (6, 6), (6, 5), (5, 5), (5, 4), (4, 4), (4, 3)]:
    for a, b in {(w, h), (h, w)}:
        for j in range(NZ):
            for i in range(NX):
                if free[j][i] and fits(i, j, a, b):
                    c, yaw = road(i, j, a, b)
                    if c < 7.2:
                        face = a if yaw in (0, 180) else b
                        if face >= min(a, b) and (a == b or face == max(a, b)):
                            spots.append((-(w * h), R.random(), i, j, a, b, yaw))
spots.sort()
MIX = {"south": [("shops", 34), ("capsule", 12), ("tower", 12), ("motel", 8), ("office", 10), ("brick", 10), ("market", 4), ("fuel", 4), ("cars", 6)],
       "west": [("shed", 30), ("open", 22), ("yard", 16), ("brick", 10), ("office", 8), ("drift", 5), ("cars", 9)],
       "north": [("brick", 24), ("shed", 16), ("shops", 16), ("office", 16), ("tower", 12), ("open", 8), ("cars", 8)],
       "east": [("office", 22), ("shed", 20), ("shops", 14), ("tower", 12), ("open", 12), ("yard", 10), ("cars", 10)],
       "core": [("shops", 32), ("brick", 16), ("capsule", 13), ("tower", 13), ("office", 8), ("open", 6), ("market", 5), ("park", 7)]}
def pick(q, w, h, x, z):
    near_ = [l for l in lots if math.hypot((l[0] + l[1]) / 2 - x, (l[2] + l[3]) / 2 - z) < 62]
    bag = []
    for k, n in MIX[q]:
        if k in ("fuel", "drift", "market", "motel") and (max(w, h) < 24 or any(l[5] == k for l in lots if math.hypot((l[0] + l[1]) / 2 - x, (l[2] + l[3]) / 2 - z) < 240)): continue
        if k == "tower" and min(w, h) < 20: continue
        if k in ("open", "yard") and min(w, h) < 16: continue
        n = n / (1 + 2.2 * sum(l[5] == k for l in near_))
        bag.append((k, n))
    t = R.random() * sum(n for _, n in bag)
    for k, n in bag:
        t -= n
        if t <= 0: return k
    return bag[0][0]
def add(i, j, a, b, yaw, kind=None):
    x0, x1, z0, z1 = X0 + i * C, X0 + (i + a) * C, Z0 + j * C, Z0 + (j + b) * C
    q = quarter((x0 + x1) / 2, (z0 + z1) / 2)
    lots.append([x0, x1, z0, z1, yaw, kind or pick(q, x1 - x0, z1 - z0, (x0 + x1) / 2, (z0 + z1) / 2), q])
for _, _, i, j, a, b, yaw in spots:
    if fits(i, j, a, b):
        add(i, j, a, b, yaw)
        take(i, j, a, b, 1)
# ---- the land behind: give back the alleys, then the largest squares first
for j in range(NZ):
    for i in range(NX):
        x, z = X0 + (i + .5) * C, Z0 + (j + .5) * C
        free[j][i] = G[j][i] >= 5.2 and X0 + 2 < x < -X0 - 2 and Z0 + 2 < z < 374 and not any(a < x < b and c < z < d for a, b, c, d in RES) \
            and not any(l[0] < x < l[1] and l[2] < z < l[3] for l in lots)
front = len(lots)
for lim in (10, 8, 7, 6, 5, 4, 3):
    for a in range(12, 2, -1):
        for b in range(12, 2, -1):
            if min(a, b) != lim and not (lim == 10 and min(a, b) >= 10): continue
            for j in range(NZ):
                for i in range(NX):
                    if free[j][i] and fits(i, j, a, b):
                        q = quarter(X0 + (i + a / 2) * C, Z0 + (j + b / 2) * C)
                        big = min(a, b) >= 6
                        pool = {"west": ["yard", "yard", "cars", "tanks", "drift"], "north": ["cars", "yard", "court", "allot"], "east": ["cars", "yard", "tanks", "court"],
                                "south": ["cars", "park", "court"], "core": ["park", "cars", "court", "market", "plaza", "cars"]}[q]
                        if not big: pool = ["alley", "alley", "allot", "cars"] if min(a, b) >= 4 else ["alley"]
                        here = [l[5] for l in lots if math.hypot((l[0] + l[1]) / 2 - (X0 + (i + a / 2) * C), (l[2] + l[3]) / 2 - (Z0 + (j + b / 2) * C)) < 75]
                        kind = min(pool, key=lambda k: here.count(k) + R.random() * .9)
                        c, yaw = road(i, j, a, b)
                        add(i, j, a, b, yaw, kind)
                        take(i, j, a, b, 0)
from collections import Counter
print(front, "on the street,", len(lots) - front, "behind;", Counter(l[5] for l in lots), "cells left", sum(map(sum, free)))
with open("vault/redline_lots.gd", "w", newline="\n") as f:
    f.write("extends RefCounted\n# Written by tools/make_redline_lots.py from the roads in redline_plan.gd; run it again if a road moves.\n# x0, x1, z0, z1, which way the front faces (degrees), what stands there, which quarter.\nconst LOTS := [\n")
    for l in lots:
        f.write("\t[%d, %d, %d, %d, %d, \"%s\", \"%s\"],\n" % tuple(l))
    f.write("]\n")
if len(sys.argv) > 2:
    from PIL import Image, ImageDraw
    im = Image.new("RGB", (1040, 756), (70, 60, 90)); d = ImageDraw.Draw(im)
    for j in range(NZ):
        for i in range(NX):
            if G[j][i] < 4.6: d.rectangle((i * 4, j * 4, i * 4 + 3, j * 4 + 3), fill=(40, 40, 40) if G[j][i] < 0 else (110, 110, 110))
    for a, b, c, e in RES: d.rectangle((a + 520, c + 380, b + 520, e + 380), fill=(140, 40, 90))
    col = {"shops": (240, 170, 80), "brick": (190, 90, 70), "tower": (90, 140, 230), "capsule": (230, 120, 200), "office": (130, 190, 220), "shed": (140, 140, 150), "open": (200, 200, 120), "motel": (250, 100, 100),
           "yard": (150, 110, 70), "cars": (90, 90, 100), "park": (60, 150, 70), "court": (200, 90, 40), "market": (255, 220, 60), "fuel": (0, 220, 200), "drift": (220, 220, 220), "tanks": (100, 120, 90), "plaza": (180, 170, 200), "allot": (90, 130, 60), "alley": (80, 80, 80)}
    for l in lots:
        d.rectangle((l[0] + 520, l[2] + 380, l[1] + 519, l[3] + 379), fill=col[l[5]], outline=(0, 0, 0))
    im.save(sys.argv[2])
