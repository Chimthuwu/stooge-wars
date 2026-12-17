extends RefCounted
# Shared bookkeeping for the authored vehicle arenas (Blackwater Lock, Vice District): collects the
# spawns, pickups, graphs and registered flights while a map is built from boxes.

const Builder := preload("res://arena_builder.gd")

var root: Node3D
var spawns: Array = []
var pickups: Array = []
var spots: Array = []
var ramps: Array = []
var stairs: Array = []
var nav: Dictionary = {}
var edges: Array = []
var vnodes: Dictionary = {}
var vedges: Array = []
var vspawns: Array = []
var n := 0
var mats := {}

func m(color: Color, metallic: float = 0.1, rough: float = 0.85, glow: float = 0.0) -> StandardMaterial3D:
	var key := [color, metallic, rough, glow]
	if not mats.has(key):
		mats[key] = Builder.create_material(color, metallic, rough, color if glow > 0.0 else Color.BLACK, glow)
	return mats[key]

# A solid box from two corners.
func box(xa: float, xb: float, za: float, zb: float, ya: float, yb: float, mat: StandardMaterial3D) -> void:
	var x0 := minf(xa, xb)
	var x1 := maxf(xa, xb)
	var z0 := minf(za, zb)
	var z1 := maxf(za, zb)
	var y0 := minf(ya, yb)
	var y1 := maxf(ya, yb)
	n += 1
	Builder.add_box(root, "Box%d" % n, Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0, y1 - y0, z1 - z0), mat)

# The same, without collision.
func trim(xa: float, xb: float, za: float, zb: float, ya: float, yb: float, mat: StandardMaterial3D) -> void:
	var x0 := minf(xa, xb)
	var x1 := maxf(xa, xb)
	var z0 := minf(za, zb)
	var z1 := maxf(za, zb)
	var y0 := minf(ya, yb)
	var y1 := maxf(ya, yb)
	n += 1
	Builder.add_detail(root, "Trim%d" % n, Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0, y1 - y0, z1 - z0), mat)

# Four walls and a roof with one door gap in side "n", "s", "e" or "w" (centre c, width w).
func room(x0: float, x1: float, z0: float, z1: float, h: float, side: String, c: float, w: float, mat: StandardMaterial3D, y0: float = 0.0) -> void:
	var t := 0.6
	var gap := func(s: String) -> Array:
		return [{"lo": c - w * 0.5, "hi": c + w * 0.5, "top": y0 + 3.2}] if s == side else []
	Builder.add_wall(root, "RoomN", "z", z0, z0 + t, x0, x1, y0, y0 + h, gap.call("n"), mat)
	Builder.add_wall(root, "RoomS", "z", z1 - t, z1, x0, x1, y0, y0 + h, gap.call("s"), mat)
	Builder.add_wall(root, "RoomW", "x", x0, x0 + t, z0, z1, y0, y0 + h, gap.call("w"), mat)
	Builder.add_wall(root, "RoomE", "x", x1 - t, x1, z0, z1, y0, y0 + h, gap.call("e"), mat)
	box(x0, x1, z0, z1, y0 + h, y0 + h + 0.4, mat)

func flight(label: String, bottom: Vector3, top: Vector3, width: float, mat: StandardMaterial3D) -> void:
	Builder.add_stairs(root, label, bottom, top, width, mat)
	stairs.append({"entry": bottom, "landing": top})

func ramp_x(label: String, foot: Vector3, top: Vector3, width: float, mat: StandardMaterial3D) -> void:
	Builder.add_ramp_x(root, label, foot, top, width, mat)
	ramps.append({"entry": foot, "landing": top})

func node(id: String, at: Vector3) -> void:
	nav[id] = at

func chain(ids: Array) -> void:
	for i in ids.size() - 1:
		edges.append([ids[i], ids[i + 1]])

func vnode(id: String, at: Vector3) -> void:
	vnodes[id] = at

func vchain(ids: Array) -> void:
	for i in ids.size() - 1:
		vedges.append([ids[i], ids[i + 1]])

func info(void_y: float, extra: Dictionary = {}) -> Dictionary:
	var d := {
		"player_spawn": spawns[0], "bot_spawn": spawns[1], "spawn_points": spawns,
		"gravity": 15.0, "jump": 7.6, "air_jump": 7.6,
		"dodge_speed": 10.0, "dodge_time": 0.20, "dodge_cooldown": 0.8,
		"jump_pads": [], "ramps": ramps, "stairs": stairs, "pickups": pickups,
		"portal_spot": spots[0], "weapon_spots": spots,
		"nav_reach": 1.6, "nav_replan": 0.5, "nav_nodes": nav, "nav_edges": edges,
		"strict_nav_graph": true, "void_y": void_y,
		"bot_speed": 5.6, "bot_strafe_speed": 6.4,
		"vehicle_spawns": vspawns, "vehicle_nodes": vnodes, "vehicle_edges": vedges,
		"vehicle_jumps": [], "vehicle_respawn": 20.0, "large": true, "road_only": true,
	}
	d.merge(extra, true)
	return d
