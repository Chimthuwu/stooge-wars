extends SceneTree
# Second step after tools/bake_zombies.gd, over every zombie in zombie_art/:
#   levels of detail   the pack ships one 12,000-vertex mesh per zombie, too heavy for a horde
#   rest positions     in CUSTOM0, for the blood on it
#   parts              the head, arms and legs cut out of the body as meshes of their own, about the
#                      joint they come off at, for what is left on the ground when one is shot away
#                      (zombie_art/parts/<model>.res, "parts" meta; no textures are copied)
#   godot_console --headless --path . --script res://tools/zombie_parts.gd [-- zombie_cop ...]

const PARTS := {
	"head": "Head", "larm": "LeftArm", "lfore": "LeftForeArm", "rarm": "RightArm", "rfore": "RightForeArm",
	"lleg": "LeftUpLeg", "lshin": "LeftLeg", "rleg": "RightUpLeg", "rshin": "RightLeg",
}

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://zombie_art/parts"))
	var only := OS.get_cmdline_user_args()
	var done := 0
	for file in DirAccess.get_files_at("res://zombie_art"):
		if file.get_extension() != "scn" or not (only.is_empty() or file.get_basename() in only): continue
		var path := "res://zombie_art/" + file
		var body: Node3D = (load(path) as PackedScene).instantiate()
		var mesh_node: MeshInstance3D = body.find_children("*", "MeshInstance3D", true, false)[0]
		var skeleton: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
		var kit := Resource.new()
		var made := {}
		for part in PARTS:
			made[part] = cut(mesh_node, skeleton, skeleton.find_bone("mixamorig_" + PARTS[part]))
		kit.set_meta("parts", made)
		ResourceSaver.save(kit, "res://zombie_art/parts/%s.res" % file.get_basename(), ResourceSaver.FLAG_COMPRESS)
		var before: Mesh = mesh_node.mesh
		var levels := with_levels(before)
		if levels:
			mesh_node.mesh = levels
			var scene := PackedScene.new()
			scene.pack(body)
			ResourceSaver.save(scene, path, ResourceSaver.FLAG_COMPRESS | ResourceSaver.FLAG_BUNDLE_RESOURCES)
		var lods: Array = RenderingServer.mesh_get_surface(mesh_node.mesh.get_rid(), 0).get("lods", [])
		print("PARTS ", file.get_basename(), " ", made.size(), " head tris ", made.head.surface_get_array_index_len(0) / 3, "  levels ", lods.size())
		done += 1
		body.free()
	print("RESULT zombie_parts ", done)
	quit(0 if done > 0 else 1)

func with_levels(mesh: Mesh) -> ArrayMesh:
	var work := ImporterMesh.new()
	for s in mesh.get_surface_count():
		# Where each point is on the body at rest, for blood that lies over it in patches
		# (zombie/wounds.gdshader): the texture layout is cut into hundreds of scraps.
		var arrays := mesh.surface_get_arrays(s)
		var rest := PackedFloat32Array()
		for v: Vector3 in arrays[Mesh.ARRAY_VERTEX]: rest.append_array([v.x, v.y, v.z])
		arrays[Mesh.ARRAY_CUSTOM0] = rest
		work.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mesh.surface_get_material(s), mesh.surface_get_name(s), (mesh.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS) | (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT))
	work.generate_lods(60.0, 25.0, [])
	return work.get_mesh()

# Triangles whose corners belong to `bone` or anything below it, in that bone's own space.
func cut(node: MeshInstance3D, skeleton: Skeleton3D, bone: int) -> ArrayMesh:
	var below := {bone: true}
	for b in skeleton.get_bone_count():
		var up := b
		while up >= 0:
			if up == bone: below[b] = true
			up = skeleton.get_bone_parent(up)
	var skin := node.skin
	var bind_bone := []
	var bind_pose := []
	for i in skin.get_bind_count():
		var b := skin.get_bind_bone(i)
		if b < 0: b = skeleton.find_bone(skin.get_bind_name(i))
		bind_bone.append(b)
		bind_pose.append(skeleton.get_bone_global_rest(b) * skin.get_bind_pose(i))
	var home := skeleton.get_bone_global_rest(bone).affine_inverse()
	var a := node.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var share := PackedFloat32Array()
	share.resize(verts.size())
	for v in verts.size():
		for k in 4:
			if below.has(bind_bone[bones[v * 4 + k]]): share[v] += weights[v * 4 + k]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in range(0, index.size(), 3):
		if share[index[t]] + share[index[t + 1]] + share[index[t + 2]] < 1.5: continue
		for c in 3:
			var v := index[t + c]
			var at := Vector3.ZERO
			var n := Vector3.ZERO
			for k in 4:
				var w := weights[v * 4 + k]
				if w > 0.0:
					var pose: Transform3D = bind_pose[bones[v * 4 + k]]
					at += pose * verts[v] * w
					n += pose.basis * normals[v] * w
			st.set_uv(uvs[v])
			st.set_normal((home.basis * n).normalized())
			st.add_vertex(home * at)
	st.index()
	return st.commit()
