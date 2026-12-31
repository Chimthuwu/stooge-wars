extends SceneTree
# Every player character as a .glb that opens in Blender or any other 3D program: the ten bodies, the
# bots' line-up, the owner's saved characters, and heads, hair and backs as separate pieces.
#   godot --screen 1 --path . --script res://tools/export_fighters.gd -- <output folder> [settings.cfg]
# It needs a window: without a renderer meshes have no data. The game draws the skin, cloth and hair with
# its own shaders; other programs get the same colours from a small picture of flat colours, packed inside each file.
const Fighter = preload("res://fighter.gd")
const BODIES := [[0, 0, 1, 6, 12, 0, 0], [1, 4, 0, 4, 13, 3, 0], [2, 7, 5, 3, 11, 1, 0], [3, 2, 6, 14, 13, 5, 0], [4, 3, 2, 1, 4, 9, 0],
	[5, 10, 3, 5, 14, 0, 0], [6, 9, 5, 4, 12, 3, 0], [7, 12, 2, 8, 14, 1, 0], [8, 11, 1, 7, 13, 2, 0], [9, 9, 6, 10, 14, 0, 0]]
var out := ""
var made := 0
var bad := 0
var shots: Array = []

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0].replace("\\", "/")
	await process_frame
	for i in BODIES.size(): _save("1 Bodies", "%02d %s" % [i + 1, Fighter.BODIES[i]], BODIES[i])
	for i in 10: _save("2 Bots", "Bot %02d %s" % [i + 1, Fighter.BODIES[Fighter.bot_look(i)[0]]], Fighter.bot_look(i))
	if args.size() > 1:
		var file := ConfigFile.new()
		if file.load(args[1]) == OK:
			_save("3 Your characters", "Current", file.get_value("look", "fighter", Fighter.default_look()))
			var n := 0
			for entry in file.get_value("look", "saved", []):
				if not (entry is Dictionary and entry.get("look") is Array): continue
				n += 1
				_save("3 Your characters", "%02d %s" % [n, str(entry.get("name", "")).validate_filename()], entry.look)
	for i in Fighter.HEADS.size(): _save("4 Pieces/Heads", Fighter.HEADS[i], _with({0: 7 if i > 8 else 0, 1: i}), "head")
	for i in range(1, Fighter.HAIRS.size()): _save("4 Pieces/Hair", Fighter.HAIRS[i], _with({0: 7, 1: 13, 8: i, 9: i % 8}), "hair")
	for i in Fighter.BACKS.size():
		if Fighter.BACKS[i] != "NOTHING": _save("4 Pieces/Backs", Fighter.BACKS[i], _with({2: i}), "back")
	await _pictures()
	print("RESULT export_fighters passed=%d failed=%d" % [made, bad])
	quit(1 if bad else 0)

func _with(set_: Dictionary) -> Array:
	var look: Array = Fighter.default_look()
	for k in set_: look[k] = set_[k]
	return look

func _save(folder: String, title: String, look_in: Array, only := "") -> void:
	var look: Array = Fighter.clean(look_in)
	if Fighter.is_feminine(look[0]):      # everybody leaves the house dressed
		for slot in [[16, 11], [17, 8]]:
			if look[slot[0]] == slot[1]:
				look[slot[0]] = 0
				print("INFO dressed ", folder, "/", title)
	var rig := Node3D.new()
	rig.name = title.replace(" ", "_")
	root.add_child(rig)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Fighter.glow_of(look)
	paint.emission_enabled = true
	paint.emission = paint.albedo_color
	var parts: Dictionary = Fighter.build(rig, look, paint)
	var keep: Node = {"head": parts.head, "hair": parts.hair}.get(only)
	for node: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		if only != "" and not (str(node.name).begins_with("back") if only == "back" else keep.is_ancestor_of(node)) or only == "" and str(node.name).begins_with("gun"):
			node.get_parent().remove_child(node)
			node.free()
			continue
		node.mesh = _plain(node.mesh, node.material_override)
		node.material_override = null
	if parts.anatomy != null and only == "": _bones(rig, parts)
	_own(rig, rig)
	var dir := out.path_join(folder)
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join(title + ".glb")
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var ok := doc.append_from_scene(rig, state) == OK and doc.write_to_filesystem(state, path) == OK
	made += int(ok)
	bad += int(not ok)
	rig.free()
	if only == "": shots.append(path)

func _own(node: Node, top: Node) -> void:
	for child in node.get_children():
		child.owner = top
		_own(child, top)

# The five feminine bodies bend at bones: each bone rests at its joint, and the head, hands and boots hang from them.
func _bones(rig: Node3D, parts: Dictionary) -> void:
	var skeleton: Skeleton3D = parts.anatomy.get_parent()
	var body: MeshInstance3D = parts.anatomy
	var from := skeleton.position
	skeleton.position = Vector3.ZERO
	var at := {}
	for i in skeleton.get_bone_count():
		var pose := skeleton.get_bone_pose(i)
		pose.origin += from
		skeleton.set_bone_rest(i, pose)
		skeleton.set_bone_pose(i, pose)
		at[skeleton.get_bone_name(i)] = i
	body.skeleton = NodePath("..")
	var hang := {"torso": [parts.head] + parts.torso.get_children().filter(func(c): return c is MeshInstance3D), "hips": [parts.tail],
		"l_elbow": [parts.l_elbow], "r_elbow": [parts.r_elbow], "l_knee": [parts.l_foot], "r_knee": [parts.r_foot]}
	for bone: String in hang:
		var hook := BoneAttachment3D.new()
		hook.name = bone + "_parts"
		skeleton.add_child(hook)
		hook.bone_name = bone
		hook.global_transform = skeleton.global_transform * skeleton.get_bone_global_pose(at[bone])
		for node: Node3D in hang[bone]: node.reparent(hook, true)
	for child in rig.get_children():
		if child != skeleton:
			rig.remove_child(child)
			child.free()

func _plain(mesh: Mesh, material: Material) -> ArrayMesh:
	var result := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var m := StandardMaterial3D.new()
		m.roughness = 0.6
		if material is StandardMaterial3D and material.emission_enabled and not material.vertex_color_use_as_albedo:
			m.albedo_color = material.albedo_color
			m.emission_enabled = true
			m.emission = material.emission
			m.resource_name = "Glow"
			a[Mesh.ARRAY_COLOR] = null
		else:
			m.resource_name = "Body"
			m.albedo_texture = _flatten(a)
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		a[Mesh.ARRAY_TANGENT] = null
		a[Mesh.ARRAY_TEX_UV2] = null
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, mesh.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		result.surface_set_material(s, m)
	return result

# Colours written on the corners become one square each in a picture, and every triangle looks at its own.
func _flatten(a: Array) -> ImageTexture:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	var wide := {}
	for k in [Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
		if a[k] != null: wide[k] = a[k].size() / v.size()
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var spots: Array = []
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var shades := {}
	for t in range(0, index.size() - 2, 3):
		var mix := Color(0, 0, 0)
		for k in 3: mix += (c[index[t + k]] if not c.is_empty() else Color.WHITE) / 3.0
		var key := Vector3i((Vector3(mix.r, mix.g, mix.b).clamp(Vector3.ZERO, Vector3.ONE) * 51.0).round())
		if not shades.has(key): shades[key] = shades.size()
		for k in 3:
			var i := index[t + k]
			points.append(v[i])
			normals.append(a[Mesh.ARRAY_NORMAL][i])
			spots.append(shades[key])
			if wide.has(Mesh.ARRAY_BONES):
				for q in wide[Mesh.ARRAY_BONES]:
					bones.append(a[Mesh.ARRAY_BONES][i * wide[Mesh.ARRAY_BONES] + q])
					weights.append(a[Mesh.ARRAY_WEIGHTS][i * wide[Mesh.ARRAY_WEIGHTS] + q])
	var side := maxi(1, ceili(sqrt(shades.size())))
	var picture := Image.create(side * 4, side * 4, false, Image.FORMAT_RGB8)
	for key: Vector3i in shades: picture.fill_rect(Rect2i(shades[key] % side * 4, shades[key] / side * 4, 4, 4), Color(key.x / 51.0, key.y / 51.0, key.z / 51.0))
	var uvs := PackedVector2Array()
	for n: int in spots: uvs.append(Vector2(n % side + 0.5, n / side + 0.5) / side)
	a[Mesh.ARRAY_VERTEX] = points
	a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_TEX_UV] = uvs
	a[Mesh.ARRAY_COLOR] = null
	a[Mesh.ARRAY_INDEX] = null
	if wide.has(Mesh.ARRAY_BONES):
		a[Mesh.ARRAY_BONES] = bones
		a[Mesh.ARRAY_WEIGHTS] = weights
	return ImageTexture.create_from_image(picture)

# The finished files, opened again and photographed, so what is in the picture is what is on the disk.
func _pictures() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color(0.32, 0.34, 0.38)
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color(0.7, 0.72, 0.8)
	stage.add_child(sky)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 150, 0)
	stage.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	stage.add_child(cam)
	cam.current = true
	root.size = Vector2i(1280, 720)
	var rows := ceili(shots.size() / 10.0)
	cam.size = rows * 2.5
	cam.position = Vector3(0, rows * 1.25 - 0.2, -20)
	cam.rotation.y = PI
	for i in shots.size():
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(shots[i], state) != OK:
			bad += 1
			continue
		var node: Node3D = doc.generate_scene(state)
		var at := Node3D.new()
		at.position = Vector3((4.5 - i % 10) * 1.32, (rows - 1 - i / 10) * 2.5, 0)
		at.rotation.y = 0.35
		stage.add_child(at)
		at.add_child(node)
	for f in 12: await process_frame
	root.get_texture().get_image().save_png(out.path_join("Preview.png"))
