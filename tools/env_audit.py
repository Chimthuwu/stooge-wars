"""Looks through an env_dump for things a player would see as mistakes.

python tools/env_audit.py <folder> <map index> [float|art|people|items ...]

float   connected pieces of mesh that touch nothing joined to the ground
art     paint whose surface is not behind it
people  floor under each civilian, along each walk, and the seat under each sitter
items   pickups and spawns inside something, or with no floor under them
"""
import collections
import json
import sys

import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components


class Map:
    def __init__(self, folder, index):
        self.info = json.load(open("%s/map_%s.json" % (folder, index)))
        raw = np.memmap("%s/map_%s.bin" % (folder, index), dtype=np.uint8, mode="r")
        tris, owner = [], []
        for k, p in enumerate(self.info["parts"]):
            at = p["at"]
            v = np.frombuffer(raw[at:at + p["v"] * 12].tobytes(), np.float32).reshape(-1, 3)
            i = np.frombuffer(raw[at + p["v"] * 12:at + p["v"] * 12 + p["i"] * 4].tobytes(), np.int32)
            t = v[i[: len(i) // 3 * 3]].reshape(-1, 3, 3)
            tris.append(t)
            owner.append(np.full(len(t), k, np.int32))
        self.tris = np.concatenate(tris)
        self.owner = np.concatenate(owner)
        self.parts = self.info["parts"]
        self.still = np.array([not p["moving"] and p["seen"] and not p["art"] for p in self.parts])

    def solid(self):
        keep = self.still[self.owner]
        return self.tris[keep], self.owner[keep]


class Rays:
    """Triangles in a flat grid, for short straight probes."""

    def __init__(self, tris, owner, cell=4.0):
        self.t, self.o, self.c = tris, owner, cell
        lo = np.floor(tris[:, :, [0, 2]].min(1) / cell).astype(int)
        hi = np.floor(tris[:, :, [0, 2]].max(1) / cell).astype(int)
        self.grid = collections.defaultdict(list)
        self.big = []
        for k in range(len(tris)):
            n = (hi[k] - lo[k] + 1).prod()
            if n > 400:
                self.big.append(k)
                continue
            for x in range(lo[k][0], hi[k][0] + 1):
                for z in range(lo[k][1], hi[k][1] + 1):
                    self.grid[(x, z)].append(k)

    def cast(self, a, b):
        """Every hit from a to b as sorted [(distance, triangle, normal)]."""
        a, b = np.asarray(a, float), np.asarray(b, float)
        x0, x1 = sorted((a[0], b[0]))
        z0, z1 = sorted((a[2], b[2]))
        ids = list(self.big)
        for x in range(int(x0 // self.c), int(x1 // self.c) + 1):
            for z in range(int(z0 // self.c), int(z1 // self.c) + 1):
                ids += self.grid.get((x, z), [])
        if not ids:
            return []
        ids = np.unique(ids)
        t = self.t[ids].astype(float)
        d = b - a
        length = np.linalg.norm(d)
        d = d / length
        e1, e2 = t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]
        h = np.cross(d, e2)
        det = (e1 * h).sum(1)
        ok = np.abs(det) > 1e-9
        inv = np.where(ok, 1 / np.where(ok, det, 1), 0)
        s = a - t[:, 0]
        u = (s * h).sum(1) * inv
        q = np.cross(s, e1)
        w = (q @ d) * inv
        far = (e2 * q).sum(1) * inv
        ok &= (u >= -1e-5) & (w >= -1e-5) & (u + w <= 1 + 1e-5) & (far >= 0) & (far <= length)
        out = []
        for k in np.nonzero(ok)[0]:
            n = np.cross(e1[k], e2[k])
            out.append((far[k], int(ids[k]), n / (np.linalg.norm(n) + 1e-12)))
        return sorted(out, key=lambda r: r[0])


def components(tris):
    pts = np.round(tris.reshape(-1, 3), 3)
    _, ids = np.unique(pts, axis=0, return_inverse=True)
    ids = ids.reshape(-1, 3)
    n = ids.max() + 1
    rows = np.concatenate([ids[:, 0], ids[:, 1]])
    cols = np.concatenate([ids[:, 1], ids[:, 2]])
    _, lab = connected_components(coo_matrix((np.ones(len(rows)), (rows, cols)), (n, n)), directed=False)
    return lab[ids[:, 0]]


def groups(tris, lab, slack):
    """Boxes round each component, joined where they meet."""
    order = np.argsort(lab)
    cuts = np.nonzero(np.diff(lab[order]))[0] + 1
    chunks = np.split(order, cuts)
    lo = np.array([tris[c].reshape(-1, 3).min(0) for c in chunks]) - slack
    hi = np.array([tris[c].reshape(-1, 3).max(0) for c in chunks]) + slack
    # Sweep along x.
    ix = np.argsort(lo[:, 0])
    lo, hi, chunks = lo[ix], hi[ix], [chunks[i] for i in ix]
    rows, cols = [], []
    n = len(lo)
    ends = np.searchsorted(lo[:, 0], hi[:, 0])
    for i in range(n):
        j = slice(i + 1, ends[i])
        hit = (lo[j, 1] <= hi[i, 1]) & (hi[j, 1] >= lo[i, 1]) & (lo[j, 2] <= hi[i, 2]) & (hi[j, 2] >= lo[i, 2])
        k = np.nonzero(hit)[0] + i + 1
        rows += [i] * len(k)
        cols += k.tolist()
    _, g = connected_components(coo_matrix((np.ones(len(rows)), (rows, cols)), (n, n)), directed=False)
    return chunks, lo + slack, hi - slack, g


def floating(m, slack=0.04):
    tris, owner = m.solid()
    lab = components(tris)
    chunks, lo, hi, g = groups(tris, lab, slack)
    size = collections.Counter()
    for k, c in enumerate(chunks):
        size[g[k]] += np.prod(hi[k] - lo[k] + 0.01)
    ground = size.most_common(1)[0][0]
    found = []
    for q in set(g) - {ground}:
        ks = np.nonzero(g == q)[0]
        a, b = lo[ks].min(0), hi[ks].max(0)
        names = collections.Counter()
        for k in ks:
            p = m.parts[owner[chunks[k][0]]]
            names[p["name"].split("/")[-2 if "/" in p["name"] else 0] + "|" + p["skin"][:34]] += 1
        found.append((np.prod(b - a + 0.05), a, b, len(ks), names.most_common(2)))
    found.sort(key=lambda f: -f[0])
    return found


def art(m, rays):
    """For each painting, how much of it has a surface within 15 cm behind (or just in front)."""
    out = []
    for k, p in enumerate(m.parts):
        if not p["art"]:
            continue
        t = m.tris[m.owner == k]
        if len(t) == 0:
            continue
        v = np.unique(np.round(t.reshape(-1, 3), 4), axis=0)
        n = np.cross(t[0][1] - t[0][0], t[0][2] - t[0][0])
        n = n / np.linalg.norm(n)
        # QuadMesh winds clockwise seen from its front.
        n = -n
        base, seen, gaps = 0, 0, []
        c = v.mean(0)
        far = max(t.reshape(-1, 3).tolist(), key=lambda q: np.linalg.norm(np.array(q) - c))
        for tri in t:
            for w in [(.8, .1, .1), (.1, .8, .1), (.1, .1, .8), (.34, .33, .33), (.45, .45, .1), (.1, .45, .45), (.45, .1, .45)]:
                q = w[0] * tri[0] + w[1] * tri[1] + w[2] * tri[2]
                base += 1
                hits = rays.cast(q + n * 0.02, q - n * 0.6)
                if hits:
                    gaps.append(hits[0][0] - 0.02)
                buried = rays.cast(q + n * 0.5, q + n * 0.005)
                if hits and hits[0][0] - 0.02 < 0.15:
                    seen += 1
        out.append((seen / base, np.median(gaps) if gaps else 9, c, np.ptp(v, axis=0), n, p["skin"], p["name"]))
    return sorted(out, key=lambda r: r[0])


def floor(rays, x, y, z, up=0.6, down=6.0):
    for d, k, n in rays.cast([x, y + up, z], [x, y - down, z]):
        if abs(n[1]) > 0.5:
            return y + up - d, k
    return None, None


def people(m, rays):
    bad = []
    for p in m.info["people"]:
        x, y, z = p["at"]
        if p["role"] == "sit":
            top, k = floor(rays, x, p["seat"], z, 0.45, 1.5)
            f = np.array([-np.sin(p["yaw"]), 0, -np.cos(p["yaw"])])
            edge = None
            for step in np.arange(0.0, 1.5, 0.05):
                q = np.array([x, 0, z]) + f * step
                h, _ = floor(rays, q[0], p["seat"], q[2], 0.45, 3.0)
                if h is None or h < p["seat"] - 0.2:
                    edge = step
                    break
            q = np.array([x, 0, z]) + f * ((edge or 0.4) + 0.2)
            foot, _ = floor(rays, q[0], p["seat"] - 0.1, q[2], 0.1, 3.0)
            back = rays.cast([x, p["seat"] + 0.35, z], np.array([x, p["seat"] + 0.35, z]) - f * 0.6)
            bad.append(("sit", p, "seat %+.2f edge %s floor %s (stool %.2f) back %s" % (
                (top - p["seat"]) if top is not None else 9, "none" if edge is None else "%.2f" % edge,
                "none" if foot is None else "%.2f" % (p["seat"] - foot), p["stool"], "%.2f" % back[0][0] if back else "-")))
            continue
        a, b = np.array(p["a"]), np.array(p["b"])
        if p["role"] == "walk":
            n = max(2, int(np.linalg.norm(b - a) / 0.5))
            worst, where, wall = 0, None, None
            for t in np.linspace(0, 1, n):
                q = a + (b - a) * t
                h, _ = floor(rays, *q)
                off = 9 if h is None else q[1] - h
                if abs(off) > abs(worst):
                    worst, where = off, q
            for h in (0.5, 1.2):
                hit = rays.cast(a + [0, h, 0], b + [0, h, 0])
                if hit:
                    wall = a + (b - a) / np.linalg.norm(b - a) * hit[0][0]
            if abs(worst) > 0.08 or wall is not None:
                bad.append(("walk", p, "off floor %+.2f at %s wall %s" % (worst, None if where is None else where.round(1), None if wall is None else wall.round(1))))
        elif p["role"] != "commute":
            h, _ = floor(rays, x, y, z)
            off = 9 if h is None else y - h
            inside = [d for r in ((0.2, 0), (-0.2, 0), (0, 0.2), (0, -0.2)) for d in rays.cast([x, y + 0.7, z], [x + r[0], y + 0.7, z + r[1]])]
            if abs(off) > 0.06 or inside:
                bad.append((p["role"], p, "off floor %+.2f%s" % (off, " inside something" if inside else "")))
    return bad


if __name__ == "__main__":
    folder, index = sys.argv[1:3]
    want = sys.argv[3:] or ["float", "art", "people", "items"]
    m = Map(folder, index)
    print("map", index, len(m.tris), "triangles")
    if "float" in want:
        found = [f for f in floating(m) if "Skyline" not in f[4][0][0]]
        print("FLOATING", len(found))
        for size, a, b, n, names in found[:70]:
            print("  %s .. %s  %d pieces  %s" % (a.round(2), b.round(2), n, names))
    if set(want) & {"art", "people", "items"}:
        rays = Rays(*m.solid())
    if "art" in want:
        rows = art(m, rays)
        print("ART", len(rows), "poor:", sum(r[0] < 0.95 for r in rows))
        for r in rows:
            if r[0] < 0.95 or r[1] > 0.12:
                print("  %3d%% backed, gap %.2f at %s size %s facing %s  %s" % (r[0] * 100, r[1], r[2].round(2), r[3].round(1), r[4].round(1), r[5].split()[-1]))
    if "people" in want:
        bad = people(m, rays)
        print("PEOPLE", collections.Counter(p["role"] for p in m.info["people"]))
        for role, p, what in bad:
            print("  #%d %s %s %s" % (p["n"], role, np.round(p["at"], 2), what))
    if "items" in want:
        for kind, x, y, z in m.info["items"]:
            h, _ = floor(rays, x, y, z, 0.3, 4.0)
            inside = len([1 for d, k, n in rays.cast([x, y + 0.4, z], [x, y + 60, z]) if n[1] > 0.3 and d < 1.5])
            if h is None or y - h > 2.2 or inside:
                print("  ITEM %s %s floor %s%s" % (kind, np.round([x, y, z], 2), h, " buried" if inside else ""))
