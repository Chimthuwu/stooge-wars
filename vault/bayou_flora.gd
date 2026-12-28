extends RefCounted
# What grows in the bayou: cypress with flared feet and hanging moss, their knees, reeds and duckweed.
# Everything is drawn as MultiMesh in square sectors, so what is behind you costs nothing, and only
# the trunks are solid.

const SECTOR := 80.0
const SURFACE := "res://art/surface/"

static var _cache := {}

# A strip of hanging strands or upright blades, painted as an alpha cut-out.
static func _strands(seed_value: int, colour: Color, upright: bool) -> ImageTexture:
	var key := ["strands", seed_value, colour, upright]
	if not _cache.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var img := Image.create(128, 256, false, Image.FORMAT_RGBA8)
		for i in (48 if upright else 110):
			var x := rng.randf_range(6.0, 122.0)
			var long := rng.randf_range(100.0, 250.0)
			var sway := rng.randf_range(-9.0, 9.0)
			var tint := colour.darkened(rng.randf_range(0.0, 0.35))
			for step in int(long):
				var t := step / long
				var px := int(x + sway * 2.0 * t * t + (0.0 if upright else sin(step * 0.18 + i) * 2.4))
				var py := int(255.0 - step) if upright else step
				var wide := 3 if t < 0.35 else 2 if t < 0.75 else 1
				for w in wide:
					if px + w >= 0 and px + w < 128:
						img.set_pixel(px + w, py, tint)
		img.generate_mipmaps()
		_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]

static func _leaves(seed_value: int, colour: Color) -> ImageTexture:
	var key := ["leaves", seed_value, colour]
	if not _cache.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		for i in 420:
			var from_middle := rng.randf() * TAU
			var reach := sqrt(rng.randf()) * 56.0
			var at := Vector2(64, 64) + Vector2.from_angle(from_middle) * reach
			var long := Vector2.from_angle(rng.randf() * TAU)
			var tint := colour.darkened(rng.randf_range(0.0, 0.45))
			for step in range(-6, 7):
				var half := int(2.2 * (1.0 - absf(step) / 7.0))
				for side in range(-half, half + 1):
					var p := at + long * step + long.orthogonal() * side
					if p.x >= 0 and p.x < 128 and p.y >= 0 and p.y < 128:
						img.set_pixelv(Vector2i(p), tint)
		img.generate_mipmaps()
		_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]

static func _cut_out(picture: Texture2D, tint := Color.WHITE) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = picture
	mat.albedo_color = tint
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.4
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	return mat

static func _bark() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(SURFACE + "weathered_planks_a.jpg")
	mat.albedo_color = Color(0.46, 0.40, 0.34)
	mat.uv1_scale = Vector3(3.0, 5.0, 1.0)
	mat.roughness = 1.0
	return mat

static func _quad(st: SurfaceTool, at: Vector3, right: Vector3, up: Vector3, normal := Vector3.UP) -> void:
	var corners := [at - right - up, at + right - up, at + right + up, at - right + up]
	var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_normal(normal)
		st.set_uv(uvs[i])
		st.add_vertex(corners[i])

# A tapering tube along `points` with a radius at each, fluted so the foot reads as buttresses.
static func _tube(st: SurfaceTool, points: Array, radii: Array, sides: int, flute: float) -> void:
	for i in points.size() - 1:
		for k in sides:
			var corners := []
			for pair in [[i, k], [i, k + 1], [i + 1, k + 1], [i + 1, k]]:
				var ring: int = pair[0]
				var a: float = TAU * pair[1] / sides
				var ridge := 1.0 + flute * (1.0 if int(pair[1]) % 2 == 0 else -0.6) * maxf(0.0, 1.0 - ring * 0.45)
				var out := Vector3(cos(a), 0, sin(a))
				corners.append([(points[ring] as Vector3) + out * radii[ring] * ridge, out, Vector2(float(pair[1]) / sides, (points[ring] as Vector3).y / 14.0)])
			for j in [0, 2, 1, 0, 3, 2]:
				st.set_normal(corners[j][1])
				st.set_uv(corners[j][2])
				st.add_vertex(corners[j][0])

static func _cypress(variant: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4400 + variant
	var tall := 11.0 + variant * 2.6
	var bark := SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lean := Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
	_tube(bark, [Vector3(0, -1.2, 0), Vector3(0, 0.7, 0), Vector3(0, 2.4, 0), lean * 0.5 + Vector3(0, tall * 0.6, 0), lean + Vector3(0, tall, 0)],
		[1.35, 0.78, 0.40, 0.27, 0.08], 10, 0.34)
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var moss := SurfaceTool.new()
	moss.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		var h := tall * (0.48 + 0.5 * i / 9.0)
		var turn := rng.randf() * TAU
		var out := Vector3(cos(turn), 0, sin(turn))
		var reach := rng.randf_range(1.8, 4.2) * (1.0 - 0.45 * i / 9.0)
		var from := lean * (h / tall) + Vector3(0, h, 0)
		var tip := from + out * reach + Vector3(0, rng.randf_range(-0.2, 0.9), 0)
		_tube(bark, [from, from.lerp(tip, 0.55) + Vector3.UP * 0.25, tip], [0.15, 0.09, 0.03], 5, 0.0)
		var size := rng.randf_range(1.2, 2.1)
		_quad(leaves, tip + Vector3.UP * 0.15, Vector3(cos(turn + 0.7), 0.06, sin(turn + 0.7)) * size, Vector3(cos(turn + 2.27), 0.1, sin(turn + 2.27)) * size)
		_quad(leaves, tip + Vector3.UP * 0.35, Vector3(-out.z, 0, out.x) * size * 0.8, Vector3(0, size * 0.42, 0), out)
		for j in 2:
			var hang := from.lerp(tip, 0.45 + j * 0.5)
			var drop := rng.randf_range(0.5, 1.6)
			var face := rng.randf() * PI
			_quad(moss, hang - Vector3(0, drop, 0), Vector3(cos(face), 0, sin(face)) * 0.5, Vector3(0, drop, 0), Vector3(-sin(face), 0.4, cos(face)))
	var mesh := bark.commit()
	mesh.surface_set_material(0, _bark())
	leaves.commit(mesh)
	mesh.surface_set_material(1, _cut_out(_leaves(11 + variant, Color(0.19, 0.27, 0.14))))
	moss.commit(mesh)
	mesh.surface_set_material(2, _cut_out(_strands(23 + variant, Color(0.46, 0.50, 0.40), false)))
	return mesh

# A dead trunk: snapped, pale and hung with moss.
static func _snag() -> ArrayMesh:
	var bark := SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tube(bark, [Vector3(0, -1.2, 0), Vector3(0, 0.6, 0), Vector3(0.1, 3.2, 0.1), Vector3(0.35, 6.4, 0.2)], [0.9, 0.55, 0.3, 0.16], 8, 0.3)
	_tube(bark, [Vector3(0.1, 3.4, 0.1), Vector3(1.5, 4.6, -0.3), Vector3(2.3, 4.5, -0.5)], [0.14, 0.08, 0.02], 5, 0.0)
	_tube(bark, [Vector3(0.25, 5.2, 0.15), Vector3(-0.9, 6.0, 0.6)], [0.11, 0.02], 5, 0.0)
	var moss := SurfaceTool.new()
	moss.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(moss, Vector3(1.6, 3.6, -0.3), Vector3(0.5, 0, -0.1), Vector3(0, 0.9, 0), Vector3(0, 0.4, 1))
	_quad(moss, Vector3(-0.7, 4.9, 0.55), Vector3(0.35, 0, 0.2), Vector3(0, 0.8, 0), Vector3(0, 0.4, 1))
	var mesh := bark.commit()
	var grey := _bark()
	grey.albedo_color = Color(0.56, 0.55, 0.50)
	mesh.surface_set_material(0, grey)
	moss.commit(mesh)
	mesh.surface_set_material(1, _cut_out(_strands(41, Color(0.46, 0.50, 0.40), false)))
	return mesh

static func _knee() -> ArrayMesh:
	var bark := SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	for spec in [[Vector3.ZERO, 0.85], [Vector3(0.45, 0, 0.2), 0.55], [Vector3(-0.2, 0, 0.42), 0.4]]:
		var at: Vector3 = spec[0]
		var h: float = spec[1]
		_tube(bark, [at + Vector3(0, -0.7, 0), at + Vector3(0, h * 0.5, 0), at + Vector3(0.03, h, 0)], [0.2, 0.11, 0.02], 6, 0.2)
	var mesh := bark.commit()
	mesh.surface_set_material(0, _bark())
	return mesh

static func _tuft(colour: Color, tall: float, seed_value: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var a := k * PI / 3.0
		_quad(st, Vector3(0, tall * 0.5 - 0.25, 0), Vector3(cos(a), 0, sin(a)) * tall * 0.34, Vector3(0, tall * 0.5, 0))
	var mesh := st.commit()
	mesh.surface_set_material(0, _cut_out(_strands(seed_value, colour, true)))
	return mesh

static func _raft() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(st, Vector3.ZERO, Vector3(1.5, 0, 0), Vector3(0, 0, -1.5))
	var mesh := st.commit()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for i in 900:
		var at := Vector2(64, 64) + Vector2.from_angle(rng.randf() * TAU) * pow(rng.randf(), 0.7) * 62.0
		var tint := Color(0.30, 0.40, 0.13).darkened(rng.randf_range(0.0, 0.4))
		for x in range(-1, 2):
			for y in range(-1, 2):
				if absi(x) + absi(y) < 2:
					var p := Vector2i(at) + Vector2i(x, y)
					if p.x >= 0 and p.x < 128 and p.y >= 0 and p.y < 128:
						img.set_pixelv(p, tint)
	img.generate_mipmaps()
	mesh.surface_set_material(0, _cut_out(ImageTexture.create_from_image(img)))
	return mesh

# Sorts places into sectors and draws each sector's lot in one go.
static func _scatter(parent: Node3D, label: String, mesh: Mesh, places: Array, far: float, shadows := false) -> void:
	var sectors := {}
	for at: Transform3D in places:
		var key := Vector2i(floori(at.origin.x / SECTOR), floori(at.origin.z / SECTOR))
		if not sectors.has(key):
			sectors[key] = []
		sectors[key].append(at)
	for key: Vector2i in sectors:
		var middle := Vector3((key.x + 0.5) * SECTOR, 0, (key.y + 0.5) * SECTOR)
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = sectors[key].size()
		for i in sectors[key].size():
			var at: Transform3D = sectors[key][i]
			multi.set_instance_transform(i, Transform3D(at.basis, at.origin - middle))
		var drawn := MultiMeshInstance3D.new()
		drawn.name = "%s%d_%d" % [label, key.x, key.y]
		drawn.position = middle
		drawn.multimesh = multi
		if not shadows:
			drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if far > 0.0:
			drawn.visibility_range_end = far
		parent.add_child(drawn)

static func _placed(rng: RandomNumberGenerator, at: Vector3, low: float, high: float) -> Transform3D:
	var size := rng.randf_range(low, high)
	return Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), at)

# Narrow, flooded banks on the Hogpocalypse causeway. The trunks have
# the same collision as the bayou trees. Leave the levee and its ends open.
static func causeway(root: Node3D, water: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3019
	var banks := StaticBody3D.new()
	banks.name = "FloodedBanks"
	banks.set_meta("no_eyes", true)
	root.add_child(banks)
	var trees := []
	var snags := []
	var reeds := []
	var trunk := CylinderShape3D.new()
	trunk.radius = 0.55
	trunk.height = 6.0
	for side in [-1, 1]:
		for i in 20:
			var z := -317.0 - i * 6.5 + rng.randf_range(-2.0, 2.0)
			var near := Vector3(side * rng.randf_range(11.0, 22.0), water, z)
			snags.append(_placed(rng, near, 0.75, 1.6))
			for j in 5:
				var offset := Vector3(side * rng.randf_range(-1.0, 3.0), -0.1, rng.randf_range(-3.0, 3.0))
				reeds.append(_placed(rng, near + offset, 0.7, 1.5))
			for row in 2:
				var at := Vector3(side * rng.randf_range(16.0, 36.0), water, z)
				at.x += side * row * 23.0
				trees.append(_placed(rng, at, 0.72, 1.42))
				var shape := CollisionShape3D.new()
				shape.shape = trunk
				shape.position = at + Vector3.UP * 3.0
				banks.add_child(shape)
	_scatter(banks, "Cypress", _cypress(1), trees, 170.0)
	_scatter(banks, "Snag", _snag(), snags, 138.0)
	_scatter(banks, "Reed", _tuft(Color("7b7541"), 2.2, 5), reeds, 104.0)

# `dry.call(x, z)` is how far a spot is from any path, yard or building (negative inside one), and
# `height.call(x, z)` the ground there.
static func grow(s, half_x: float, half_z: float, water: float, dry: Callable, height: Callable) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 90125
	var trunks := StaticBody3D.new()
	trunks.name = "CypressTrunks"
	trunks.set_meta("no_eyes", true)    # a tree is not a wall: an eye on one hangs in the air
	s.root.add_child(trunks)
	var trees := [[], [], []]
	var snags := []
	var knees := []
	var reeds := []
	var grass := []
	var weed := []
	var step := 9.0
	for gz in int(half_z * 2.0 / step):
		for gx in int(half_x * 2.0 / step):
			var x := -half_x + (gx + rng.randf()) * step
			var z := -half_z + (gz + rng.randf()) * step
			var clear: float = dry.call(x, z)
			var pick := rng.randf()
			if clear < 3.5:
				continue
			var y: float = height.call(x, z)
			if pick < 0.62:
				var variant := rng.randi() % 3
				trees[variant].append(_placed(rng, Vector3(x, y + 0.25, z), 0.8, 1.2))
				var shape := CollisionShape3D.new()
				var post := CylinderShape3D.new()
				post.radius = 0.55
				post.height = 6.0
				shape.shape = post
				shape.position = Vector3(x, y + 3.0, z)
				trunks.add_child(shape)
				for k in rng.randi_range(0, 3):
					var near := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.4, 3.0)
					knees.append(_placed(rng, Vector3(x + near.x, y + 0.1, z + near.y), 0.7, 1.3))
			elif pick < 0.70:
				snags.append(_placed(rng, Vector3(x, y, z), 0.8, 1.3))
	for i in int(half_x * half_z * 0.075):
		var x := rng.randf_range(-half_x, half_x)
		var z := rng.randf_range(-half_z, half_z)
		var clear: float = dry.call(x, z)
		if clear < 0.6:
			continue
		var y: float = height.call(x, z)
		if y < water:
			reeds.append(_placed(rng, Vector3(x, water - 0.1, z), 0.7, 1.35))
		else:
			grass.append(_placed(rng, Vector3(x, y, z), 0.6, 1.3))
	for i in 700:
		var x := rng.randf_range(-half_x, half_x)
		var z := rng.randf_range(-half_z, half_z)
		if dry.call(x, z) > 3.0 and height.call(x, z) < water - 0.2:
			weed.append(_placed(rng, Vector3(x, water + 0.012 + rng.randf() * 0.01, z), 0.6, 1.8))
	# The wall of forest round the edge, past where anyone can walk.
	for i in 620:
		var side := rng.randi() % 4
		var x := rng.randf_range(-half_x - 34.0, half_x + 34.0)
		var z := rng.randf_range(-half_z - 34.0, half_z + 34.0)
		if side < 2:
			x = (-1.0 if side == 0 else 1.0) * (half_x + rng.randf_range(1.0, 34.0))
		else:
			z = (-1.0 if side == 2 else 1.0) * (half_z + rng.randf_range(1.0, 34.0))
		trees[rng.randi() % 3].append(_placed(rng, Vector3(x, -0.4, z), 1.0, 1.55))
	var flora := Node3D.new()
	flora.name = "Flora"
	s.root.add_child(flora)
	for v in 3:
		_scatter(flora, "Cypress%d_" % v, _cypress(v), trees[v], 0.0, true)
	_scatter(flora, "Snag", _snag(), snags, 0.0)
	_scatter(flora, "Knee", _knee(), knees, 90.0)
	_scatter(flora, "Reed", _tuft(Color(0.42, 0.45, 0.22), 2.1, 5), reeds, 110.0)
	_scatter(flora, "Grass", _tuft(Color(0.30, 0.34, 0.17), 0.8, 9), grass, 70.0)
	_scatter(flora, "Duckweed", _raft(), weed, 120.0)
