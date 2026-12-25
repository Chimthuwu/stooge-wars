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

# One merged mesh under construction: parallel vertex arrays plus 32-bit indices.
class Batch:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var indices := PackedInt32Array()
	var props: Array = []     # [record, first vertex, vertices, first index, indices]: destruction/

static var _art_batch_mats := {}

# The ArenaArt surface shader keys its skin on the tint colour, which gave the district one
# material per building tone. The static join carries that tint in the (unused) UV and UV2
# floats instead (see ArenaArt.CODE: piece_tint = vec3(UV.x, UV.y, UV2.x)), so every colour
# of a mode shares one skin with the tint still exact float32.
static func _art_batch_material(mat: ShaderMaterial) -> ShaderMaterial:
	var key := [mat.shader, mat.get_shader_parameter("mode"), mat.get_shader_parameter("variant"),
		mat.get_shader_parameter("theme_id"), mat.get_shader_parameter("has_roads"),
		mat.get_shader_parameter("road_map"), mat.get_shader_parameter("glow_street"), mat.get_shader_parameter("glow_under")]
	if _art_batch_mats.has(key):
		return _art_batch_mats[key]
	var batched := ShaderMaterial.new()
	batched.shader = mat.shader
	for uniform in mat.shader.get_shader_uniform_list():
		batched.set_shader_parameter(uniform.name, mat.get_shader_parameter(uniform.name))
	batched.set_shader_parameter("tint_vertex", true)
	_art_batch_mats[key] = batched
	return batched

# Everything that stands still is drawn in batches, by surface (whole map: the frustum test on a
# few 100 m batches cost hundreds of draw calls). Collision stays.
# Meshes wholly below the street go on their own render layer, which the sun skips: its shadows
# stop at a fixed distance, so it would otherwise light tunnels in patches that move with you.
const UNDERGROUND := 1 << 18

static func join_static(root: Node3D, _patch: float = 90.0, detail_shadows := true) -> void:
	BuildClock.begin("static mesh batches: join_static")
	var groups: Dictionary = {}
	for piece: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var mat: Material = piece.material_override
		if mat == null or piece.get_child_count() > 0 or not piece.visible or piece.mesh == null:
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
		var tint := Color(1, 1, 1, 1)
		var skin: Material = mat
		if mat is ShaderMaterial and mat.has_meta("art_tint"):
			tint = mat.get_meta("art_tint")
			skin = _art_batch_material(mat)
		var arrays: Array = piece.mesh.surface_get_arrays(0)
		if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
			continue
		var is_art: bool = skin != mat
		var has_tangents: bool = arrays[Mesh.ARRAY_TANGENT] != null
		# uv mode: 0 none, 1 the piece's own UVs, 2 the packed tint (art skins).
		var uv_mode := 2 if is_art else (1 if arrays[Mesh.ARRAY_TEX_UV] != null else 0)
		var key := [skin, under, shadow, has_tangents, uv_mode]
		if not groups.has(key):
			groups[key] = Batch.new()
		var batch: Batch = groups[key]
		var src_verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var count := src_verts.size()
		var offset := batch.verts.size()
		var basis := at.basis
		var origin := at.origin
		if basis.is_equal_approx(Basis.IDENTITY):
			if origin == Vector3.ZERO:
				batch.verts.append_array(src_verts)
			else:
				var placed := PackedVector3Array()
				placed.resize(count)
				for i in count:
					placed[i] = src_verts[i] + origin
				batch.verts.append_array(placed)
			batch.normals.append_array(arrays[Mesh.ARRAY_NORMAL])
		else:
			var src_normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var moved := PackedVector3Array()
			moved.resize(count)
			var turned := PackedVector3Array()
			turned.resize(count)
			for i in count:
				moved[i] = basis * src_verts[i] + origin
				turned[i] = (basis * src_normals[i]).normalized()
			batch.verts.append_array(moved)
			batch.normals.append_array(turned)
		if has_tangents:
			var src_tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
			var out_t := PackedFloat32Array()
			out_t.resize(count * 4)
			for i in count:
				var t := (basis * Vector3(src_tangents[i * 4], src_tangents[i * 4 + 1], src_tangents[i * 4 + 2])).normalized()
				out_t[i * 4] = t.x
				out_t[i * 4 + 1] = t.y
				out_t[i * 4 + 2] = t.z
				out_t[i * 4 + 3] = src_tangents[i * 4 + 3]
			batch.tangents.append_array(out_t)
		if uv_mode == 1:
			batch.uvs.append_array(arrays[Mesh.ARRAY_TEX_UV])
		elif uv_mode == 2:
			var pack := PackedVector2Array()
			pack.resize(count)
			pack.fill(Vector2(tint.r, tint.g))
			batch.uvs.append_array(pack)
			var pack2 := PackedVector2Array()
			pack2.resize(count)
			pack2.fill(Vector2(tint.b, 0.0))
			batch.uv2s.append_array(pack2)
		var src_index = arrays[Mesh.ARRAY_INDEX]
		var drawn: int = src_index.size() if src_index != null and not src_index.is_empty() else count
		if piece.has_meta("prop_record"):
			batch.props.append([piece.get_meta("prop_record"), offset, count, batch.indices.size(), drawn])
		for prop: Array in piece.get_meta("joined_props", []):
			batch.props.append([prop[0], offset + prop[1], prop[2], batch.indices.size() + prop[3], prop[4]])
		if src_index != null and not src_index.is_empty():
			if offset == 0:
				batch.indices.append_array(src_index)
			else:
				var shifted := PackedInt32Array()
				shifted.resize(src_index.size())
				for i in src_index.size():
					shifted[i] = src_index[i] + offset
				batch.indices.append_array(shifted)
		else:
			var seq := PackedInt32Array()
			seq.resize(count)
			for i in count:
				seq[i] = offset + i
			batch.indices.append_array(seq)
		piece.get_parent().remove_child(piece)
		piece.free()
	for key in groups:
		var batch: Batch = groups[key]
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = batch.verts
		arrays[Mesh.ARRAY_NORMAL] = batch.normals
		if key[3]:
			arrays[Mesh.ARRAY_TANGENT] = batch.tangents
		if key[4] > 0:
			arrays[Mesh.ARRAY_TEX_UV] = batch.uvs
		if key[4] == 2:
			arrays[Mesh.ARRAY_TEX_UV2] = batch.uv2s
		arrays[Mesh.ARRAY_INDEX] = batch.indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var node := MeshInstance3D.new()
		node.name = "Joined"
		node.mesh = mesh
		node.material_override = key[0]
		node.cast_shadow = key[2]
		if key[1]:
			node.layers = UNDERGROUND
		root.add_child(node)
		if not batch.props.is_empty():
			node.set_meta("joined_props", batch.props)
	BuildClock.end()
