#!/usr/bin/env python3
"""Convert a local UT99 .unr map into Godot-ready intermediate assets.

MIT License Attribution:
  Uses and adapts package/BSP/coordinate/texture logic from
  https://github.com/dreadscott87/map-convertor (unreal2unity)
  Copyright (c) 2026 Scott Langford, licensed under the MIT License.

Extracted UT99 map geometry, textures and sounds belong to Epic Games and the
original map authors. Output defaults to the gitignored ``ut99_imported/``
folder for local use only.
"""

from __future__ import annotations

import argparse
import json
import math
import os
import struct
import sys
from typing import Dict, List, Optional, Tuple


# UE1 PolyFlags
PF_INVISIBLE = 0x00000001
PF_MASKED = 0x00000002
PF_TRANSLUCENT = 0x00000004
PF_NOT_SOLID = 0x00000008
PF_MODULATED = 0x00000040
PF_FAKE_BACKDROP = 0x00000080
PF_TWO_SIDED = 0x00000100
PF_AUTO_U_PAN = 0x00000200
PF_AUTO_V_PAN = 0x00000400
PF_UNLIT = 0x00400000
PF_PORTAL = 0x04000000

# UT99 TournamentPlayer is 78 UU tall -> 78 / 1.8 m = 43.33 UU/m.
DEFAULT_UU_PER_METRE = 43.33

# Map Stooge Wars pickup kinds from UT99 pickup class names.
PICKUP_MAP = {
    "healthvial": "health",
    "medbox": "health",
    "healthpack": "health",
    "ut_eightball": "launcher",
    "rocketlauncher": "launcher",
    "ut_flakcannon": "shotgun",
    "flakcannon": "shotgun",
    "sniperrifle": "sniper",
    "rifle": "sniper",
    "shockrifle": "laser",
    "supershockrifle": "laser",
    "pulsegun": "plasma",
    "minigun2": "nailer",
    "ripper": "saw",
    "ut_biorifle": "grenade",
    "warheadlauncher": "thump",
    "udamage": "fury",
    "ut_jumpboots": "leap",
    "ut_shieldbelt": "health",
    "armor2": "health",
    "thighpads": "health",
}


def find_unreal2unity(explicit_dir: Optional[str] = None) -> None:
    """Ensure ``unreal2unity`` is importable."""
    try:
        import unreal2unity  # noqa: F401
        return
    except ImportError:
        pass

    candidates = []
    if explicit_dir:
        candidates.append(explicit_dir)
    env_dir = os.environ.get("UNREAL2UNITY_DIR", "").strip()
    if env_dir:
        candidates.append(env_dir)

    # Check common sibling/scratch locations.
    here = os.path.dirname(os.path.abspath(__file__))
    repo = os.path.dirname(here)
    candidates.extend([
        os.path.join(repo, "map-convertor"),
        os.path.join(os.path.dirname(repo), "map-convertor"),
        os.path.join(os.path.dirname(repo), "_TOOLS", "map-convertor"),
    ])

    for path in candidates:
        if path and os.path.isdir(os.path.join(path, "unreal2unity")):
            sys.path.insert(0, path)
            return

    raise RuntimeError(
        "Could not import unreal2unity. Install https://github.com/dreadscott87/map-convertor "
        "or pass --map-convertor-dir / set UNREAL2UNITY_DIR."
    )


def find_ut99_dir(explicit_dir: Optional[str] = None) -> str:
    """Locate the user's local Unreal Tournament installation."""
    candidates = []
    if explicit_dir:
        candidates.append(explicit_dir)
    env_dir = os.environ.get("UT99_DIR", "").strip()
    if env_dir:
        candidates.append(env_dir)

    # Windows registry lookup (UT GOTY)
    if sys.platform == "win32":
        try:
            import winreg
            roots = [
                (winreg.HKEY_LOCAL_MACHINE, r"SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall"),
                (winreg.HKEY_LOCAL_MACHINE, r"SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall"),
                (winreg.HKEY_CURRENT_USER, r"SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall"),
            ]
            for hive, subkey in roots:
                try:
                    with winreg.OpenKey(hive, subkey) as key:
                        for i in range(winreg.QueryInfoKey(key)[0]):
                            name = winreg.EnumKey(key, i)
                            with winreg.OpenKey(key, name) as app:
                                try:
                                    disp, _ = winreg.QueryValueEx(app, "DisplayName")
                                except OSError:
                                    continue
                                if "Unreal Tournament" in str(disp) and "2004" not in str(disp) and "2003" not in str(disp):
                                    for val_name in ("InstallLocation", "DisplayIcon", "UninstallString"):
                                        try:
                                            val, _ = winreg.QueryValueEx(app, val_name)
                                            val = str(val).strip('"')
                                            if val.lower().endswith(".exe"):
                                                base = os.path.dirname(val)
                                                if os.path.basename(base).lower() == "system":
                                                    base = os.path.dirname(base)
                                                candidates.append(base)
                                            elif os.path.isdir(val):
                                                candidates.append(val)
                                        except OSError:
                                            pass
                except OSError:
                    pass
        except ImportError:
            pass

    candidates.extend([
        r"Z:\Games\UnrealTournament",
        r"C:\UnrealTournament",
        r"C:\Games\UnrealTournament",
        r"C:\GOG Games\Unreal Tournament GOTY",
        r"C:\Program Files (x86)\Steam\steamapps\common\Unreal Tournament",
    ])

    for path in candidates:
        if path and os.path.isdir(os.path.join(path, "Maps")) and os.path.isdir(os.path.join(path, "Textures")):
            return path
    raise FileNotFoundError(
        "Could not locate local UT99 installation. Pass --ut99-dir PATH or set UT99_DIR."
    )


def png_dimensions(path: str) -> Tuple[int, int]:
    try:
        with open(path, "rb") as fh:
            if fh.read(8) != b"\x89PNG\r\n\x1a\n":
                return (256, 256)
            fh.seek(16)
            w, h = struct.unpack(">II", fh.read(8))
            return (w or 256, h or 256)
    except OSError:
        return (256, 256)


def scene_pos_to_godot(pos: List[float], y_shift: float) -> List[float]:
    """Convert unreal2unity scene.json (left-handed Y-up) -> Godot (right-handed Y-up).

    unreal2unity's geometry.obj negated X (obj_xyz) to pre-mirror for Unity; in Godot
    keeping (-x_u, y_u, z_u) gives a determinant +1 permutation from Unreal's (X, Y, Z)
    so left/right are NOT mirrored.
    """
    return [round(-pos[0], 4), round(pos[1] + y_shift, 4), round(pos[2], 4)]


def unreal_point_to_godot(p: Tuple[float, float, float], scale: float, y_shift: float) -> Tuple[float, float, float]:
    # Unreal (X_fwd, Y_right, Z_up) -> Unity (Y, Z, X) -> Godot (-Y, Z, X) * scale + (0, y_shift, 0)
    return (-p[1] * scale, p[2] * scale + y_shift, p[0] * scale)


def unreal_dir_to_godot(v: Tuple[float, float, float]) -> Tuple[float, float, float]:
    gx, gy, gz = -v[1], v[2], v[0]
    ln = math.sqrt(gx * gx + gy * gy + gz * gz) or 1.0
    return (gx / ln, gy / ln, gz / ln)


def parse_compiled_bsp(pkg, scale: float, y_shift: float, tex_sizes: Dict[str, Tuple[int, int]]):
    """Extract post-CSG compiled BSP polygons from the level's UModel."""
    models = [e for e in pkg.exports if pkg.class_name(e) == "Model"]
    if not models:
        raise RuntimeError("No UModel found in .unr package")
    model = max(models, key=lambda e: e["size"])
    end = model["offset"] + model["size"]
    r = pkg._body(model)
    pkg._skip_properties(r, end)
    # UPrimitive bounds: FBox (2*FVector + valid u8) + FSphere (FVector + f32)
    r.vec(); r.vec(); r.u8(); r.vec(); r.f32()

    vectors = [r.vec() for _ in range(r.index())]
    points = [r.vec() for _ in range(r.index())]

    nodes = []
    for _ in range(r.index()):
        plane = struct.unpack_from("<4f", pkg.data, r.p)
        r.p += 16 + 8  # FPlane + ZoneMask
        node_flags = r.u8()
        vert_pool = r.index()
        surf = r.index()
        r.index(); r.index()  # child0, child1
        r.index()             # iPlane
        r.index(); r.index()  # collision/render bounds
        r.u8(); r.u8()        # zone0, zone1
        n_verts = r.u8()
        r.i32(); r.i32()      # iLeaf[2]
        nodes.append((plane, node_flags, vert_pool, surf, n_verts))

    surfs = []
    for _ in range(r.index()):
        tex_ref = r.index()
        poly_flags = r.u32()
        p_base = r.index()
        v_normal = r.index()
        v_tex_u = r.index()
        v_tex_v = r.index()
        r.index(); r.index()  # iLightMap, iBrushPoly
        pan_u = r.i16(); pan_v = r.i16()
        r.index()             # Actor
        surfs.append((tex_ref, poly_flags, p_base, v_normal, v_tex_u, v_tex_v, pan_u, pan_v))

    verts = [(r.index(), r.index()) for _ in range(r.index())]

    surfaces: Dict[Tuple[str, int], dict] = {}
    solid_tris: List[float] = []  # flat x,y,z triples for ConcavePolygonShape3D
    dropped_hidden = 0

    for _plane, _nf, vp, si, nv in nodes:
        if nv < 3 or si < 0 or si >= len(surfs):
            continue
        tex_ref, pf, p_base, vn_idx, vu_idx, vv_idx, pan_u, pan_v = surfs[si]

        if pf & (PF_INVISIBLE | PF_FAKE_BACKDROP):
            dropped_hidden += 1
            continue
        # Keep translucent/masked/modulated zone portals (e.g. Goop3 slime surface!),
        # but drop invisible zone separators.
        if (pf & PF_PORTAL) and not (pf & (PF_TRANSLUCENT | PF_MASKED | PF_MODULATED)):
            dropped_hidden += 1
            continue

        tex_name = pkg.object_name(tex_ref) or "untextured"
        tw, th = tex_sizes.get(tex_name, (256, 256))
        base_pt = points[p_base] if 0 <= p_base < len(points) else (0.0, 0.0, 0.0)
        n_u = vectors[vn_idx] if 0 <= vn_idx < len(vectors) else (0.0, 0.0, 1.0)
        tu = vectors[vu_idx] if 0 <= vu_idx < len(vectors) else (1.0, 0.0, 0.0)
        tv = vectors[vv_idx] if 0 <= vv_idx < len(vectors) else (0.0, 1.0, 0.0)

        n_g = unreal_dir_to_godot(n_u)
        poly_g = []
        poly_uv = []
        for k in range(nv):
            pv_idx = verts[vp + k][0]
            pt_u = points[pv_idx]
            poly_g.append(unreal_point_to_godot(pt_u, scale, y_shift))
            rel = (pt_u[0] - base_pt[0], pt_u[1] - base_pt[1], pt_u[2] - base_pt[2])
            u = (rel[0] * tu[0] + rel[1] * tu[1] + rel[2] * tu[2] + pan_u) / float(tw)
            v = (rel[0] * tv[0] + rel[1] * tv[1] + rel[2] * tv[2] + pan_v) / float(th)
            poly_uv.append((u, v))

        is_solid = not bool(pf & PF_NOT_SOLID)
        is_two_sided = bool(pf & PF_TWO_SIDED)
        # Bucket key includes relevant render flags so a texture used both solid and
        # translucent gets distinct materials cleanly.
        flag_sig = pf & (PF_MASKED | PF_TRANSLUCENT | PF_NOT_SOLID | PF_MODULATED | PF_TWO_SIDED | PF_UNLIT)
        bucket = surfaces.setdefault((tex_name, flag_sig), {
            "texture": tex_name,
            "flags": flag_sig,
            "solid": is_solid,
            "masked": bool(pf & PF_MASKED),
            "translucent": bool(pf & PF_TRANSLUCENT),
            "modulated": bool(pf & PF_MODULATED),
            "two_sided": is_two_sided,
            "unlit": bool(pf & PF_UNLIT),
            "triangles": [],
        })

        # Godot Mesh front-face winding is CW: (b - a) x (c - a) . normal < 0.
        a = poly_g[0]
        uva = poly_uv[0]
        for i in range(1, nv - 1):
            b = poly_g[i]
            c = poly_g[i + 1]
            uvb = poly_uv[i]
            uvc = poly_uv[i + 1]
            ab = (b[0] - a[0], b[1] - a[1], b[2] - a[2])
            ac = (c[0] - a[0], c[1] - a[1], c[2] - a[2])
            cross = (ab[1] * ac[2] - ab[2] * ac[1], ab[2] * ac[0] - ab[0] * ac[2], ab[0] * ac[1] - ab[1] * ac[0])
            dot = cross[0] * n_g[0] + cross[1] * n_g[1] + cross[2] * n_g[2]
            if dot > 0.0:
                tri = [a, c, b]
                tri_uv = [uva, uvc, uvb]
            else:
                tri = [a, b, c]
                tri_uv = [uva, uvb, uvc]

            bucket["triangles"].append({
                "v": [[round(p[0], 5), round(p[1], 5), round(p[2], 5)] for p in tri],
                "uv": [[round(t[0], 5), round(t[1], 5)] for t in tri_uv],
                "n": [round(n_g[0], 5), round(n_g[1], 5), round(n_g[2], 5)],
            })
            if is_solid:
                for p in tri:
                    solid_tris.extend((round(p[0], 5), round(p[1], 5), round(p[2], 5)))
                if is_two_sided:
                    for p in (tri[0], tri[2], tri[1]):
                        solid_tris.extend((round(p[0], 5), round(p[1], 5), round(p[2], 5)))

    return list(surfaces.values()), solid_tris, dropped_hidden


def parse_reach_specs(pkg):
    """Extract ReachSpecs from ULevel (MyLevel)."""
    lvl_exps = [e for e in pkg.exports if pkg.class_name(e) == "Level"]
    if not lvl_exps:
        return []
    lvl_exp = lvl_exps[0]
    lr = pkg._body(lvl_exp)
    lend = lvl_exp["offset"] + lvl_exp["size"]
    pkg._skip_properties(lr, lend)
    db_num = lr.i32()
    _db_max = lr.i32()
    for _ in range(db_num):
        lr.index()
    for _ in range(4):
        lr.sized_string()
    for _ in range(lr.index()):
        lr.sized_string()
    lr.i32()
    lr.i32()
    lr.index()  # Model ref
    rs_cnt = lr.index()
    specs = []
    for _ in range(rs_cnt):
        dist = lr.i32()
        # In this UE1 serialization the first actor index is the spec's End and the second
        # its Start (verified empirically on Deck16: reading them the other way round leaves
        # only 12 of 251 nodes able to reach the sniper ledge, the swap gives 240).
        end = lr.index()
        start = lr.index()
        rad = lr.i32()
        ht = lr.i32()
        flags = lr.i32()
        pruned = lr.u8()
        if pruned == 0 and start > 0 and end > 0:
            specs.append({
                "from": pkg.object_name(start),
                "to": pkg.object_name(end),
                "dist": dist,
                "radius": rad,
                "height": ht,
                "flags": flags,
            })
    return specs


def cluster_lights(lights: List[dict], y_shift: float, min_dist: float = 3.2, max_lights: int = 64) -> List[dict]:
    """Keep the brightest well-spaced lights so GLES3 Compatibility stays fast and bright."""
    converted = []
    for lt in lights:
        pos = scene_pos_to_godot(lt["pos"], y_shift)
        converted.append({
            "pos": pos,
            "color": lt["color"],
            "intensity": lt["intensity"],
            "range": lt["range"],
            "kind": lt.get("kind", "point"),
        })
    # Sort brightest + largest range first
    converted.sort(key=lambda x: x["intensity"] * max(1.0, x["range"]), reverse=True)
    kept: List[dict] = []
    for lt in converted:
        p = lt["pos"]
        if any(
            (p[0] - k["pos"][0]) ** 2 + (p[1] - k["pos"][1]) ** 2 + (p[2] - k["pos"][2]) ** 2 < min_dist * min_dist
            for k in kept
        ):
            continue
        kept.append(lt)
        if len(kept) >= max_lights:
            break
    return kept


def convert_ut99_map(
    unr_path: str,
    out_dir: str,
    ut99_dir: str,
    uu_per_metre: float = DEFAULT_UU_PER_METRE,
    y_shift: Optional[float] = None,
) -> dict:
    import unreal2unity
    from unreal2unity import mesh, sound, texture, unr

    # Point map-convertor's search hints to the user's real UT99 install.
    texture._INSTALL_HINTS = (os.path.join(ut99_dir, "Textures"),)
    texture._SCRIPT_HINTS = (os.path.join(ut99_dir, "System"),)
    mesh.SCRIPT_HINTS = (os.path.join(ut99_dir, "System"),)
    sound.SOUND_HINTS = (os.path.join(ut99_dir, "Sounds"), os.path.join(ut99_dir, "Music"))

    raw_dir = os.path.join(out_dir, "raw")
    os.makedirs(raw_dir, exist_ok=True)
    scene = unreal2unity.convert_file(
        unr_path,
        raw_dir,
        uu_per_metre=uu_per_metre,
        unity_package=False,
        texture_dirs=[os.path.join(ut99_dir, "Textures")],
        script_dirs=[os.path.join(ut99_dir, "System")],
        sound_dirs=[os.path.join(ut99_dir, "Sounds"), os.path.join(ut99_dir, "Music")],
    )

    tex_dir = os.path.join(raw_dir, "textures")
    tex_sizes: Dict[str, Tuple[int, int]] = {}
    if os.path.isdir(tex_dir):
        for fn in os.listdir(tex_dir):
            if fn.lower().endswith(".png"):
                tex_sizes[fn[:-4]] = png_dimensions(os.path.join(tex_dir, fn))

    # Auto-determine y_shift from lowest PlayerStart / floor if not explicitly provided.
    if y_shift is None:
        ps_ys = [p["pos"][1] for p in scene.get("player_starts", [])]
        # Align the lowest main floor / PlayerStart around y=0..1m.
        min_ps_y = min(ps_ys) if ps_ys else -28.0
        y_shift = round(-min_ps_y + 1.0, 2)

    with open(unr_path, "rb") as fh:
        pkg = unr.Package(fh.read())

    scale = 1.0 / uu_per_metre
    bsp_surfaces, solid_tris, dropped_hidden = parse_compiled_bsp(pkg, scale, y_shift, tex_sizes)
    reach_specs = parse_reach_specs(pkg)

    # PlayerStarts (keep well-spaced subset >= 8.0m apart for Stooge Wars spawns, plus all raw)
    all_spawns = []
    for ps in scene.get("player_starts", []):
        pos = scene_pos_to_godot(ps["pos"], y_shift)
        # unreal yaw -> godot rotation.y
        yaw_rad = round(math.pi + math.radians(ps["yaw"]), 5)
        all_spawns.append({"pos": pos, "yaw": yaw_rad})

    spaced_spawns = []
    for sp in all_spawns:
        p = sp["pos"]
        if all(math.dist(p, q["pos"]) >= 8.0 for q in spaced_spawns):
            spaced_spawns.append(sp)

    # Teleporters linked by URL -> Tag
    raw_tps = scene.get("teleporters", [])
    by_tag = {t["tag"].lower(): t for t in raw_tps if t.get("tag")}
    teleporters = []
    for t in raw_tps:
        src_pos = scene_pos_to_godot(t["pos"], y_shift)
        entry = {
            "pos": src_pos,
            "tag": t.get("tag", ""),
            "url": t.get("url", ""),
        }
        dest = by_tag.get(t.get("url", "").lower())
        if dest:
            entry["target"] = scene_pos_to_godot(dest["pos"], y_shift)
        teleporters.append(entry)

    # Movers (twin elevators, etc.)
    movers = []
    for m in scene.get("movers", []):
        keys = []
        for k in m.get("keys", []):
            off = k["position"]
            keys.append([-off[0], off[1], off[2]])
        movers.append({
            "name": m["name"],
            "tag": m.get("tag", ""),
            "pos": scene_pos_to_godot(m["position"], y_shift),
            "keys": keys,
            "move_time": m.get("move_time", 1.75),
            "stay_open_time": m.get("stay_open_time", 4.0),
            "mesh_obj": f"raw/{m['mesh']}",
        })

    # Pickups mapped to Stooge Wars kinds
    pickups = []
    for pk in scene.get("pickups", []):
        cls_l = pk["class"].lower()
        kind = PICKUP_MAP.get(cls_l, "")
        if not kind:
            continue
        pickups.append({
            "ut99_class": pk["class"],
            "kind": kind,
            "pos": scene_pos_to_godot(pk["pos"], y_shift),
        })

    # Slime / gameplay zones
    zones = []
    for z in scene.get("zones", []):
        if not z.get("gameplay"):
            continue
        boxes = []
        for v in z.get("volumes", []):
            c = scene_pos_to_godot(v["center"], y_shift)
            sz = v["size"]
            boxes.append({
                "min": [round(c[0] - sz[0] * 0.5, 4), round(c[1] - sz[1] * 0.5, 4), round(c[2] - sz[2] * 0.5, 4)],
                "max": [round(c[0] + sz[0] * 0.5, 4), round(c[1] + sz[1] * 0.5, 4), round(c[2] + sz[2] * 0.5, 4)],
            })
        zones.append({
            "actor": z.get("actor"),
            "class": z.get("class"),
            "damage_per_sec": 35.0 if "slime" in (z.get("class") or "").lower() else 20.0,
            "boxes": boxes,
        })

    # Navigation nodes + verified ReachSpec edges
    nav_nodes = {}
    nav_meta = {}
    for n in scene.get("navigation", {}).get("nodes", []):
        pos = scene_pos_to_godot(n["pos"], y_shift)
        nav_nodes[n["name"]] = pos
        nav_meta[n["name"]] = n["class"]

    directed_edges = []
    seen_edges = set()
    for sp_edge in reach_specs:
        a, b = sp_edge["from"], sp_edge["to"]
        if a not in nav_nodes or b not in nav_nodes or a == b:
            continue
        pa, pb = nav_nodes[a], nav_nodes[b]
        dy = pb[1] - pa[1]
        ca, cb = nav_meta[a], nav_meta[b]
        flags = sp_edge["flags"]
        is_special = (flags == 32) and ("Lift" in ca or "Lift" in cb or ca == "Teleporter")
        # Keep walkable / small jumps / drop-downs / lift & teleporter special edges.
        # A climb taller than the bot can jump is dropped as a climb, but its reverse is a
        # UT-verified drop the bot can fall through — emit that instead of nothing, or whole
        # ledge clusters (Deck16's lift-bottom InventorySpots) disconnect from the graph.
        if is_special or (flags != 32 and dy <= 2.2):
            if (a, b) not in seen_edges:
                seen_edges.add((a, b))
                directed_edges.append({"from": a, "to": b, "flags": flags, "special": is_special})
        elif flags != 32 and dy > 2.2 and (b, a) not in seen_edges:
            seen_edges.add((b, a))
            directed_edges.append({"from": b, "to": a, "flags": flags, "special": False})

    # Teleporter ReachSpecs can read destination -> inlet (Deck16's does); orient every
    # teleporter special edge from the inlet (the actor with a URL/target) to its destination,
    # matching the teleporters list above, so bots route *through* teleporters the right way.
    def _nearest_node(pos: List[float]) -> Optional[str]:
        best_n, best_d = None, float("inf")
        for nid, npos in nav_nodes.items():
            d = math.dist(npos, pos)
            if d < best_d:
                best_n, best_d = nid, d
        return best_n

    for tp in teleporters:
        if "target" not in tp:
            continue
        inlet = _nearest_node(tp["pos"])
        dest = _nearest_node(tp["target"])
        if inlet is None or dest is None or inlet == dest:
            continue
        directed_edges = [e for e in directed_edges
                          if not (e["special"] and e["from"] == dest and e["to"] == inlet)]
        seen_edges.discard((dest, inlet))
        if (inlet, dest) not in seen_edges:
            seen_edges.add((inlet, dest))
            directed_edges.append({"from": inlet, "to": dest, "flags": 32, "special": True})

    # Ensure Teleporter nodes are reachable from nearby same-floor PathNodes/InventorySpots
    for tp_name, tp_cls in nav_meta.items():
        if tp_cls != "Teleporter":
            continue
        tp_pos = nav_nodes[tp_name]
        has_in = any(e["to"] == tp_name for e in directed_edges)
        if not has_in:
            # Link from the closest same-floor node within 8m
            best_n = None
            best_d = 8.0
            for nid, npos in nav_nodes.items():
                if nid == tp_name:
                    continue
                if abs(npos[1] - tp_pos[1]) < 1.5:
                    d = math.dist(npos, tp_pos)
                    if d < best_d:
                        best_d = d
                        best_n = nid
            if best_n:
                directed_edges.append({"from": best_n, "to": tp_name, "flags": 1, "special": False})

    # Compute world Y bounds for void_y
    ys = [solid_tris[i + 1] for i in range(0, len(solid_tris), 3)]
    min_y = min(ys) if ys else -10.0
    max_y = max(ys) if ys else 40.0

    godot_level = {
        "meta": {
            "title": scene["meta"]["title"],
            "author": scene["meta"]["author"],
            "source": scene["meta"]["source"],
            "converter": scene["meta"]["converter"],
            "uu_per_metre": uu_per_metre,
            "y_shift": y_shift,
            "min_y": round(min_y, 3),
            "max_y": round(max_y, 3),
            "void_y": round(min_y - 5.0, 2),
            "bsp_surfaces": len(bsp_surfaces),
            "bsp_solid_tris": len(solid_tris) // 9,
            "bsp_dropped_hidden": dropped_hidden,
            "textures_missing": scene["meta"].get("textures_missing", {}),
        },
        "surfaces": bsp_surfaces,
        "solid_collision_tris": solid_tris,
        "lights": cluster_lights(scene.get("lights", []), y_shift),
        "spawns": spaced_spawns,
        "all_spawns": all_spawns,
        "teleporters": teleporters,
        "movers": movers,
        "pickups": pickups,
        "zones": zones,
        "navigation": {
            "nodes": nav_nodes,
            "classes": nav_meta,
            "directed_edges": directed_edges,
        },
    }

    with open(os.path.join(out_dir, "godot_level.json"), "w", encoding="utf-8") as fh:
        json.dump(godot_level, fh)

    provenance = (
        f"Source Map: {os.path.basename(unr_path)}\n"
        f"Title: {scene['meta']['title']}\n"
        f"Author: {scene['meta']['author']}\n"
        f"Converter: {scene['meta']['converter']} + Stooge Wars BSP/ReachSpec extractor\n"
        f"Scale: {uu_per_metre} UU/m, Y shift: +{y_shift} m\n"
        f"Distribution Notice: Extracted locally from the user's own Unreal Tournament\n"
        f"installation for local testing only. Do NOT redistribute Epic Games / UT99 assets.\n"
    )
    with open(os.path.join(out_dir, "PROVENANCE.txt"), "w", encoding="utf-8") as fh:
        fh.write(provenance)

    return godot_level


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description="Convert a local UT99 .unr map to Godot intermediate data.")
    parser.add_argument("map_name", nargs="?", default="DM-Deck16][.unr",
                        help="Map filename in UT99/Maps or full path to .unr (default: DM-Deck16][.unr)")
    parser.add_argument("--ut99-dir", default=None, help="Path to local UT99 installation")
    parser.add_argument("--map-convertor-dir", default=None, help="Path to dreadscott87/map-convertor checkout")
    parser.add_argument("--out-dir", default=None, help="Output directory (default: <repo>/ut99_imported/dm_deck16)")
    parser.add_argument("--uu-per-metre", type=float, default=DEFAULT_UU_PER_METRE)
    parser.add_argument("--y-shift", type=float, default=28.20,
                        help="Vertical offset in metres applied after scaling (default: 28.20 for Deck16)")
    args = parser.parse_args(argv)

    find_unreal2unity(args.map_convertor_dir)
    ut99_dir = find_ut99_dir(args.ut99_dir)

    unr_path = args.map_name
    if not os.path.isfile(unr_path):
        candidate = os.path.join(ut99_dir, "Maps", args.map_name)
        if os.path.isfile(candidate):
            unr_path = candidate
        else:
            raise FileNotFoundError(f"Map not found: {args.map_name} (also checked {candidate})")

    repo_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    slug = "".join(c.lower() if c.isalnum() else "_" for c in os.path.splitext(os.path.basename(unr_path))[0]).strip("_")
    out_dir = args.out_dir or os.path.join(repo_root, "ut99_imported", slug)

    res = convert_ut99_map(unr_path, out_dir, ut99_dir, args.uu_per_metre, args.y_shift)
    m = res["meta"]
    print(f"Converted {m['source']} ({m['title']!r} by {m['author']}) -> {out_dir}")
    print(f"  BSP surfaces: {m['bsp_surfaces']}, solid tris: {m['bsp_solid_tris']}, hidden dropped: {m['bsp_dropped_hidden']}")
    print(f"  Lights (clustered): {len(res['lights'])}, Spawns: {len(res['spawns'])}/{len(res['all_spawns'])}, Pickups: {len(res['pickups'])}")
    print(f"  Movers: {len(res['movers'])}, Teleporters: {len(res['teleporters'])}, Slime zones: {len(res['zones'])}")
    print(f"  Nav nodes: {len(res['navigation']['nodes'])}, Directed edges: {len(res['navigation']['directed_edges'])}")
    print(f"  Vertical bounds: [{m['min_y']}, {m['max_y']}], void_y={m['void_y']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
