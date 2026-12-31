extends SceneTree
# What each baked piece of the open world looks like from far off: one mesh, two surfaces (lit, glowing),
# flat colours, none of the small stuff. Run after tools/dream_bake.gd has made or changed a piece:
#   godot --headless --path . --script res://tools/dream_far.gd [-- <first letter range, e.g. a-j>]
const DIR := "res://dream/chunks/"
const SMALL := 0.22          # m2: a triangle under this cannot be made out from where this is used
var averages := {}

func _average(tex: Texture2D) -> Color:
	if tex == null: return Color.WHITE
	if averages.has(tex): return averages[tex]
	var image := tex.get_image()
	var out := Color(0.5, 0.5, 0.5)
	if image and not image.is_empty():
		image = image.duplicate()
		if image.is_compressed(): image.decompress()
		image.clear_mipmaps()
		image.convert(Image.FORMAT_RGBA8)
		image.resize(8, 8, Image.INTERPOLATE_BILINEAR)
		var sum := Color(0, 0, 0, 0)
		for x in 8:
			for y in 8: sum += image.get_pixel(x, y).srgb_to_linear()
		out = sum / 64.0
	averages[tex] = out
	return out

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR + "far"))
	var args := OS.get_cmdline_user_args()
	var part: String = args[0] if not args.is_empty() else "a-z"
	for file in DirAccess.get_files_at(DIR):
		if file.get_extension() == "scn" and file[0] >= part[0] and file[0] <= part[2]: _make(file.get_basename())
	quit()

func _make(piece: String) -> void:
	var scene: Node = load(DIR + piece + ".scn").instantiate()
	var mesh: Mesh = (scene.find_child("Look", true, false) as MeshInstance3D).mesh
	var lit := [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]
	var shining := [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]
	for s in mesh.get_surface_count():
		var material := mesh.surface_get_material(s)
		var tint := Color.WHITE
		var by_vertex := true
		var by_uv := false
		var to := lit
		if material is BaseMaterial3D:
			if material.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA: continue
			tint = _average(material.albedo_texture)
			if material.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED: to = shining
		elif material is ShaderMaterial:
			var code: String = material.shader.code
			if code.contains("blend_mix, depth_draw_never") or code.contains("blend_add"): continue
			var given = material.get_shader_parameter("tint")
			by_uv = material.get_shader_parameter("tint_vertex") == true
			by_vertex = material.get_shader_parameter("use_vertex") == true
			if given is Vector3: tint = Color(given.x, given.y, given.z)
			elif given is Color: tint = given
			else: tint = Color(0.35, 0.35, 0.37)
			if by_uv: tint = Color(0.75, 0.75, 0.75)
		var arrays := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var c = arrays[Mesh.ARRAY_COLOR]
		var u = arrays[Mesh.ARRAY_TEX_UV]
		var u2 = arrays[Mesh.ARRAY_TEX_UV2]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in range(0, index.size() - 2, 3):
			var a := index[i]
			if (v[index[i + 1]] - v[a]).cross(v[index[i + 2]] - v[a]).length() < SMALL * 2.0: continue
			for k in 3:
				var id := index[i + k]
				var colour := tint
				if by_uv and u2 != null: colour *= Color(u[id].x, u[id].y, u2[id].x)
				elif by_vertex and c != null: colour *= c[id]
				colour.a = 1.0
				to[0].append(v[id])
				to[1].append(n[id])
				to[2].append(colour)
	var out := ArrayMesh.new()
	for pair in [[lit, false], [shining, true]]:
		if pair[0][0].is_empty(): continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = pair[0][0]
		arrays[Mesh.ARRAY_NORMAL] = pair[0][1]
		arrays[Mesh.ARRAY_COLOR] = pair[0][2]
		var tool := SurfaceTool.new()
		tool.create_from_arrays(arrays)
		tool.index()
		tool.optimize_indices_for_cache()
		var paint := StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.roughness = 0.95
		paint.metallic_specular = 0.2
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		if pair[1]: paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tool.set_material(paint)
		tool.commit(out)
	var err := ResourceSaver.save(out, DIR + "far/" + piece + ".res", ResourceSaver.FLAG_COMPRESS)
	print("FAR %s err=%d from %d surfaces to %d, %d triangles" % [piece, err, mesh.get_surface_count(), out.get_surface_count(), (lit[0].size() + shining[0].size()) / 3])
	scene.free()
