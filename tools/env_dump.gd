extends SceneTree
# Writes everything a map draws to one binary, for tools/env_audit.py to look for things that hang in
# the air, paint with no wall behind it and people who are not on their floor or seat.
#   ONLY=12 godot --headless --path . --script res://tools/env_dump.gd -- <folder>
# Diagnostic, not a test.

var game: Node
var maps: Array = []
var at := -1
var wait := 0
var out := ""

func _initialize() -> void:
	out = OS.get_cmdline_user_args()[0]
	for id in OS.get_environment("ONLY").split(",", false):
		maps.append(int(id))
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)

func _process(_delta: float) -> bool:
	if game.warming:
		return false
	if wait > 0:
		wait -= 1
		return false
	if at >= 0:
		_dump(maps[at])
	at += 1
	if at >= maps.size():
		quit()
		return true
	game.arena_choice = maps[at]
	game.mp.bot_count = 0
	game.game_state = "title"
	game._build_arena()
	game.game_state = "playing"
	wait = 90
	return false

static func moving(node: Node, top: Node) -> String:
	var up := node
	while up != null and up != top:
		if up is AnimatableBody3D or up is CharacterBody3D or up.is_in_group("civilians"):
			return str(top.get_path_to(up))
		up = up.get_parent()
	return ""

func _dump(map: int) -> void:
	var top: Node3D = game.arena_root
	var file := FileAccess.open("%s/map_%d.bin" % [out, map], FileAccess.WRITE)
	var parts: Array = []
	for piece: GeometryInstance3D in top.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = null
		var places: Array = []
		if piece is MeshInstance3D and piece.mesh != null:
			mesh = piece.mesh
			places = [piece.global_transform]
		elif piece is MultiMeshInstance3D and piece.multimesh != null and piece.multimesh.mesh != null:
			mesh = piece.multimesh.mesh
			for i in mini(piece.multimesh.instance_count, 4000):
				places.append(piece.global_transform * piece.multimesh.get_instance_transform(i))
		if mesh == null:
			continue
		var art := piece.name.begins_with("Art") or piece.name.begins_with("@MeshInstance3D") and piece.mesh is QuadMesh if piece is MeshInstance3D else false
		for s in mesh.get_surface_count():
			var arrays: Array = mesh.surface_get_arrays(s)
			if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
				continue
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var index = arrays[Mesh.ARRAY_INDEX]
			for place: Transform3D in places:
				var world: PackedVector3Array = place * verts
				var ids: PackedInt32Array = index if index != null and not index.is_empty() else PackedInt32Array(range(world.size()))
				var skin: Material = piece.material_override if piece.material_override else mesh.surface_get_material(s)
				var tint := ""
				if skin is BaseMaterial3D:
					tint = skin.albedo_color.to_html() + ("" if skin.albedo_texture == null else " " + skin.albedo_texture.resource_path.get_file())
				elif skin is ShaderMaterial and skin.shader:
					tint = "shader " + skin.shader.resource_path.get_file()
				parts.append({"name": str(top.get_path_to(piece)), "moving": moving(piece, top), "art": art, "skin": tint,
					"seen": piece.is_visible_in_tree(), "v": world.size(), "i": ids.size(), "at": file.get_position()})
				file.store_buffer(world.to_byte_array())
				file.store_buffer(ids.to_byte_array())
	file.close()
	var people: Array = []
	for crowd in get_nodes_in_group("civilians"):
		if not top.is_ancestor_of(crowd):
			continue
		for p in crowd.people:
			var w: Transform3D = p.get_parent().global_transform
			var q: Vector3 = w * p.home
			var a: Vector3 = w * p.a
			var b: Vector3 = w * p.b
			people.append({"n": p.number, "role": p.role, "at": [q.x, q.y, q.z], "a": [a.x, a.y, a.z], "b": [b.x, b.y, b.z],
				"yaw": p.facing + w.basis.get_euler().y, "seat": (w * Vector3(0, p.seat_height, 0)).y, "stool": p.stool, "crowd": str(top.get_path_to(crowd)),
				"path": str(top.get_path_to(p))})
	var info: Dictionary = game.arena_info
	var items: Array = []
	for item in info.get("pickups", []):
		items.append([item.kind, item.pos.x, item.pos.y, item.pos.z])
	for spot: Vector3 in info.get("spawn_points", []):
		items.append(["spawn", spot.x, spot.y, spot.z])
	for spot: Vector3 in info.get("weapon_spots", []):
		items.append(["spot", spot.x, spot.y, spot.z])
	var json := FileAccess.open("%s/map_%d.json" % [out, map], FileAccess.WRITE)
	json.store_string(JSON.stringify({"parts": parts, "people": people, "items": items}))
	json.close()
	print("DUMP %d: %d parts, %d people" % [map, parts.size(), people.size()])
