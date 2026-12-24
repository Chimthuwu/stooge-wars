"""Pack Midnight Interchange's lowland with lots (the same method as make_redline_lots.py): buildings
along the streets, then everything behind and between them. Writes vault/midnight_lots.gd.
  1. godot_console --headless --path . --script res://tools/midnight_grid.gd -- <grid.json>
  2. python tools/make_midnight_lots.py <grid.json> [picture.png]
Cells are 4 m. A lot is [x0, x1, z0, z1, yaw, kind, quarter]; yaw turns its front (+Z) to the road."""
import json, math, random, sys
from collections import Counter
G = json.load(open(sys.argv[1]))
C, X0, Z0 = 4, -500, -28
NX, NZ = len(G[0]), len(G)
# Kept for the hand-built places (vault/midnight_venues.gd): the underground and the service area over
# it, the depot, the control centre, the filling station on the corner, the bar lanes.
RES = [(-198, 24, 180, 372), (258, 380, 204, 354), (238, 308, -28, 46)]
def kept(x, z): return any(a < x < b and c < z < d for a, b, c, d in RES)
def at(i, j): return X0 + (i + .5) * C, Z0 + (j + .5) * C
def open_cell(i, j):
    x, z = at(i, j)
    return G[j][i] >= 4.4 and not kept(x, z) and abs(x) < 494 and z < 412
free = [[open_cell(i, j) for i in range(NX)] for j in range(NZ)]
R = random.Random(1187)
lots = []
def fits(i, j, w, h):
    return i >= 0 and j >= 0 and i + w <= NX and j + h <= NZ and all(free[b][a] for b in range(j, j + h) for a in range(i, i + w))
def take(i, j, w, h, gap):
    for b in range(max(0, j - gap), min(NZ, j + h + gap)):
        for a in range(max(0, i - gap), min(NX, i + w + gap)):
            free[b][a] = False
def road(i, j, w, h):
    best = (99, 0)
    for yaw, cells in ((0, [(a, j + h) for a in range(i, i + w)]), (180, [(a, j - 1) for a in range(i, i + w)]),
                       (90, [(i + w, b) for b in range(j, j + h)]), (270, [(i - 1, b) for b in range(j, j + h)])):
        v = [abs(G[b][a]) if G[b][a] > -9 else 99 for a, b in cells if 0 <= a < NX and 0 <= b < NZ]
        if v: best = min(best, (sum(v) / len(v), yaw))
    return best
def quarter(x, z):
    if x > 200 and z > 190: return "works"
    if x > 60 or x > 400: return "homes"
    if x < -210: return "west"
    return "core"
MIX = {"core": [("zakkyo", 34), ("arcade", 40), ("shops", 26), ("open", 14), ("konbini", 16), ("mansion", 10), ("yokocho", 30), ("coin", 6), ("office", 6)],
       "homes": [("house", 34), ("mansion", 12), ("danchi", 12), ("shops", 14), ("open", 12), ("konbini", 16), ("play", 5), ("coin", 6), ("fuel", 30)],
       "west": [("danchi", 20), ("shops", 16), ("shed", 12), ("unit", 12), ("mansion", 10), ("house", 12), ("open", 10), ("konbini", 4), ("coin", 6), ("fuel", 30)],
       "works": [("shed", 32), ("unit", 20), ("yard", 16), ("office", 8), ("mansion", 6), ("coin", 8), ("open", 6)]}
NEED = {"danchi": (24, 12), "mansion": (16, 12), "zakkyo": (12, 12), "arcade": (24, 16), "yokocho": (24, 16), "fuel": (24, 16), "unit": (16, 16), "yard": (16, 16), "konbini": (16, 16), "open": (12, 12), "play": (16, 16), "office": (16, 12)}
RARE = {"open": 46, "arcade": 260, "yokocho": 210, "fuel": 330, "konbini": 150, "danchi": 60, "play": 150}
def near(x, z, r): return [l[5] for l in lots if math.hypot((l[0] + l[1]) / 2 - x, (l[2] + l[3]) / 2 - z) < r]
def pick(q, wide, deep, x, z):
    here = near(x, z, 56)
    bag = []
    for k, n in MIX[q]:
        a, b = NEED.get(k, (8, 8))
        if wide < a or deep < b or (k in RARE and k in near(x, z, RARE[k])): continue
        if k == "house" and wide > 20: continue
        bag.append((k, n / (1 + 1.6 * here.count(k))))
    if not bag: return "shops"
    t = R.random() * sum(n for _, n in bag)
    for k, n in bag:
        t -= n
        if t <= 0: return k
    return bag[0][0]
def add(i, j, a, b, yaw, kind=None):
    x0, x1, z0, z1 = X0 + i * C, X0 + (i + a) * C, Z0 + j * C, Z0 + (j + b) * C
    q = quarter((x0 + x1) / 2, (z0 + z1) / 2)
    side = yaw in (0, 180)
    lots.append([x0, x1, z0, z1, yaw, kind or pick(q, a * C if side else b * C, b * C if side else a * C, (x0 + x1) / 2, (z0 + z1) / 2), q])
spots = []
# Small plots: a street here is many narrow fronts with a slit between them.
for w, h, weight in [(7, 5, 3), (6, 5, 5), (6, 4, 5), (5, 4, 6), (4, 4, 7), (4, 3, 6), (3, 3, 4), (3, 4, 5), (4, 5, 5)]:
    for a, b in {(w, h), (h, w)}:
        for j in range(NZ):
            for i in range(NX):
                if free[j][i] and fits(i, j, a, b):
                    c, yaw = road(i, j, a, b)
                    if c < 6.6: spots.append((R.random() ** (1.0 / weight), i, j, a, b, yaw))
spots.sort(reverse=True)
for _, i, j, a, b, yaw in spots:
    if fits(i, j, a, b):
        add(i, j, a, b, yaw)
        take(i, j, a, b, 0)
front = len(lots)
for j in range(NZ):
    for i in range(NX):
        x, z = at(i, j)
        free[j][i] = open_cell(i, j) and not any(l[0] < x < l[1] and l[2] < z < l[3] for l in lots)
for lim in (8, 7, 6, 5, 4, 3, 2):
    for a in range(10, 1, -1):
        for b in range(10, 1, -1):
            if min(a, b) != lim: continue
            for j in range(NZ):
                for i in range(NX):
                    if free[j][i] and fits(i, j, a, b):
                        x, z = X0 + (i + a / 2) * C, Z0 + (j + b / 2) * C
                        q = quarter(x, z)
                        pool = {"core": ["coin", "yokocho", "play", "garden", "zakkyo"], "homes": ["garden", "play", "coin", "danchi", "house"],
                                "west": ["coin", "garden", "yard", "danchi", "play"], "works": ["yard", "coin", "tanks", "yard"]}[q]
                        c, yaw = road(i, j, a, b)
                        wide, deep = (a * C, b * C) if yaw in (0, 180) else (b * C, a * C)
                        pool = [k for k in pool if wide >= NEED.get(k, (12, 12))[0] and deep >= NEED.get(k, (12, 12))[1]]
                        if min(a, b) < 4 or not pool: pool = ["alley"] if min(a, b) < 3 else ["alley", "garden", "coin"]
                        here = near(x, z, 64)
                        add(i, j, a, b, yaw, min(pool, key=lambda k: here.count(k) + R.random() * .9))
                        take(i, j, a, b, 0)
print(front, "on the street,", len(lots) - front, "behind;", Counter(l[5] for l in lots), "cells left", sum(map(sum, free)))
with open("vault/midnight_lots.gd", "w", newline="\n") as f:
    f.write("extends RefCounted\n# Written by tools/make_midnight_lots.py from the roads in midnight_plan.gd; run it again if a road moves.\n# x0, x1, z0, z1, which way the front faces (degrees), what stands there, which quarter.\nconst LOTS := [\n")
    for l in lots: f.write("\t[%d, %d, %d, %d, %d, \"%s\", \"%s\"],\n" % tuple(l))
    f.write("]\n")
if len(sys.argv) > 2:
    from PIL import Image, ImageDraw
    im = Image.new("RGB", (1000, 440), (70, 60, 90)); d = ImageDraw.Draw(im)
    for j in range(NZ):
        for i in range(NX):
            if G[j][i] < 4.4: d.rectangle((i * 4, j * 4, i * 4 + 3, j * 4 + 3), fill=(40, 80, 40) if G[j][i] == -9 else (40, 40, 40) if G[j][i] < 0 else (110, 110, 110))
    for a, b, c, e in RES: d.rectangle((a + 500, c + 28, b + 500, e + 28), fill=(140, 40, 90))
    for l in lots:
        h = abs(hash(l[5] * 3)); d.rectangle((l[0] + 500, l[2] + 28, l[1] + 499, l[3] + 27), fill=(90 + h % 160, 90 + h // 7 % 160, 90 + h // 49 % 160), outline=(0, 0, 0)); d.text((l[0] + 502, l[2] + 29), l[5][:3], fill=(0, 0, 0))
    im.save(sys.argv[2])
