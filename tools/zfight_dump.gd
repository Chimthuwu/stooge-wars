extends SceneTree
# Every visible triangle of a map, for tools/zfight_find.py to look for two surfaces in one place.
# Needs a window: headless, Godot keeps no places for what is drawn in numbers (MultiMesh).
#   MAP=8 godot --screen 1 --path . --script res://tools/zfight_dump.gd -- <out file>
const Seams := preload("res://seams.gd")
var game
var box: PackedFloat64Array = []     # BOX=x,y,z,half: only what is in there
var going := false
var ids := {}
var names: PackedStringArray = []
var tris := PackedFloat32Array()
var tags := PackedInt32Array()
var LEAST := float(OS.get_environment("LEAST")) if OS.has_environment("LEAST") else 0.02               # square metres: smaller than this nobody sees it
const MOST := 9000000
func _initialize() -> void:
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
func _process(_d: float) -> bool:
	if not going and not game.warming and game.game_state == "title":
		going = true
		_run()
	return false
func _run() -> void:
	if OS.get_environment("BOX") != "": box = OS.get_environment("BOX").split_floats(",")     # four numbers a box, as many as you like
	game.mp.bot_count = 0
	game.arena_choice = int(OS.get_environment("MAP"))
	game.mp.refresh()
	game._build_arena()
	game._start_match()
	while game.game_state != "playing" or game.warming: await process_frame
	for i in 30: await process_frame
	_walk(root, true)
	var out := OS.get_cmdline_user_args()[0]
	var f := FileAccess.open(out + ".tri", FileAccess.WRITE)
	f.store_buffer(tris.to_byte_array())
	f = FileAccess.open(out + ".tag", FileAccess.WRITE)
	f.store_buffer(tags.to_byte_array())
	f = FileAccess.open(out + ".txt", FileAccess.WRITE)
	f.store_string("\n".join(names))
	print("DUMP map ", game.arena_choice, " triangles ", tags.size(), " surfaces ", names.size())
	quit()
func _walk(node: Node, seen: bool) -> void:
	if node is GeometryInstance3D and node.visibility_range_begin > 0.0: return       # the plain version, shown from afar
	if node is CanvasItem or node is Camera3D or node is SubViewport or node == game.player: return
	if node is Node3D and not node.visible: seen = false
	if seen:
		if node is MeshInstance3D and node.mesh: _mesh(node, node.mesh, [node.global_transform])
		elif node is MultiMeshInstance3D and node.multimesh and node.multimesh.mesh:
			var many: MultiMesh = node.multimesh
			if many.transform_format == MultiMesh.TRANSFORM_3D:
				var at: Array = []
				var count: int = many.visible_instance_count if many.visible_instance_count >= 0 else many.instance_count
				var b := many.buffer           # empty without a window: see the top
				var each: int = b.size() / maxi(1, many.instance_count)
				for i in (count if each >= 12 else 0):
					var o := i * each
					at.append(node.global_transform * Transform3D(Vector3(b[o], b[o + 4], b[o + 8]), Vector3(b[o + 1], b[o + 5], b[o + 9]), Vector3(b[o + 2], b[o + 6], b[o + 10]), Vector3(b[o + 3], b[o + 7], b[o + 11])))
				_mesh(node, many.mesh, at)
	for child in node.get_children(): _walk(child, seen)
func _mesh(node: GeometryInstance3D, mesh: Mesh, places: Array) -> void:
	for s in mesh.get_surface_count():
		if tags.size() > MOST: return
		if mesh is ArrayMesh and mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES: continue
		var look := Seams.look_of(node, mesh, s)
		# The paving of the platformer: its ground is cut out where a stone lies (Lotus._loose).
		if look is ShaderMaterial and look.shader and look.shader.code.contains("uniform sampler2D loose"): continue
		# What is seen through does not fight the same way: it blends.
		if look is BaseMaterial3D and look.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS]: continue
		if look is ShaderMaterial and look.shader and (look.shader.code.contains("blend_add") or look.shader.code.contains("ALPHA =")): continue
		var data := mesh.surface_get_arrays(s)
		if data.is_empty() or data[Mesh.ARRAY_VERTEX] == null: continue
		var v: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var index = data[Mesh.ARRAY_INDEX]
		var n: int = index.size() if index else v.size()
		var both := 0
		if look is BaseMaterial3D and look.cull_mode == BaseMaterial3D.CULL_DISABLED: both = 1
		if look is ShaderMaterial and look.shader and look.shader.code.contains("cull_disabled"): both = 1
		# One that is stretched cannot be grown evenly: it has to be the lower of two.
		var stretched := false
		if look is BaseMaterial3D:
			for at: Transform3D in places.slice(0, 50):
				if (at.basis.get_scale() - Vector3.ONE).abs().max_axis_index() >= 0 and (at.basis.get_scale() - Vector3.ONE).length() > 3.0: stretched = true
		var key := "%s|%s|%d|%d" % [node.get_path(), Seams.key(look).replace("|", " "), both, int(Seams.can(look) and not stretched)]
		if not ids.has(key):
			ids[key] = names.size()
			names.append(key)
		var id: int = ids[key]
		var ball := mesh.get_aabb()
		for at: Transform3D in places:
			if not box.is_empty():
				var near: AABB = at * ball
				var inside := false
				for q in range(0, box.size(), 4): if near.intersects(AABB(Vector3(box[q], box[q + 1], box[q + 2]) - Vector3.ONE * box[q + 3], Vector3.ONE * box[q + 3] * 2.0)): inside = true
				if not inside: continue
			for i in range(0, n - 2, 3):
				var a := at * (v[index[i]] if index else v[i])
				var b := at * (v[index[i + 1]] if index else v[i + 1])
				var c := at * (v[index[i + 2]] if index else v[i + 2])
				if (b - a).cross(c - a).length() < LEAST * 2.0: continue
				tris.append_array([a.x, a.y, a.z, b.x, b.y, b.z, c.x, c.y, c.z])
				tags.append(id)
