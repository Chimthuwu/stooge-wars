# Two surfaces in one place: same plane (within GAP), same way round, overlapping, and not the same material.
#   python tools/zfight_find.py <dump> [how many]
import json
import sys
import numpy as np
from collections import defaultdict
GAP = 0.008        # looked at; what is nearer than FIGHT flickers
FIGHT = 0.0008
STEP = 0.001       # as in seams.gd
apart = {}          # materials -> how far the first stands over the second, wherever they overlap
bases = sys.argv[1].split(','); base = bases[0]; most = int(sys.argv[2]) if len(sys.argv) > 2 else 40
Ts, Gs, names = [], [], []
for b_ in bases:          # a world too big for one list comes in several
    Ts.append(np.fromfile(b_ + '.tri', dtype='<f4').reshape(-1, 3, 3)); Gs.append(np.fromfile(b_ + '.tag', dtype='<i4') + len(names))
    names += open(b_ + '.txt', encoding='utf-8').read().split('\n')
T = np.concatenate(Ts).astype(np.float64); G = np.concatenate(Gs); del Ts
mat = [n.split('|')[1] for n in names]; can = {}
for x in names:
    w = x.split('|'); can[w[1]] = can.get(w[1], True) and w[3] == '1'
n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); n /= np.linalg.norm(n, axis=1)[:, None]
C = T.mean(1); d = (n * C).sum(1)
q = np.round(n * 200).astype(np.int64)                    # half a hundredth: flat enough to fight
lo = T.min(1); hi = T.max(1)
CELL = 2.0
found = defaultdict(lambda: [0.0, 0, None])
key = (q[:, 0] + 300) * 1000003 + (q[:, 1] + 300) * 1009 + (q[:, 2] + 300)
order = np.lexsort((d, key)); key = key[order]; ds = d[order]
cuts = np.flatnonzero(np.diff(key)) + 1
def clip(p, a, b):                                          # the polygon p, left of a->b
    out = []
    for i in range(len(p)):
        u, v = p[i], p[(i + 1) % len(p)]
        su = (b[0]-a[0])*(u[1]-a[1])-(b[1]-a[1])*(u[0]-a[0]); sv = (b[0]-a[0])*(v[1]-a[1])-(b[1]-a[1])*(v[0]-a[0])
        if su >= 0: out.append(u)
        if su * sv < 0: t = su / (su - sv); out.append((u[0]+t*(v[0]-u[0]), u[1]+t*(v[1]-u[1])))
    return out
def area(p): return 0.5 * sum(p[i][0]*p[(i+1) % len(p)][1]-p[(i+1) % len(p)][0]*p[i][1] for i in range(len(p))) if len(p) > 2 else 0.0
tests = 0
for s, e in zip(np.r_[0, cuts], np.r_[cuts, len(order)]):
    if e - s < 2: continue
    idx = order[s:e]; dd = ds[s:e]
    N = n[idx[0]]
    # planes: runs of nearly equal distance
    brk = np.flatnonzero(np.diff(dd) > GAP) + 1
    for a, b in zip(np.r_[0, brk], np.r_[brk, e - s]):
        g = idx[a:b]
        if len(g) < 2 or len({mat[t] for t in set(G[g].tolist())}) < 2: continue
        ax = np.argmax(np.abs(N)); U = [i for i in range(3) if i != ax]
        grid = defaultdict(list)
        for t in g:
            x0, y0 = (lo[t][U] // CELL).astype(int); x1, y1 = (hi[t][U] // CELL).astype(int)
            if (x1 - x0 + 1) * (y1 - y0 + 1) > 4000: step = 1
            for x in range(x0, min(x1, x0 + 120) + 1):
                for y in range(y0, min(y1, y0 + 120) + 1): grid[(x, y)].append(t)
        done = set()
        for cell in grid.values():
            if len(cell) < 2: continue
            by = defaultdict(list)
            for t in cell: by[mat[G[t]]].append(t)
            if len(by) < 2: continue
            ks = list(by)
            for i in range(len(ks)):
                for j in range(i + 1, len(ks)):
                    for p in by[ks[i]][:60]:
                        for r in by[ks[j]][:60]:
                            if (p, r) in done: continue
                            done.add((p, r))
                            if abs(d[p] - d[r]) > GAP or (lo[p][U] >= hi[r][U]).any() or (lo[r][U] >= hi[p][U]).any(): continue
                            P = [tuple(v) for v in T[p][:, U]]; R = [tuple(v) for v in T[r][:, U]]
                            if area(P) < 0: P.reverse()
                            if area(R) < 0: R.reverse()
                            poly = P
                            for k in range(3):
                                poly = clip(poly, R[k], R[(k + 1) % 3])
                                if len(poly) < 3: break
                            w = area(poly) / max(abs(N[ax]), 1e-6)
                            if w > 0.01:
                                sep = round((d[p] - d[r]) * 5000) / 5000 * -1          # Godot winds the other way: out is -n
                                a_, b_ = mat[G[p]], mat[G[r]]
                                apart.setdefault((a_, b_), set()).add(sep); apart.setdefault((b_, a_), set()).add(-sep)
                                if abs(d[p] - d[r]) > FIGHT: continue
                                f = found[tuple(sorted((int(G[p]), int(G[r]))))]; f[0] += w; f[1] += 1
                                if f[2] is None or w > f[3]: 
                                    c = np.zeros(3); c[U] = np.mean(poly, 0); c[ax] = (d[p] - N[U] @ c[U]) / N[ax]
                                    f[2] = c; f[3:] = [w, N]
rows = sorted(found.items(), key=lambda r: -r[1][0])
json.dump([[f[0], np.asarray(f[2]).tolist(), (-np.asarray(f[4])).tolist()] for _, f in rows[:1500]], open(base + '.spots', 'w'))      # where the worst are, for a look
print('FOUND %d pairs, %.1f square metres' % (len(rows), sum(r[1][0] for r in rows)))
# Ranks: the larger surface stays, what shares its plane takes the lowest step none of its neighbours has.
import json
size = defaultdict(float); near = defaultdict(set)
whole = np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1) * 0.5
for i, a in enumerate(np.bincount(G, whole, len(names))): size[mat[i]] += a
fights = {m for (a, b), f in rows for m in (mat[a], mat[b])}
for a, b in apart: near[a].add(b)
rank = {}
for m in sorted(near, key=lambda m: (can[m], -size[m])):
    if not can[m]: rank[m] = 0; continue
    if m not in fights: rank[m] = 0; continue
    bad = lambda k: sum(abs(sep + (k - rank[o]) * STEP) < 0.00075 for o in near[m] if o in rank for sep in apart[(m, o)])
    rank[m] = min(range(7), key=lambda k: (bad(k), k))
left = [(k, f) for k, f in rows if rank[mat[k[0]]] == rank[mat[k[1]]]]
worse = {tuple(sorted(k)) for k, v in apart.items() if any(abs(x + (rank[k[0]] - rank[k[1]]) * STEP) < 0.0005 for x in v)}
print('NEAR %d material pairs end up within half a millimetre' % len(worse), end=' ')
print('RANKS %d materials, highest %d; still level: %d pairs, %.1f square metres' % (len(rank), max(rank.values(), default=0), len(left), sum(f[0] for _, f in left)))
json.dump({m: r for m, r in sorted(rank.items()) if r}, open(base + '.ranks', 'w'))
for (a, b), f in left[:most]:
    print('%.2f m2 x%d at %s n %s\n    %s\n    %s' % (f[0], f[1], np.round(f[2], 2).tolist(), np.round(-f[4], 1).tolist(), names[a][-170:], names[b][-170:]))
