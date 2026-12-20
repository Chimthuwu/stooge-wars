extends RefCounted
# Shared bookkeeping for the authored vehicle arenas (Blackwater Lock, Vice District): collects the
# spawns, pickups, graphs and registered flights while a map is built from boxes.

const Builder := preload("res://arena_builder.gd")
const BuildClock := preload("res://build_clock.gd")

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

# Local X runs across the wall, Y up, positive Z out towards the viewer.
# Keep these pieces at the root so the map's static join can batch them.
class Facade:
	var root: Node3D
	var frame: Transform3D

	func _init(parent: Node3D, origin: Vector3, yaw: float = 0.0) -> void:
		root = parent
		frame = Transform3D(Basis(Vector3.UP, yaw), origin)

	func panel(x: float, y: float, z: float, w: float, h: float, depth: float, mat: StandardMaterial3D, roll: float = 0.0) -> void:
		var piece := Builder.add_detail(root, "Panel", frame * Vector3(x, y, z), Vector3(w, h, depth), mat)
		piece.basis = frame.basis * Basis(Vector3.BACK, roll)

	func sign_text(text: String, at: Vector3, height: float, color: Color) -> void:
		var label := Label3D.new()
		label.text = text
		label.font_size = 96
		label.pixel_size = height / label.font_size
		label.modulate = color
		label.outline_size = 4
		label.double_sided = false
		label.transform = frame.translated_local(at)
		label.visibility_range_end = 150.0 * height
		root.add_child(label)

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

static func road_segments(nodes: Dictionary, edges: Array) -> PackedVector4Array:
	var roads := PackedVector4Array()
	for e in edges:
		var a: Vector3 = nodes[e[0]]
		var b: Vector3 = nodes[e[1]]
		if a.y > 0.0 and b.y > 0.0:
			roads.append(Vector4(a.x, a.z, b.x, b.z))
	return roads

# Everything that stands still is drawn in batches, by surface and by patch. Collision stays.
# Meshes wholly below the street go on their own render layer, which the sun skips: its shadows
# stop at a fixed distance, so it would otherwise light tunnels in patches that move with you.
const UNDERGROUND := 1 << 18

static func join_static(root: Node3D, patch: float = 90.0, detail_shadows := true) -> void:
	BuildClock.begin("static mesh batches: join_static")
	var groups: Dictionary = {}
	for piece: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var mat: Material = piece.material_override
		if mat == null or piece.get_child_count() > 0 or not piece.visible:
			continue
		# Carriages and civilian rigs move after the arena has been built.
		var ancestor := piece.get_parent()
		var moving := false
		while ancestor != root and ancestor != null:
			if ancestor is AnimatableBody3D or ancestor is CharacterBody3D or ancestor.is_in_group("civilians"):
				moving = true
				break
			ancestor = ancestor.get_parent()
		if moving:
			continue
		if mat is StandardMaterial3D and mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var at := piece.transform
		var up: Node = piece.get_parent()
		while up != root:
			at = (up as Node3D).transform * at
			up = up.get_parent()
		var span: AABB = at * piece.mesh.get_aabb()
		var under := span.end.y <= 0.05 and span.get_center().y < -1.5
		# In the night city, collision geometry still casts architectural shadows.
		# Non-solid trim has hundreds of small coplanar details that do not need a shadow pass.
		var shadow := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if not detail_shadows:
			shadow = piece.cast_shadow if piece.get_parent() is StaticBody3D else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var key := [floori(at.origin.x / patch), floori(at.origin.z / patch), mat, under, shadow]
		if not groups.has(key):
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[key] = tool
		groups[key].append_from(piece.mesh, 0, at)
		piece.get_parent().remove_child(piece)
		piece.free()
	for key in groups:
		var node := MeshInstance3D.new()
		node.name = "Joined"
		node.mesh = groups[key].commit()
		node.material_override = key[2]
		node.cast_shadow = key[4]
		if key[3]:
			node.layers = UNDERGROUND
		root.add_child(node)
	BuildClock.end()
