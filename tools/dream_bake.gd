extends SceneTree
# Cuts pieces out of the finished levels for the open world (dream/). One piece is a square of a level:
# everything drawn in it merged into one mesh with few materials, and everything solid in it as one body.
# The world then only loads it: no level is ever built to play the open world.
#   godot --screen 1 --path . --script res://tools/dream_bake.gd -- find          suggests cuts per map
# It needs a window (--screen 1, not --headless): without a renderer batched things have no places.
#   godot --screen 1 --path . --script res://tools/dream_bake.gd -- bake [name]   bakes dream/cuts.gd
# Deck 16 is Epic's and is never cut.
const Cuts := preload("res://dream/cuts.gd")
const OUT := "res://dream/chunks/"
var game
var frame := 0
var mode := "bake"
var only := ""
var maps: Array = []
var at := 0
var built := false
var textures := {}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: mode = args[0]
	if args.size() > 1: only = args[1]     # a cut's name, or a map's number
	game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	if mode == "find":
		for i in MapCatalog.arenas():
			if i != MapCatalog.DECK16 and (only.is_empty() or str(i) == only): maps.append(i)
	else:
		for cut in Cuts.LIST:
			if not only.is_empty() and cut.name != only and str(cut.map) != only: continue
			if not maps.has(cut.map): maps.append(cut.map)

func _process(_d: float) -> bool:
	if game.warming or game.game_state != "title": return false
	frame += 1
	if frame < 8: return false
	frame = 0
	if at >= maps.size(): return true
	if not built:
		game.mp.bot_count = 0
		game.arena_choice = maps[at]
		game._build_arena()
		built = true
		return false
	if mode == "find": _find(maps[at])
	else:
		for cut in Cuts.LIST:
			if cut.map == maps[at] and (only.is_empty() or cut.name == only or str(cut.map) == only): _bake(cut)
	built = false
	at += 1
	return false

# ---------------------------------------------------------------- what is there

func _skip(node: Node) -> bool:
	if node is CharacterBody3D or node is RigidBody3D or node is Skeleton3D or node is Area3D or node is SubViewport or node is CPUParticles3D or node is GPUParticles3D:
		return true
	return node.is_in_group("civilians") or str(node.name).begins_with("Railway_") or str(node.name).begins_with("LampShine")

func _drawn(node: Node, out: Array) -> void:
	if _skip(node): return
	if node is Node3D and not node.visible: return
	if node is GeometryInstance3D and node.visibility_range_begin <= 0.0:
		if node is MeshInstance3D and node.mesh and not node.skin:
			out.append([node, node.mesh, node.global_transform, null])
		elif node is MultiMeshInstance3D and node.multimesh and node.multimesh.mesh:
			var many: MultiMesh = node.multimesh
			if many.transform_format == MultiMesh.TRANSFORM_3D:
				var shown: int = many.instance_count if many.visible_instance_count < 0 else many.visible_instance_count
				for i in shown:
					out.append([node, many.mesh, node.global_transform * many.get_instance_transform(i), many.get_instance_color(i) if many.use_colors else null])
	for child in node.get_children(): _drawn(child, out)

func _shapes(node: Node, out: Array) -> void:
	if _skip(node): return
	if node is CollisionShape3D and not node.disabled and node.shape and node.get_parent() is CollisionObject3D and node.get_parent().collision_layer & 1:
		out.append(node)
	for child in node.get_children(): _shapes(child, out)

func _find(map: int) -> void:
	var list: Array = []
	_drawn(game.arena_root, list)
	var cells := {}
	for item in list:
		var box: AABB = item[2] * item[1].get_aabb()
		if box.size.length() > 60.0 or box.size.length() < 0.8: continue
		var c := box.get_center()
		var key := Vector2i(floori(c.x / 16.0), floori(c.z / 16.0))
		if not cells.has(key): cells[key] = [0, [], INF]
		cells[key][0] += 1
		cells[key][1].append(c.y)
	var scores: Array = []
	for key in cells:
		var total := 0.0
		var ys: Array = []
		for x in range(-1, 3):
			for z in range(-1, 3):
				var cell = cells.get(key + Vector2i(x, z))
				if cell:
					total += sqrt(cell[0]) * 10.0
					ys.append_array(cell[1])
		ys.sort()
		scores.append([total, key, ys[ys.size() / 10], ys[ys.size() * 9 / 10]])
	scores.sort_custom(func(a, b): return a[0] > b[0])
	var picked: Array = []
	for entry in scores:
		if picked.size() >= 5: break
		if picked.any(func(p): return Vector2(p[1] - entry[1]).length() < 4.5): continue
		picked.append(entry)
	for p in picked:
		print("FIND %d|%s|x=%d|z=%d|y10=%.1f|y90=%.1f|score=%d" % [map, MapCatalog.name_of(map), (p[1].x + 1) * 16, (p[1].y + 1) * 16, p[2], p[3], p[0]])

# ---------------------------------------------------------------- one cut

class Bucket:
	var material: Material
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var u2 := PackedVector2Array()   # arena_art.gd's batches carry the blue of their tint here
	var second := false

func _bake(cut: Dictionary) -> void:
	var started := Time.get_ticks_msec()
	var half: float = cut.half
	var foot: float = cut.y
	var middle := Vector3(cut.x, foot, cut.z)
	var region := AABB(middle + Vector3(-half, -float(cut.get("under", 3.0)), -half), Vector3(half * 2.0, float(cut.get("tall", 40.0)) + float(cut.get("under", 3.0)), half * 2.0))
	var list: Array = []
	_drawn(game.arena_root, list)
	var buckets := {}
	var kept := 0
	for item in list:
		var mesh: Mesh = item[1]
		var where: Transform3D = item[2]
		if not region.intersects(where * mesh.get_aabb()): continue
		kept += 1
		for s in mesh.get_surface_count():
			if mesh is ArrayMesh and mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES: continue
			var material: Material = item[0].material_override
			if not material and item[0] is MeshInstance3D: material = item[0].get_surface_override_material(s)
			if not material: material = mesh.surface_get_material(s)
			_add(buckets, mesh.surface_get_arrays(s), where, material, item[3], region, middle)
	var out := ArrayMesh.new()
	var tris := 0
	for key in buckets:
		var b: Bucket = buckets[key]
		if b.v.size() < 3: continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = b.v
		arrays[Mesh.ARRAY_NORMAL] = b.n
		arrays[Mesh.ARRAY_COLOR] = b.c
		arrays[Mesh.ARRAY_TEX_UV] = b.u
		if b.second: arrays[Mesh.ARRAY_TEX_UV2] = b.u2
		if b.material is ShaderMaterial: _at_home(b.material, middle)
		var tool := SurfaceTool.new()
		tool.create_from_arrays(arrays)
		if b.material is BaseMaterial3D and b.material.normal_enabled: tool.generate_tangents()
		tool.index()
		tool.optimize_indices_for_cache()
		tool.set_material(b.material)
		tool.commit(out)
		tris += b.v.size() / 3
	# Everything solid, as one triangle mesh.
	var shapes: Array = []
	_shapes(game.arena_root, shapes)
	var faces := PackedVector3Array()
	for node: CollisionShape3D in shapes:
		var soup := _soup(node.shape)
		var t := node.global_transform
		for i in range(0, soup.size() - 2, 3):
			var poly: Array = _clip([[t * soup[i]], [t * soup[i + 1]], [t * soup[i + 2]]], region)
			for k in range(1, poly.size() - 1):
				for p in [poly[0][0], poly[k][0], poly[k + 1][0]]: faces.append(p - middle)
	var holder := Node3D.new()
	holder.name = cut.name
	var visual := MeshInstance3D.new()
	visual.name = "Look"
	visual.mesh = out
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(visual)
	visual.owner = holder
	if faces.size() > 2:
		var body := StaticBody3D.new()
		body.name = "Solid"
		holder.add_child(body)
		body.owner = holder
		var shape := CollisionShape3D.new()
		var soup_shape := ConcavePolygonShape3D.new()
		soup_shape.backface_collision = true
		soup_shape.set_faces(faces)
		shape.shape = soup_shape
		body.add_child(shape)
		shape.owner = holder
	# What the signs say, where there is anything big enough to read.
	for label: Label3D in game.arena_root.find_children("*", "Label3D", true, false):
		if cut.map != 19 or _skip(label) or label.pixel_size * label.font_size < 0.3: continue
		if not region.has_point(label.global_position): continue
		var copy := label.duplicate() as Label3D
		holder.add_child(copy)
		copy.owner = holder
		copy.transform = label.global_transform.translated(-middle)
		copy.visibility_range_end = 75.0
	holder.set_meta("half", half)
	var packed := PackedScene.new()
	packed.pack(holder)
	var path: String = OUT + cut.name + ".scn"
	var err := ResourceSaver.save(packed, path, ResourceSaver.FLAG_COMPRESS)
	print("BAKE %s err=%d items=%d surfaces=%d tris=%d solid=%d kb=%d ms=%d" % [cut.name, err, kept, out.get_surface_count(), tris, faces.size() / 3, FileAccess.get_file_as_bytes(path).size() / 1024, Time.get_ticks_msec() - started])
	holder.free()

func _soup(shape: Shape3D) -> PackedVector3Array:
	if shape is ConcavePolygonShape3D: return shape.get_faces()
	var mesh: PrimitiveMesh
	if shape is BoxShape3D:
		mesh = BoxMesh.new()
		mesh.size = shape.size
	elif shape is CylinderShape3D:
		mesh = CylinderMesh.new()
		mesh.top_radius = shape.radius
		mesh.bottom_radius = shape.radius
		mesh.height = shape.height
		mesh.radial_segments = 12
		mesh.rings = 0
	elif shape is SphereShape3D:
		mesh = SphereMesh.new()
		mesh.radius = shape.radius
		mesh.height = shape.radius * 2.0
		mesh.radial_segments = 10
		mesh.rings = 5
	elif shape is ConvexPolygonShape3D:
		var hull := ArrayMesh.new()
		var probe := MeshInstance3D.new()
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		if shape.points.size() < 4: return PackedVector3Array()
		arr[Mesh.ARRAY_VERTEX] = shape.points
		hull.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, arr)
		probe.free()
		return _hull(shape.points)
	elif shape is HeightMapShape3D:
		return _field(shape)
	return mesh.get_faces() if mesh else PackedVector3Array()

# The faces of a convex shape, from its points: every plane with all points on one side.
func _hull(points: PackedVector3Array) -> PackedVector3Array:
	var unique: Array = []
	for p in points:
		if not unique.any(func(q): return q.distance_squared_to(p) < 0.0001): unique.append(p)
	var out := PackedVector3Array()
	if unique.size() > 40: return out
	var seen: Array = []
	for i in unique.size():
		for j in range(i + 1, unique.size()):
			for k in range(j + 1, unique.size()):
				var normal: Vector3 = (unique[j] - unique[i]).cross(unique[k] - unique[i])
				if normal.length() < 0.0001: continue
				normal = normal.normalized()
				var d: float = normal.dot(unique[i])
				var over := unique.any(func(q): return normal.dot(q) > d + 0.002)
				var below := unique.any(func(q): return normal.dot(q) < d - 0.002)
				if over and below: continue
				if over:
					normal = -normal
					d = -d
				if seen.any(func(s): return s[0].dot(normal) > 0.9999 and absf(s[1] - d) < 0.003): continue
				seen.append([normal, d])
				var ring: Array = unique.filter(func(q): return absf(normal.dot(q) - d) < 0.003)
				var mid := Vector3.ZERO
				for q in ring: mid += q / ring.size()
				var a: Vector3 = (ring[0] - mid).normalized()
				var b: Vector3 = normal.cross(a)
				ring.sort_custom(func(p, q): return atan2((p - mid).dot(b), (p - mid).dot(a)) < atan2((q - mid).dot(b), (q - mid).dot(a)))
				for m in range(1, ring.size() - 1): out.append_array([ring[0], ring[m + 1], ring[m]])
	return out

func _field(shape: HeightMapShape3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	var w := shape.map_width
	var d := shape.map_depth
	var data := shape.map_data
	var spot := func(x: int, z: int) -> Vector3: return Vector3(x - (w - 1) * 0.5, data[z * w + x], z - (d - 1) * 0.5)
	for z in d - 1:
		for x in w - 1:
			out.append_array([spot.call(x, z), spot.call(x + 1, z), spot.call(x, z + 1), spot.call(x + 1, z), spot.call(x + 1, z + 1), spot.call(x, z + 1)])
	return out

func _add(buckets: Dictionary, arrays: Array, where: Transform3D, material: Material, tint, region: AABB, middle: Vector3) -> void:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if verts.is_empty(): return
	var norms = arrays[Mesh.ARRAY_NORMAL]
	var cols = arrays[Mesh.ARRAY_COLOR]
	var uvs = arrays[Mesh.ARRAY_TEX_UV]
	var uv2s = arrays[Mesh.ARRAY_TEX_UV2]
	var index = arrays[Mesh.ARRAY_INDEX]
	var plain := _plain(material)
	var bucket: Bucket = buckets.get(plain[0])
	if not bucket:
		bucket = Bucket.new()
		bucket.material = plain[1].call()
		buckets[plain[0]] = bucket
	var paint: Color = plain[2]
	var use_vertex: bool = plain[3]
	if material is ShaderMaterial and uv2s != null: bucket.second = true
	var normal_basis := where.basis.inverse().transposed()
	var flip := where.basis.determinant() < 0.0
	var count: int = index.size() if index != null and index.size() > 0 else verts.size()
	var has_index: bool = index != null and index.size() > 0
	var world := where * verts
	for i in range(0, count - 2, 3):
		var tri: Array = []
		var box_out := false
		for k in 3:
			var id: int = index[i + k] if has_index else i + k
			var colour := paint
			if use_vertex and cols != null and cols.size() > id:
				var vertex_colour: Color = cols[id]
				if material is BaseMaterial3D and material.vertex_color_is_srgb: vertex_colour = vertex_colour.srgb_to_linear()
				colour *= vertex_colour
			if tint != null and use_vertex: colour *= tint
			tri.append([world[id], (normal_basis * norms[id]).normalized() if norms != null and norms.size() > id else Vector3.UP, colour, uvs[id] if uvs != null and uvs.size() > id else Vector2.ZERO, uv2s[id] if uv2s != null and uv2s.size() > id else Vector2.ZERO])
		if flip:
			var swap = tri[1]
			tri[1] = tri[2]
			tri[2] = swap
		var poly := _clip(tri, region)
		for k in range(1, poly.size() - 1):
			for p in [poly[0], poly[k], poly[k + 1]]:
				bucket.v.append(p[0] - middle)
				bucket.n.append(p[1])
				bucket.c.append(p[2])
				bucket.u.append(p[3])
				bucket.u2.append(p[4])

# A district's ground reads its road and lamp maps by where it stands in the world. A piece is put
# down somewhere else, turned, even hung upside down: it goes on reading them where it was cut.
var homes := {}

func _at_home(material: ShaderMaterial, middle: Vector3) -> void:
	var code := material.shader.code
	if not code.contains("MAP_ORIGIN"): return
	var home := "vec3(%.3f, %.3f, %.3f)" % [middle.x, middle.y, middle.z]
	for pair in [
			["wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;", "wp = VERTEX + %s;" % home],
			["wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);", "wn = normalize(NORMAL);"],
			["vec3 eye = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;", "vec3 eye = (inverse(MODEL_MATRIX) * INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz + %s;" % home],
			["NORMAL = normalize((VIEW_MATRIX * vec4(bent, 0.0)).xyz);", "NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(bent, 0.0)).xyz);"]]:
		if not code.contains(pair[0]): push_error("arena_art.gd changed: " + pair[0])
		code = code.replace(pair[0], pair[1])
	var made := Shader.new()
	made.code = code
	material.shader = made

# A polygon cut to a box. Each corner is [place, whatever else is carried along, ...].
func _clip(poly: Array, region: AABB) -> Array:
	var inside := true
	for p in poly:
		if not region.has_point(p[0]):
			inside = false
			break
	if inside: return poly
	for axis in 3:
		for side in 2:
			var limit: float = region.position[axis] + (region.size[axis] if side else 0.0)
			var sign_by := -1.0 if side else 1.0
			var next: Array = []
			for i in poly.size():
				var a: Array = poly[i]
				var b: Array = poly[(i + 1) % poly.size()]
				var da: float = (a[0][axis] - limit) * sign_by
				var db: float = (b[0][axis] - limit) * sign_by
				if da >= 0.0: next.append(a)
				if (da >= 0.0) != (db >= 0.0):
					var f := da / (da - db)
					var made: Array = []
					for k in a.size(): made.append(a[k].lerp(b[k], f))
					next.append(made)
			poly = next
			if poly.size() < 3: return []
	return poly

# [key, make the material, colour to paint into the vertices, whether vertex colours count]
# Materials that differ only by colour become one, with the colour in the vertices.
func _plain(material: Material) -> Array:
	if material is BaseMaterial3D:
		var m: BaseMaterial3D = material
		var lit := m.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED
		var colour := m.albedo_color
		var glows: bool = m.emission_enabled and m.emission_texture == null and m.emission_energy_multiplier * m.emission.get_luminance() > 0.12
		if glows:
			colour = Color(m.emission * minf(m.emission_energy_multiplier, 1.6) + m.albedo_color * 0.3, colour.a)
			lit = false
		var clear: int = m.transparency
		var rough := snappedf(m.roughness, 0.34)
		var metal := snappedf(m.metallic, 0.5)
		var tex := _texture(m.albedo_texture)
		var bump := _texture(m.normal_texture) if m.normal_enabled and tex else null
		var key := str([lit, clear, rough, metal, tex.resource_path if tex else "", bump.resource_path if bump else "", m.uv1_scale if tex else Vector3.ONE, m.uv1_triplanar, m.uv1_world_triplanar, m.cull_mode])
		var make := func() -> Material:
			var made := StandardMaterial3D.new()
			made.vertex_color_use_as_albedo = true
			made.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL if lit else BaseMaterial3D.SHADING_MODE_UNSHADED
			made.transparency = clear
			made.alpha_scissor_threshold = m.alpha_scissor_threshold
			made.roughness = rough
			made.metallic = minf(metal, 0.5)
			made.cull_mode = m.cull_mode
			made.albedo_texture = tex
			if bump:
				made.normal_enabled = true
				made.normal_texture = bump
				made.normal_scale = m.normal_scale
			made.uv1_scale = m.uv1_scale
			made.uv1_offset = m.uv1_offset
			made.uv1_triplanar = m.uv1_triplanar
			made.uv1_world_triplanar = m.uv1_world_triplanar
			made.uv1_triplanar_sharpness = m.uv1_triplanar_sharpness
			return made
		return [key, make, colour.srgb_to_linear() if true else colour, m.vertex_color_use_as_albedo]
	if material is ShaderMaterial and material.shader:
		var copy := func() -> Material:
			var made: ShaderMaterial = material.duplicate()
			for u in material.shader.get_shader_uniform_list():
				var value = material.get_shader_parameter(u.name)
				if value is Texture2D: made.set_shader_parameter(u.name, _texture(value))
			return made
		return [str(material.get_instance_id()), copy, Color.WHITE, true]
	return ["none", func() -> Material:
		var made := StandardMaterial3D.new()
		made.vertex_color_use_as_albedo = true
		return made, Color(0.5, 0.5, 0.5).srgb_to_linear(), true]

# Textures made in code are saved once, shared by every piece that uses them.
func _texture(texture: Texture2D) -> Texture2D:
	if not texture or texture is ViewportTexture: return null
	if texture.resource_path.begins_with("res://") and not texture.resource_path.contains("::"): return texture
	if textures.has(texture): return textures[texture]
	var image := texture.get_image()
	if not image or image.is_empty(): return null
	image = image.duplicate()
	if image.is_compressed(): image.decompress()
	image.clear_mipmaps()
	while maxi(image.get_width(), image.get_height()) > 512: image.shrink_x2()
	var path := OUT + "tex/" + str(image.get_data().hex_encode().md5_text()).left(16) + ".res"
	if not ResourceLoader.exists(path):
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT + "tex"))
		if image.get_width() % 4 or image.get_height() % 4: image.resize(nearest_po2(image.get_width()), nearest_po2(image.get_height()))
		# Told which channels it holds: left to guess, the compressor drops one that happens to be empty.
		var clear := image.detect_alpha() != Image.ALPHA_NONE
		image.convert(Image.FORMAT_RGBA8 if clear else Image.FORMAT_RGB8)
		image.generate_mipmaps()
		image.compress_from_channels(Image.COMPRESS_S3TC, Image.USED_CHANNELS_RGBA if clear else Image.USED_CHANNELS_RGB)
		ResourceSaver.save(ImageTexture.create_from_image(image), path, ResourceSaver.FLAG_COMPRESS)
	textures[texture] = load(path)
	return textures[texture]
