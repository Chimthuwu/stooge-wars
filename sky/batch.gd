extends RefCounted
# Draws still pieces that look alike as one batch each: the same picture for far fewer
# draw calls. Only looks are touched; bodies and shapes stay. Left alone: anything that
# moves on its own, is hidden, has children, a script or a listener, and anything in `keep`.
# Flat colours share one material and carry their colour per piece.

static var unit: BoxMesh
static var flat: Array = []   # [unshaded, lit], coloured per instance

static func merge(root: Node3D, keep: Array = []) -> void:
	var groups: Dictionary = {}
	_gather(root, Transform3D.IDENTITY, keep, groups)
	for key in groups:
		_make(root, key, groups[key])

static func _make(root: Node3D, key: Array, list: Array) -> MultiMesh:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = key[1] in flat
	many.mesh = key[0]
	many.instance_count = list.size()
	for i in list.size():
		many.set_instance_transform(i, list[i][0])
		if many.use_colors:
			many.set_instance_color(i, list[i][1])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = key[1]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)
	return many

static func _gather(node: Node3D, to_root: Transform3D, keep: Array, groups: Dictionary) -> void:
	for child in node.get_children():
		if not child is Node3D or child in keep or not child.visible or child.has_meta("whole"):
			continue
		if child is AnimatableBody3D or child is CharacterBody3D or child.has_meta("path") or child.get_script():
			# The climb has a script of its own, but its still pieces are as still as any.
			if not child.has_method("lowest_over"):
				continue
		var here: Transform3D = to_root * child.transform
		if child.get_child_count() > 0:
			_gather(child, here, keep, groups)
			continue
		if _add(child, here, groups):
			node.remove_child(child)
			child.queue_free()

# Puts one mesh into its group; false if it has to stay as it is.
static func _add(piece: Node3D, here: Transform3D, groups: Dictionary) -> bool:
	if piece.get_class() != "MeshInstance3D" or not piece.mesh or not piece.material_override:
		return false
	if piece.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or not piece.tree_exiting.get_connections().is_empty():
		return false
	var mesh: Mesh = piece.mesh
	var material: Material = piece.material_override
	var colour := Color.WHITE
	var stretch := false
	if material is StandardMaterial3D:
		stretch = true
		var kind := _flat_kind(material)
		if kind >= 0:
			colour = material.albedo_color
			material = flat[kind]
	elif material is ShaderMaterial and material.shader.code.contains("uniform float sway"):
		# A trip material that neither sways nor jitters does not care about the shape.
		stretch = material.get_shader_parameter("sway") == 0.0 and material.get_shader_parameter("jitter") == 0.0
	var places: Array = [here]
	if stretch and (mesh is BoxMesh or mesh.has_meta("boxes")):
		if mesh is BoxMesh:
			places = [here * Transform3D(Basis.from_scale(mesh.size), Vector3.ZERO)]
		else:
			places = mesh.get_meta("boxes").map(func(box: Transform3D): return here * box)
		if not unit:
			unit = BoxMesh.new()
		mesh = unit
	var key := [mesh, material]
	if not groups.has(key):
		groups[key] = []
	for place in places:
		groups[key].append([place, colour])
	return true

# 0 plain unshaded colour, 1 plain matte colour, -1 anything more than that.
static func _flat_kind(material: StandardMaterial3D) -> int:
	if material.albedo_texture or material.vertex_color_use_as_albedo or material.emission_enabled \
			or material.disable_fog or material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED \
			or material.cull_mode != BaseMaterial3D.CULL_BACK or material.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
		return -1
	var unshaded := material.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED
	if not unshaded and (material.roughness != 1.0 or material.metallic != 0.0):
		return -1
	if flat.is_empty():
		for i in 2:
			var made := StandardMaterial3D.new()
			made.vertex_color_use_as_albedo = true
			made.vertex_color_is_srgb = true
			made.roughness = 1.0
			if i == 0:
				made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			flat.append(made)
	return 0 if unshaded else 1

# The same for pieces carried by moving bodies: batched under `root` (at the origin) and
# moved along by follow() after the bodies have moved.
static func carry(root: Node3D, bodies: Array) -> Array:
	var groups: Dictionary = {}
	var owners: Dictionary = {}
	for body in bodies:
		for child in body.get_children():
			var before: Dictionary = {}
			for key in groups:
				before[key] = groups[key].size()
			if not _add(child, child.transform, groups):
				continue
			for key in groups:
				for i in range(before.get(key, 0), groups[key].size()):
					if not owners.has(key):
						owners[key] = []
					owners[key].append([body, groups[key][i][0]])
			body.remove_child(child)
			child.queue_free()
	var carried: Array = []
	for key in groups:
		var many := _make(root, key, groups[key])
		# They move, so the box that culls them is set wide once and left.
		var bounds := AABB(owners[key][0][0].position, Vector3.ZERO)
		for entry in owners[key]:
			bounds = bounds.expand(entry[0].position)
		many.custom_aabb = bounds.grow(24.0)
		carried.append([many, owners[key]])
	follow(carried)
	return carried

static func follow(carried: Array) -> void:
	for batch in carried:
		for i in batch[1].size():
			var entry: Array = batch[1][i]
			batch[0].set_instance_transform(i, entry[0].transform * entry[1])
