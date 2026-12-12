"""Draws City to Moon's layout from the JSON tools/city_map.gd writes.

    godot --headless --path . --script res://tools/city_map.gd -- map.json
    python tools/city_map.py map.json map.png
"""
import json
import sys

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Circle, Rectangle

data = json.load(open(sys.argv[1]))
out = sys.argv[2]
B = data["block"]

fig, ax = plt.subplots(figsize=(13, 13), dpi=110)
ax.set_facecolor("#0d0b12")
fig.patch.set_facecolor("#0d0b12")

# District rings, as squares of blocks round home.
for ring, colour, name in [(data["core"], "#3b6", "dense core"), (data["edge"], "#c93", "transition ring")]:
    half = (ring + 1) * B
    ax.add_patch(Rectangle((-ring * B, -ring * B), (2 * ring + 1) * B, (2 * ring + 1) * B, fill=False, ec=colour, lw=1.4, ls="--"))
    ax.text(-ring * B + 4, (ring + 1) * B - 14, name, color=colour, fontsize=10)

for x, z, top, width, hall, ring, trunk in data["towers"]:
    cx, cz = (x + 0.5) * B, (z + 0.5) * B
    shade = min(1.0, max(0.25, (top - 300) / 600))
    colour = (0.35 * shade, 0.75 * shade, 1.0 * shade) if hall else (0.6 * shade, 0.55 * shade, 0.5 * shade)
    ax.add_patch(Circle((cx, cz), trunk, color="#4c4", alpha=0.22, lw=0))   # the jungle trunk
    ax.add_patch(Rectangle((cx - width / 2, cz - width / 2), width, width, color=colour, ec="#000", lw=0.3))

for i, loop in enumerate(data["loops"]):
    xs = [p[0] for p in loop["pts"]] + [loop["pts"][0][0]]
    zs = [p[1] for p in loop["pts"]] + [loop["pts"][0][1]]
    ax.plot(xs, zs, color=["#f3c", "#c6f"][i], lw=6 if i == 0 else 4, alpha=0.8, label="highway loop %d (y %d)" % (i + 1, loop["y"]))

rail = data["rail"]
ax.plot([-rail["reach"], rail["reach"]], [rail["z"], rail["z"]], color="#fd4", lw=3, label="railway (y 492)")
for sx in rail["stations"]:
    ax.add_patch(Rectangle((sx - 9, rail["z"] + 3), 18, 8, color="#fd4"))
    ax.text(sx, rail["z"] + 22, "station", color="#fd4", ha="center", fontsize=9)

for key, x, z, foot in data["landmarks"]:
    ax.add_patch(Circle((x, z), foot, color="#e94", alpha=0.35))
    ax.text(x, z, key.upper(), color="#fc8", ha="center", va="center", fontsize=10, weight="bold")

for kind, rx, rz in data["rewards"]:
    ax.plot([rx], [rz], marker="*" if kind == "rail" else "P", color="#6f6", ms=11)
    ax.text(rx + 8, rz - 8, "RAILGUN" if kind == "rail" else "health", color="#9f9", fontsize=8)

cx = [c[0] for c in data["climb"]]
cz = [c[1] for c in data["climb"]]
ax.plot(cx, cz, color="#9ef", lw=1, alpha=0.8, label="moon climb (%d steps)" % len(cx))

hx, hz = data["home"]
ax.plot([hx], [hz], marker="*", color="#fff", ms=18)
ax.text(hx + 12, hz + 12, "START", color="#fff", fontsize=10, weight="bold")
ax.add_patch(Rectangle((data["pad"][0] - 8, data["pad"][1] - 8), 16, 16, color="#fa3"))
ax.text(data["pad"][0], data["pad"][1] - 20, "descent pad", color="#fa3", ha="center", fontsize=8)
ax.plot([data["bay"][0]], [data["bay"][1]], marker="s", color="#ff4", ms=9)
ax.text(data["bay"][0] + 10, data["bay"][1] - 16, "car bay", color="#ff4", fontsize=9)

ax.set_xlim(-700, 700)
ax.set_ylim(700, -700)   # north (-z) at the top
ax.set_aspect("equal")
ax.tick_params(colors="#888")
for spine in ax.spines.values():
    spine.set_color("#444")
ax.set_title("City to Moon: layout from the world's own data (towers: blue = enterable hall, brown = solid; brighter = taller)", color="#ddd", fontsize=11)
ax.legend(loc="lower left", facecolor="#1a1622", edgecolor="#444", labelcolor="#ddd", fontsize=9)
ax.set_xlabel("x (m)", color="#888")
ax.set_ylabel("z (m)", color="#888")
fig.savefig(out, bbox_inches="tight", facecolor=fig.get_facecolor())
print("saved", out)
