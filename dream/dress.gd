extends Node3D
const Skies := preload("res://dream/skies.gd")
# What makes the open world somewhere and not a set of slabs: plants, pipes, lamps, flags and crystals on
# every step, things hanging under them, drifting wreckage between the islands, waterfalls, chains, washing
# lines, birds and lanterns. All of it is instanced by cell and hidden when far. Only the wreckage is solid.

const Plan := preload("res://dream/plan.gd")
const CELL := 120.0
const SMALL := 150.0          # how far off the little things are drawn
const LARGE := 520.0

var world
var plan
var bags := {}                # [cell, mesh, glows, large] -> [transforms, colours]
var meshes := {}
var rng := RandomNumberGenerator.new()

func setup(owner_world) -> void:
	ready_for(owner_world)
	for route in plan.routes:
		for i in route.steps.size():
			var step: Dictionary = route.steps[i]
			if step.kind in ["mover", "spin", "phase", "crumble"]: continue
			_step(step, String(Plan.band_at(step.at.y).name), i)
	for stone in plan.stones: _stone(stone)
	for island in plan.places(): _island(island)
	_wreckage()
	_close()
	_birds()
	_lanterns()

func ready_for(owner_world) -> void:
	world = owner_world
	plan = world.plan
	rng.seed = 60611
	_meshes()

# ---------------------------------------------------------------- the pieces

func _meshes() -> void:
	meshes.box = world.box_mesh(Vector3.ONE)
	var tube := CylinderMesh.new()
	tube.top_radius = 0.5
	tube.bottom_radius = 0.5
	tube.height = 1.0
	tube.radial_segments = 7
	tube.rings = 0
	meshes.tube = tube
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.5
	cone.height = 1.0
	cone.radial_segments = 6
	cone.rings = 0
	meshes.cone = cone
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 12
	ball.rings = 6
	meshes.ball = ball
	# The same three, rounder, for what is as big as a roof.
	for pair in [["drum", tube, 28], ["spire", cone, 20]]:
		var made: CylinderMesh = pair[1].duplicate()
		made.radial_segments = pair[2]
		meshes[pair[0]] = made
	var dome: SphereMesh = ball.duplicate()
	dome.radial_segments = 24
	dome.rings = 12
	meshes.dome = dome
	meshes.tuft = _tuft()
	meshes.fern = _fern()
	meshes.flower = _flower()
	meshes.shroom = _shroom()
	meshes.crystal = _crystal()
	meshes.rock = _boulder()
	meshes.leaf = _foliage()
	meshes.flag = _flag()
	meshes.cloud = Skies.cloud()

# One frond, up out of the root and over: a folded strip that bows under its own weight, with the picture of a
# fern on it (tools/plant_art.py).
static func frond(tool: SurfaceTool, at: Vector3, turn: float, long: float, rise: float, colour: Color, kind := Vector2.ZERO, wide := 0.30) -> void:
	var out := Vector3(cos(turn), 0, sin(turn))
	var side := Vector3(-out.z, 0, out.x)
	var p := at
	var spine: Array = []
	for i in 8:
		var t := i / 7.0
		var a := lerpf(rise, rise - 1.75, t * t * 0.55 + t * 0.45)
		var way := out * cos(a) + Vector3.UP * sin(a)
		spine.append([p, way.cross(side) * -1.0, t])
		p += way * long / 7.0
	for i in 7:
		for s in [-1.0, 1.0]:
			var a: Array = spine[i]
			var b: Array = spine[i + 1]
			var n0: Vector3 = a[1] if a[1].y > 0 else -a[1]
			var n1: Vector3 = b[1] if b[1].y > 0 else -b[1]
			var half: Vector3 = side * s * long * wide * 0.5
			var q := [a[0], b[0], b[0] + half - n1 * long * wide * 0.13, a[0] + half - n0 * long * wide * 0.13]
			for k in [0, 1, 2, 0, 2, 3]:
				var t: float = a[2] if k in [0, 3] else b[2]
				tool.set_color(colour * lerpf(0.62, 1.12, t))
				tool.set_uv(Vector2(0.5 + (0.5 * s if k > 1 else 0.0), 1.0 - t))
				tool.set_uv2(kind)
				tool.set_normal(((n0 if k in [0, 3] else n1) + side * s * 0.35 + Vector3.UP * 0.4).normalized())
				tool.add_vertex(q[k])

func _fern() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 13: frond(tool, Vector3.ZERO, k * 2.4 + rng.randf_range(-0.2, 0.2), rng.randf_range(0.75, 1.05) * (1.0 - 0.02 * k), 1.0 + 0.035 * k, Color.WHITE * rng.randf_range(0.82, 1.08))
	return tool.commit()

# Grass: four sheets of it through each other.
func _tuft() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 4:
		var a := PI * k / 4.0 + 0.2
		var side := Vector3(cos(a), 0, sin(a)) * 0.5
		var back := Vector3(-side.z, 0, side.x) * 0.25 * (1.0 if k % 2 else -1.0)
		var q := [back - side, back + side, back * 1.9 + side + Vector3.UP * 0.8, back * 1.9 - side + Vector3.UP * 0.8]
		for i in [0, 1, 2, 0, 2, 3]:
			tool.set_color(Color.WHITE * (0.62 if i < 2 else 1.1))
			tool.set_uv([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)][i])
			tool.set_normal(Vector3.UP)
			tool.add_vertex(q[i])
	return tool.commit()

# A flower on its stalk, open to the sky, a hand across.
func _flower() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in 6:
		var a0 := TAU * ring / 6.0
		var a1 := TAU * (ring + 1) / 6.0
		for v in [[Vector3.ZERO, Vector2(0.5, 0.5)], [Vector3(cos(a0) * 0.5, 0.17, sin(a0) * 0.5), Vector2(0.5 + cos(a0) * 0.5, 0.5 + sin(a0) * 0.5)], [Vector3(cos(a1) * 0.5, 0.17, sin(a1) * 0.5), Vector2(0.5 + cos(a1) * 0.5, 0.5 + sin(a1) * 0.5)]]:
			tool.set_color(Color.WHITE)
			tool.set_uv(v[1])
			tool.set_normal(Vector3.UP)
			tool.add_vertex(v[0])
	return tool.commit()

# A toadstool: a stalk that swells at the foot, a skirt, a round cap turned under, and its gills.
func _shroom() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := [[0.105, 0.0, 0.95], [0.12, 0.05, 1.0], [0.075, 0.25, 1.1], [0.066, 0.50, 1.1], [0.13, 0.52, 1.0], [0.125, 0.545, 1.1], [0.066, 0.56, 1.1], [0.07, 0.72, 0.8],
		[0.40, 0.70, 0.62], [0.485, 0.655, 0.75], [0.50, 0.69, 0.8], [0.46, 0.79, 0.95], [0.35, 0.90, 1.0], [0.18, 0.97, 1.05], [0.0, 0.99, 1.05]]
	for i in rows.size() - 1:
		for k in 18:
			var spot := func(row: Array, j: int) -> Vector3:
				var a := TAU * j / 18.0
				var r: float = row[0] * (1.0 + 0.06 * sin(a * 3.0 + 1.0))
				return Vector3(cos(a) * r + row[1] * row[1] * 0.10, row[1], sin(a) * r)
			var q := [spot.call(rows[i], k), spot.call(rows[i], k + 1), spot.call(rows[i + 1], k + 1), spot.call(rows[i + 1], k)]
			for c in [0, 1, 2, 0, 2, 3]:
				var row: Array = rows[i] if c < 2 else rows[i + 1]
				var shade: float = row[2] * (0.8 + 0.2 * float((k * 7) % 3) if i in [7, 8] else 1.0)
				# The stalk is the same flesh, paler.
				tool.set_color(Color(shade, shade, shade) if i > 8 else Color(1.7, 1.9, 1.9) * shade)
				tool.set_smooth_group(0)
				tool.add_vertex(q[c])
	tool.index()
	tool.generate_normals()
	return tool.commit()

func _crystal() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c in [[Vector3.ZERO, 1.0, 0.24, Vector3(0.1, 1, 0)], [Vector3(0.28, 0, 0.1), 0.6, 0.15, Vector3(0.5, 1, 0.2)], [Vector3(-0.22, 0, 0.18), 0.7, 0.16, Vector3(-0.45, 1, 0.3)], [Vector3(0.0, 0, -0.26), 0.45, 0.13, Vector3(0, 1, -0.6)]]:
		var up: Vector3 = (c[3] as Vector3).normalized()
		var x := up.cross(Vector3.FORWARD).normalized()
		var z := x.cross(up)
		for i in 6:
			var a := TAU * i / 6.0
			var b := TAU * (i + 1) / 6.0
			var pa: Vector3 = c[0] + (x * cos(a) + z * sin(a)) * c[2]
			var pb: Vector3 = c[0] + (x * cos(b) + z * sin(b)) * c[2]
			var ha := pa + up * float(c[1]) * 0.72
			var hb := pb + up * float(c[1]) * 0.72
			var tip: Vector3 = c[0] + up * float(c[1])
			var shade := 0.7 + 0.3 * float(i % 3) / 2.0
			for p in [pa, hb, pb, pa, ha, hb, ha, tip, hb]:
				tool.set_color(Color(shade, shade, shade))
				tool.add_vertex(p)
	tool.generate_normals()
	return tool.commit()

func _boulder() -> ArrayMesh:
	var source := SphereMesh.new()
	source.radius = 0.5
	source.height = 1.0
	source.radial_segments = 14
	source.rings = 8
	var arrays := source.get_mesh_arrays()
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var noise := FastNoiseLite.new()
	noise.seed = 77
	noise.frequency = 1.3
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for id in index:
		var p := v[id]
		p *= 1.0 + noise.get_noise_3dv(p) * 0.55
		# Flat on top, drawn out to a point underneath.
		p.y = minf(p.y, 0.2)
		if p.y < 0.0: p = Vector3(p.x * (1.0 + p.y * 0.9), p.y * 1.7, p.z * (1.0 + p.y * 0.9))
		tool.set_color(Color.WHITE * (0.8 + 0.35 * noise.get_noise_3dv(p * 2.3)))
		tool.add_vertex(p)
	tool.generate_normals()
	return tool.commit()

# A head of leaves: a lumpy ball, ragged at the edge, dark underneath and bright on top.
static var _leaves: ArrayMesh
func _foliage() -> ArrayMesh:
	if _leaves: return _leaves
	var noise := FastNoiseLite.new()
	noise.seed = 12
	noise.frequency = 1.6
	var dice := RandomNumberGenerator.new()
	dice.seed = 8
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Sprays of real-looking leaves growing out of the middle every way, each leaning off its own line.
	for i in 72:
		var y := 1.0 - 2.0 * (i + 0.5) / 72.0
		var a := i * 2.399963
		var n := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		var out := (n + Vector3(dice.randf_range(-0.8, 0.8), dice.randf_range(-0.5, 0.8), dice.randf_range(-0.8, 0.8))).normalized()
		var across := out.cross(Vector3(dice.randf_range(-1, 1), dice.randf_range(-1, 1), dice.randf_range(-1, 1))).normalized()
		var size := dice.randf_range(0.36, 0.50)
		var root := n * (0.20 + 0.14 * noise.get_noise_3dv(n))
		for c in [[-1, 0], [1, 0], [1, 1], [-1, 0], [1, 1], [-1, 1]]:
			var p: Vector3 = root + across * size * 0.5 * float(c[0]) + out * size * float(c[1])
			var shade := 0.45 + 0.65 * smoothstep(-0.45, 0.45, p.y) * smoothstep(0.1, 0.5, p.length()) + 0.1 * float(i % 3)
			tool.set_uv(Vector2(0.5 + 0.5 * float(c[0]), 1.0 - float(c[1])))
			tool.set_color(Color(shade, shade, shade))
			tool.set_normal((p.normalized() + Vector3.UP * 0.3).normalized())
			tool.add_vertex(p)
	_leaves = tool.commit()
	return _leaves

func _flag() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var a := Vector3(i / 6.0, 0, sin(i * 1.1) * 0.09)
		var b := Vector3((i + 1) / 6.0, 0, sin((i + 1) * 1.1) * 0.09)
		var tall_a := 0.5 - 0.05 * i + (0.08 if i % 2 else 0.0)
		var tall_b := 0.5 - 0.05 * (i + 1) + (0.0 if i % 2 else 0.08)
		for p in [a, b, b + Vector3.DOWN * tall_b, a, b + Vector3.DOWN * tall_b, a + Vector3.DOWN * tall_a]:
			tool.set_color(Color.WHITE * (0.75 + 0.25 * float(i % 2)))
			tool.add_vertex(p)
	tool.generate_normals()
	return tool.commit()

func put(mesh: String, at: Vector3, size: Vector3, colour: Color, turn := 0.0, lit := false, large := false, tilt := Vector3.ZERO) -> void:
	var basis := Basis.from_euler(Vector3(tilt.x, turn, tilt.z)) * Basis.from_scale(size)
	_put(mesh, Transform3D(basis, at), colour, lit, large)

func _put(mesh: String, where: Transform3D, colour: Color, lit := false, large := false) -> void:
	# Nobody should be able to count its corners.
	if large or lit and where.basis.x.length() > 0.6: mesh = {"ball": "dome", "tube": "drum", "cone": "spire"}.get(mesh, mesh)
	var cell := Vector3i((where.origin / (CELL * (3.0 if large else 1.0))).floor())
	var key := [cell, mesh, lit, large]
	if not bags.has(key): bags[key] = [[], []]
	bags[key][0].append(where)
	bags[key][1].append(colour)

# A straight run from one place to another: cables, vines, chains.
func rod(from: Vector3, to: Vector3, thick: float, colour: Color, lit := false, large := false) -> void:
	var way := to - from
	var y := way.normalized()
	var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.FORWARD).normalized()
	_put("tube", Transform3D(Basis(x * thick, way, x.cross(y) * thick), (from + to) * 0.5), colour, lit, large)

func _close(parent: Node3D = null) -> void:
	var plain := StandardMaterial3D.new()
	plain.vertex_color_use_as_albedo = true
	plain.roughness = 0.95
	plain.cull_mode = BaseMaterial3D.CULL_DISABLED
	world.weathered(plain)
	var glow := StandardMaterial3D.new()
	glow.vertex_color_use_as_albedo = true
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for key in bags:
		var list: Array = bags[key]
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.mesh = meshes[key[1]]
		many.instance_count = list[0].size()
		for i in list[0].size():
			many.set_instance_transform(i, list[0][i])
			many.set_instance_color(i, list[1][i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.material_override = _gem() if key[1] == "crystal" else (glow if key[2] else (_leafy(GREEN[key[1]]) if GREEN.has(key[1]) else (Skies.cloud_look() if key[1] == "cloud" else plain)))
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = LARGE if key[3] else SMALL
		if GREEN.has(key[1]): node.set_meta("leaves", true)
		(parent if parent else self).add_child(node)
		if not key[2] and parent == null and not GREEN.has(key[1]) and not key[1] in ["cloud", "crystal"]: world.skin.add(node)
	bags.clear()

# A spray of leaves on a card (tools/leaf_art.py), lit as part of the whole head it grows from.
const LEAFY := """
shader_type spatial;
render_mode cull_disabled, shadows_disabled;
uniform sampler2D spray : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 turned = vec4(1.0, 1.0, 1.0, 0.0);     // what the biome makes of a leaf, and how much of one
varying vec3 at;
varying vec3 whole;
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float loose = (1.0 - UV.y);
	VERTEX += vec3(sin(TIME * 1.3 + at.x * 0.7 + at.y), 0.4 * sin(TIME * 1.9 + at.z), cos(TIME * 1.1 + at.z * 0.7)) * 0.012 * loose;
	whole = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec4 t = texture(spray, UV);
	// Far away the picture blurs, and would thin the tree out.
	if (t.a < mix(0.5, 0.22, smoothstep(12.0, 70.0, length(VERTEX)))) discard;
	float patch = 0.5 + 0.5 * sin(at.x * 0.9 + sin(at.z * 1.1) + at.y * 0.6);
	if (turned.a > 0.92 && fract(sin(dot(floor(at * 2.2), vec3(12.9, 78.2, 37.7))) * 4375.5) < 0.62) discard;
	vec3 c = mix(COLOR.rgb * t.rgb * 1.35, turned.rgb * (0.4 + 1.3 * dot(t.rgb, vec3(0.33))), turned.a);
	ALBEDO = c * mix(vec3(1.0), vec3(1.12, 1.0, 0.78), patch * 0.5);
	EMISSION = c * 0.07;
	NORMAL = whole;
	ROUGHNESS = 0.7;
	SPECULAR = 0.25;
}
"""
# Everything that is a picture of something growing, and which picture.
const GREEN := {"leaf": "leaf_spray", "fern": "frond", "tuft": "grass_clump", "flower": "flower"}
static var _leaf_looks := {}
func _leafy(picture := "leaf_spray") -> ShaderMaterial:
	if not _leaf_looks.has(picture):
		var made := ShaderMaterial.new()
		if _leaf_looks.is_empty():
			made.shader = Shader.new()
			made.shader.code = LEAFY
		else: made.shader = _leaf_looks.values()[0].shader
		made.set_shader_parameter("spray", load("res://art/tex/%s.png" % picture))
		_leaf_looks[picture] = made
	return _leaf_looks[picture]

# What a biome makes of a leaf, all of them at once.
func turned(to: Vector4) -> void:
	for picture in GREEN.values(): _leafy(picture).set_shader_parameter("turned", to if picture != "flower" else Vector4(to.x, to.y, to.z, to.w * 0.7))

# Cut stone with light in the depth of it, not a lamp.
static var _gem_look: ShaderMaterial
func _gem() -> ShaderMaterial:
	if _gem_look == null:
		_gem_look = ShaderMaterial.new()
		_gem_look.shader = Shader.new()
		_gem_look.shader.code = """
shader_type spatial;
render_mode shadows_disabled;
varying vec3 at;
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.5);
	float vein = pow(0.5 + 0.5 * sin(at.y * 9.0 + sin(at.x * 7.0) * 2.0 + sin(at.z * 6.0) * 2.0), 6.0);
	ALBEDO = COLOR.rgb * COLOR.rgb * 0.45;
	EMISSION = COLOR.rgb * (0.10 + 0.55 * rim + 0.18 * vein);
	ROUGHNESS = 0.08;
	SPECULAR = 0.8;
}
"""
	return _gem_look

# ---------------------------------------------------------------- a step

func _step(step: Dictionary, band: String, number: int) -> void:
	var at: Vector3 = step.at
	var half: float = step.half
	var turn := atan2(step.dir.x, step.dir.z)
	var b := Basis(Vector3.UP, turn)
	# Four corners; the way in and the way on stay clear.
	var corner := func(k: int, inset: float) -> Vector3:
		return at + b * Vector3((half - inset) * (1.0 if k % 2 else -1.0), 0, (half - inset) * (1.0 if k / 2 else -1.0))
	var roll := rng.randi() % 6
	match band:
		"low":
			for k in 4: put("tube", corner.call(k, 0.22) + Vector3(0, 0.2, 0), Vector3(0.16, 0.4, 0.16), Color(0.3, 0.27, 0.26))
			match roll:
				0:
					put("box", corner.call(0, 0.7) + Vector3(0, 0.35, 0), Vector3(0.9, 0.7, 0.7), Color(0.42, 0.27, 0.14), turn + 0.2)
					put("box", corner.call(0, 0.8) + Vector3(0, 0.95, 0), Vector3(0.5, 0.5, 0.5), Color(0.5, 0.33, 0.18), turn + 0.7)
				1: _pot(corner.call(1, 0.5), Color(0.6, 0.27, 0.16))
				2: _lamp(corner.call(2, 0.3), 3.0, Color(1.0, 0.78, 0.45))
				3:
					put("tube", corner.call(3, 0.5) + Vector3(0, 0.45, 0), Vector3(0.6, 0.9, 0.6), Color(0.3, 0.36, 0.34))
					put("tube", corner.call(3, 0.5) + Vector3(0, 0.93, 0), Vector3(0.7, 0.08, 0.7), Color(0.4, 0.46, 0.44), 0.0, false, false, Vector3(0.12, 0, 0.1))
				4:
					for k in 3: put("box", at + b * Vector3((k - 1) * half * 0.55, 0.012, 0), Vector3(0.28, 0.02, half * 1.2), Color(0.85, 0.8, 0.68), turn)
			# What it is held up by, and what leaks out of it.
			rod(at + b * Vector3(-half * 0.8, -1.1, 0), at + b * Vector3(half * 0.8, -1.1, 0), 0.24, Color(0.35, 0.2, 0.14))
			for k in 2 + roll % 3: rod(at + Vector3(rng.randf_range(-half, half) * 0.7, -0.8, rng.randf_range(-half, half) * 0.7), at + Vector3(rng.randf_range(-half, half), rng.randf_range(-5.5, -2.0), rng.randf_range(-half, half)) , 0.05, Color(0.09, 0.08, 0.1))
		"wild":
			for k in 7:
				var a := rng.randf() * TAU
				var spot := at + b * Vector3(clampf(cos(a) * half * 1.5, -half + 0.15, half - 0.15), 0, clampf(sin(a) * half * 1.5, -half + 0.15, half - 0.15))
				put("tuft", spot, Vector3.ONE * rng.randf_range(0.35, 0.85), Color(0.2, 0.36, 0.08).lerp(Color(0.5, 0.52, 0.13), rng.randf()), rng.randf() * TAU)
			if roll < 3: put("fern", corner.call(roll, 0.6), Vector3.ONE * rng.randf_range(1.0, 1.7), Color(0.42, 0.62, 0.30), rng.randf() * TAU)
			if roll in [2, 4]:
				for k in 3:
					var spot: Vector3 = corner.call(roll % 4, 0.4 + k * 0.35) + Vector3(k * 0.1, 0, 0)
					var tall := 0.35 + k * 0.22
					put("shroom", spot, Vector3(tall * 0.9, tall * 1.1, tall * 0.9), [Color(0.42, 0.13, 0.08), Color(0.40, 0.27, 0.13), Color(0.50, 0.36, 0.20)][k], rng.randf() * TAU)
			for k in 4: _vine(at + b * Vector3(rng.randf_range(-1, 1) * half, -0.5, (half - 0.05) * (1.0 if k % 2 else -1.0)), rng.randf_range(1.5, 6.0))
		"neon":
			var hue := Color.from_hsv(rng.randf(), 0.8, 1.0)
			for k in 4: put("box", corner.call(k, 0.06) + Vector3(0, -0.45, 0), Vector3(0.1, 0.9, 0.1), hue, turn, true)
			match roll:
				0:
					put("box", corner.call(0, 0.7) + Vector3(0, 0.45, 0), Vector3(1.0, 0.9, 0.8), Color(0.45, 0.46, 0.52), turn)
					put("tube", corner.call(0, 0.7) + Vector3(0, 0.93, 0), Vector3(0.65, 0.05, 0.65), Color(0.1, 0.1, 0.12))
				1:
					rod(corner.call(1, 0.3), corner.call(1, 0.3) + Vector3(0, 4.2, 0), 0.07, Color(0.3, 0.3, 0.36))
					put("ball", corner.call(1, 0.3) + Vector3(0, 4.25, 0), Vector3.ONE * 0.22, Color(1.0, 0.12, 0.15), 0.0, true)
					for k in 3: put("box", corner.call(1, 0.3) + Vector3(0, 2.2 + k * 0.6, 0), Vector3(1.1 - k * 0.3, 0.04, 0.04), Color(0.3, 0.3, 0.36), turn)
				2, 3: _board(corner.call(roll, 0.25), turn + PI * 0.5 * roll, hue)
				4:
					for k in 3: put("box", at + b * Vector3(0, 0.015, (k - 1) * half * 0.5), Vector3(half * (0.5 + 0.3 * k), 0.02, 0.1), hue, turn, true)
			put("box", at + Vector3(0, -1.6, 0), Vector3(half * 1.1, 0.5, half * 1.1), Color(0.1, 0.09, 0.14), turn)
			put("box", at + Vector3(0, -1.87, 0), Vector3(half * 0.8, 0.05, half * 0.8), hue.lerp(Color.WHITE, 0.2), turn, true)
		"wall":
			var foot: Vector3 = corner.call(roll % 4, 0.2)
			if roll < 4:
				rod(foot, foot + Vector3(0.1, 3.4, 0), 0.08, Color(0.24, 0.21, 0.27))
				put("flag", foot + Vector3(0.1, 3.3, 0), Vector3(1.9, 1.6, 1.2), [Color(0.6, 0.1, 0.16), Color(0.85, 0.82, 0.75), Color(0.35, 0.3, 0.62)][number % 3], 2.2 + rng.randf() * 0.4)
			for k in 6: put("cone", at + b * Vector3(rng.randf_range(-1, 1) * half * 0.9, -1.4, (half - 0.15) * (1.0 if k % 2 else -1.0)), Vector3(0.3, -rng.randf_range(0.8, 2.6), 0.3), Color(0.72, 0.76, 0.95))
			if roll == 5: put("crystal", corner.call(1, 0.4), Vector3.ONE * 1.2, Color(0.7, 0.72, 0.95), rng.randf() * TAU)
		"heaven":
			for k in 4:
				put("tube", corner.call(k, 0.2) + Vector3(0, 0.45, 0), Vector3(0.18, 0.9, 0.18), Color(0.52, 0.48, 0.45))
				put("ball", corner.call(k, 0.2) + Vector3(0, 1.0, 0), Vector3.ONE * 0.3, Color(1.0, 0.78, 0.32), 0.0, true)
			for side in [-1.0, 1.0]: put("box", at + b * Vector3((half - 0.2) * side, 0.72, 0), Vector3(0.09, 0.09, half * 2.0 - 0.4), Color(1.0, 0.86, 0.5), turn)
			for k in 4: put("cloud", at + b * Vector3(rng.randf_range(-1, 1) * half, -1.5, rng.randf_range(-1, 1) * half), Vector3(1.0, 0.6, 1.0) * rng.randf_range(1.6, 2.8), Color.WHITE, rng.randf() * TAU)
		"space":
			for k in 2: put("crystal", corner.call((roll + k * 2) % 4, 0.45), Vector3.ONE * rng.randf_range(0.7, 1.5), Color.from_hsv(rng.randf_range(0.45, 0.95), 0.6, 1.0), rng.randf() * TAU, k == 0)
			for k in 5:
				var a := rng.randf() * TAU
				put("rock", at + Vector3(cos(a), rng.randf_range(-0.6, 0.2), sin(a)) * (half + rng.randf_range(0.8, 3.0)), Vector3.ONE * rng.randf_range(0.2, 0.75), Color(0.3, 0.26, 0.42), rng.randf() * TAU)
			put("cone", at + Vector3(0, -1.7, 0), Vector3(half * 1.5, -2.6, half * 1.5), Color(0.2, 0.17, 0.32), turn)

func _pot(at: Vector3, clay: Color) -> void:
	put("tube", at + Vector3(0, 0.28, 0), Vector3(0.62, 0.56, 0.62), clay)
	put("tube", at + Vector3(0, 0.56, 0), Vector3(0.74, 0.1, 0.74), clay * 1.15)
	put("fern", at + Vector3(0, 0.55, 0), Vector3.ONE * 1.1, Color(0.45, 0.62, 0.34), rng.randf() * TAU)

# Glass in an iron cage under a cap: every lamp in the world is one of these. `at` is its middle.
func lantern(at: Vector3, size: float, light: Color, large := false, iron := Color(0.16, 0.15, 0.15)) -> void:
	put("tube", at, Vector3(0.52, 0.8, 0.52) * size, light, 0.0, true, large)
	put("cone", at + Vector3(0, 0.62, 0) * size, Vector3(1.05, 0.44, 1.05) * size, iron, 0.0, false, large)
	put("tube", at + Vector3(0, 0.4, 0) * size, Vector3(0.95, 0.08, 0.95) * size, iron, 0.0, false, large)
	put("tube", at + Vector3(0, -0.45, 0) * size, Vector3(0.74, 0.12, 0.74) * size, iron, 0.0, false, large)
	put("tube", at + Vector3(0, -0.58, 0) * size, Vector3(0.3, 0.16, 0.3) * size, iron, 0.0, false, large)
	for k in 6:
		var a := TAU * k / 6.0
		var out := Vector3(cos(a), 0, sin(a)) * 0.33 * size
		put("box", at + out, Vector3(0.05, 0.86, 0.05) * size, iron, -a, false, large)

func _lamp(at: Vector3, tall: float, light: Color) -> void:
	rod(at, at + Vector3(0, tall, 0), 0.1, Color(0.2, 0.18, 0.2))
	lantern(at + Vector3(0, tall + 0.3, 0), 0.6, light)

func _vine(from: Vector3, long: float) -> void:
	var to := from + Vector3(rng.randf_range(-0.4, 0.4), -long, rng.randf_range(-0.4, 0.4))
	rod(from, to, 0.05, Color(0.16, 0.24, 0.07))
	# Leaves all the way, thinning out to nothing at the end.
	var many := int(long * 2.4) + 1
	for k in many:
		var t := (k + 0.4) / many
		put("leaf", from.lerp(to, t) + Vector3(rng.randf_range(-0.1, 0.1), 0, rng.randf_range(-0.1, 0.1)), Vector3(0.62, 0.85, 0.62) * lerpf(1.0, 0.4, t) * rng.randf_range(0.75, 1.2), Color(0.17, 0.27, 0.10) * rng.randf_range(0.8, 1.35), rng.randf() * TAU)

# A little sign full of lines that are not quite writing.
func _board(at: Vector3, turn: float, hue: Color) -> void:
	var b := Basis(Vector3.UP, turn)
	put("box", at + Vector3(0, 1.7, 0), Vector3(1.5, 1.9, 0.12), Color(0.07, 0.06, 0.1), turn)
	rod(at, at + Vector3(0, 0.8, 0), 0.1, Color(0.2, 0.2, 0.25))
	for k in 5:
		var wide := rng.randf_range(0.3, 1.2)
		for side in [-0.07, 0.07]: put("box", at + b * Vector3((wide - 1.2) * 0.5, 1.05 + k * 0.32, side), Vector3(wide, 0.13, 0.02), hue if k % 2 else hue.lerp(Color.WHITE, 0.6), turn, true)

# ---------------------------------------------------------------- where you wake

func _stone(entry: Dictionary) -> void:
	var at: Vector3 = entry.at
	var b := Basis(Vector3.UP, float(entry.turn))
	# Grass in at the edges, and loose rock along them.
	for k in 15:
		var a := TAU * k / 15.0 + rng.randf() * 0.3
		put("rock", at + Vector3(cos(a), 0, sin(a)) * rng.randf_range(4.85, 5.2) + Vector3(0, -0.1, 0), Vector3(1, 0.7, 1) * rng.randf_range(0.3, 0.85), Color(0.40, 0.37, 0.35) * rng.randf_range(0.8, 1.1), a)
	for k in 48:
		var a := rng.randf() * TAU
		put("tuft", at + Vector3(cos(a), 0, sin(a)) * rng.randf_range(3.7, 4.95), Vector3.ONE * rng.randf_range(0.3, 0.7), Color(0.24, 0.36, 0.14).lerp(Color(0.6, 0.5, 0.2), rng.randf()), rng.randf() * TAU)
	# A string of lamps round the back half.
	var last := Vector3.INF
	for k in 7:
		var a: float = -float(entry.turn) + PI * 0.12 + PI * 0.76 * k / 6.0
		var post := at + Vector3(cos(a), 0, sin(a)) * 4.7
		rod(post, post + Vector3(0, 2.3, 0), 0.07, Color(0.25, 0.17, 0.12))
		if last != Vector3.INF:
			for j in 5:
				var t0 := j / 5.0
				var t1 := (j + 1) / 5.0
				var p0 := last.lerp(post, t0) + Vector3(0, 2.3 - sin(t0 * PI) * 0.45, 0)
				var p1 := last.lerp(post, t1) + Vector3(0, 2.3 - sin(t1 * PI) * 0.45, 0)
				rod(p0, p1, 0.02, Color(0.1, 0.09, 0.1))
				if j < 4: put("ball", p1 - Vector3(0, 0.08, 0), Vector3.ONE * 0.14, Color(1.0, 0.80, 0.50), 0.0, true)
		last = post
	# Books, a mug, a pair of shoes: whoever was here before.
	var side := at + b * Vector3(1.9, 0.0, 1.9)
	for k in 4: put("box", side + Vector3(0, 0.06 + k * 0.09, 0), Vector3(0.42, 0.08, 0.3), Color.from_hsv(rng.randf(), 0.5, 0.5), rng.randf_range(-0.4, 0.4))
	put("tube", side + Vector3(0.5, 0.12, 0.1), Vector3(0.16, 0.2, 0.16), Color(0.9, 0.88, 0.82))
	for x in [0.0, 0.2]: put("box", at + b * Vector3(-0.8 + x, 0.09, -2.4), Vector3(0.13, 0.14, 0.34), Color(0.28, 0.14, 0.09), float(entry.turn))
	for k in 9:
		var a := rng.randf() * TAU
		var from := at + Vector3(cos(a) * 3.2, -1.6, sin(a) * 3.2)
		rod(from, from + Vector3(cos(a) * 0.8, -rng.randf_range(2.0, 6.0), sin(a) * 0.8), rng.randf_range(0.05, 0.16), Color(0.24, 0.16, 0.12))
	var under := at + Vector3(0, -7.6, 0)
	rod(under, under + Vector3(0, -2.4, 0), 0.05, Color(0.2, 0.2, 0.2))
	lantern(under + Vector3(0, -2.9, 0), 0.8, Color(1.0, 0.8, 0.45), true)

# ---------------------------------------------------------------- an island

func _island(island: Dictionary) -> void:
	if island.piece == "#cloud": _garden(island)
	if String(island.piece).begins_with("#"): return
	if not island.flip: _lived_in(island)
	if island.has("city"): return      # inside a city it has no edge
	var at: Vector3 = island.at
	var half: float = island.half
	var b := Basis(Vector3.UP, float(island.turn))
	var down := 1.0 if not island.flip else -1.0
	var hue: Color = {"low": Color(1.0, 0.72, 0.35), "wild": Color(0.6, 1.0, 0.35), "neon": Color(1.0, 0.25, 0.8), "over": Color(0.5, 0.8, 1.0)}.get(island.band, Color(0.5, 0.95, 1.0))
	# The torn edge: slabs of its own ground coming away, and lamps on the lip.
	for side in 4:
		var out := b * Vector3(1, 0, 0).rotated(Vector3.UP, side * PI * 0.5)
		var along := out.cross(Vector3.UP)
		for k in 13:
			var u := (k - 6) / 6.0
			var lip := at + out * half + along * u * half
			var bit := rng.randf_range(0.8, 2.6)
			put("rock", lip + out * rng.randf_range(0.0, 1.2) - Vector3(0, 1.0 * down + rng.randf() * 1.6 * down, 0), Vector3(bit, bit * 0.9, bit), Color(0.33, 0.26, 0.2) * rng.randf_range(0.7, 1.2), rng.randf() * TAU, false, true)
			if k % 3 == 0: put("ball", lip - Vector3(0, 0.45 * down, 0) + out * 0.25, Vector3.ONE * 0.34, hue, 0.0, true, true)
			if not island.flip and rng.randf() < 0.7:
				if island.band in ["wild", "low"]: _vine_large(lip - Vector3(0, 0.5, 0), rng.randf_range(4.0, 15.0))
				else: rod(lip - Vector3(0, 0.6, 0), lip - Vector3(0, rng.randf_range(4.0, 14.0), 0) + out * rng.randf(), 0.1, Color(0.08, 0.07, 0.1), false, true)
	if island.flip: return
	# Roots under it, and one long lamp at the very bottom.
	for k in 12:
		var a := rng.randf() * TAU
		var r := half * rng.randf_range(0.2, 0.7)
		var from := at + Vector3(cos(a) * r, -half * (0.95 - r / half * 0.75), sin(a) * r)
		var knee := from + Vector3(cos(a) * 3.0, -rng.randf_range(5.0, 12.0), sin(a) * 3.0)
		rod(from, knee, rng.randf_range(0.25, 0.7), Color(0.22, 0.15, 0.1), false, true)
		rod(knee, knee + Vector3(rng.randf_range(-3, 3), -rng.randf_range(4.0, 10.0), rng.randf_range(-3, 3)), 0.18, Color(0.26, 0.18, 0.12), false, true)
	if island.band in ["wild", "low"] or island.id % 3 == 0:
		var side := int(island.id) % 4
		_waterfall(at + b * Vector3(0, 0, half + 0.9).rotated(Vector3.UP, side * PI * 0.5) + b * Vector3(half * 0.55, 0, 0).rotated(Vector3.UP, side * PI * 0.5) + Vector3(0, -0.3, 0), float(island.turn) + side * PI * 0.5, 34.0 + 9.0 * (int(island.id) % 5), hue)

# Heaven's floor: a sun laid in gold, flower beds between the pillars, garlands, a fountain, candles.
func _garden(island: Dictionary) -> void:
	var at: Vector3 = island.at
	var half: float = island.half
	var b := Basis(Vector3.UP, float(island.turn))
	var gold := Color(1.0, 0.77, 0.34)
	for ring in [0.28, 0.5, 0.7]:
		for k in 48:
			var a: float = TAU * k / 48.0
			put("box", at + Vector3(cos(a), 0, sin(a)) * half * ring + Vector3(0, 0.012, 0), Vector3(0.22, 0.02, TAU * half * ring / 48.0), gold, -a, false, true)
	for k in 24:
		var a: float = TAU * k / 24.0
		var r: float = 0.39 if k % 2 else 0.6
		put("box", at + Vector3(cos(a), 0, sin(a)) * half * r + Vector3(0, 0.014, 0), Vector3(half * 0.17, 0.02, 0.5 if k % 2 else 0.9), [gold, Color(0.92, 0.7, 0.72), Color(0.62, 0.76, 0.9)][k % 3], -a, false, true)
	for k in 12:
		var a: float = TAU * k / 12.0
		var bed := at + b * Vector3(cos(a), 0, sin(a)) * half * 0.87
		for j in 5: put("leaf", bed + Basis(Vector3.UP, -a - float(island.turn) + PI * 0.5) * Vector3((j - 2) * 0.8, 0.12, 0), Vector3(1.5, 0.75, 1.5), Color(0.24, 0.36, 0.17) * rng.randf_range(0.85, 1.1), j * 1.7, false, true)
		for j in 14:
			var flower := bed + Vector3(rng.randf_range(-1.5, 1.5), 0.45, rng.randf_range(-1.5, 1.5))
			rod(flower - Vector3(0, 0.45, 0), flower + Vector3(0, 0.25, 0), 0.022, Color(0.24, 0.36, 0.15))
			if j % 3 == 0: put("tuft", flower - Vector3(0, 0.42, 0), Vector3.ONE * rng.randf_range(0.7, 1.0), Color(0.42, 0.55, 0.30), rng.randf() * TAU)
			put("flower", flower + Vector3(0, 0.25, 0), Vector3.ONE * rng.randf_range(0.30, 0.46), [Color(1.0, 0.7, 0.75), Color(1.0, 0.95, 0.7), Color(0.75, 0.7, 1.0), Color.WHITE][j % 4])
		# Garlands from pillar to pillar.
		var from := at + b * Vector3(cos(a + TAU / 24.0), 0, sin(a + TAU / 24.0)) * half * 0.8 + Vector3(0, 3.6, 0)
		var to := at + b * Vector3(cos(a + TAU / 8.0), 0, sin(a + TAU / 8.0)) * half * 0.8 + Vector3(0, 3.6, 0)
		for j in 9: put("leaf" if j % 2 else "flower", from.lerp(to, j / 9.0) - Vector3(0, sin(j / 9.0 * PI) * 0.9, 0), Vector3.ONE * 0.6, Color(0.3, 0.42, 0.22) if j % 2 else Color(1.0, 0.82, 0.85), j, false, true)
		for j in 3: _candle(at + b * Vector3(cos(a + TAU / 24.0), 0, sin(a + TAU / 24.0)) * half * 0.73 + Vector3(j * 0.3 - 0.3, 0, (j % 2) * 0.25), 0.3 + 0.18 * j)
	var well := at + b * Vector3(half * 0.4, 0, half * 0.4)
	for step in [[3.4, 0.5, 0.25], [1.0, 1.8, 1.0], [2.0, 0.25, 1.9], [0.6, 1.2, 2.5], [1.1, 0.2, 3.1]]: put("tube", well + Vector3(0, step[2], 0), Vector3(step[0], step[1], step[0]), Color(0.95, 0.9, 0.86), 0.0, false, true)
	for pool in [[0.51, 3.0], [2.04, 1.8], [3.21, 1.0]]: put("tube", well + Vector3(0, pool[0], 0), Vector3(pool[1], 0.03, pool[1]), Color(0.55, 0.85, 1.0), 0.0, true, true)

func _candle(at: Vector3, tall: float, wax := Color(0.96, 0.92, 0.84), flame := Color(1.0, 0.8, 0.4)) -> void:
	put("tube", at + Vector3(0, tall * 0.5, 0), Vector3(0.16, tall, 0.16), wax)
	put("cone", at + Vector3(0, tall + 0.12, 0), Vector3(0.1, 0.24, 0.1), flame, 0.0, true)

# Things left on the ground of the real places, wherever the ground is open.
func _lived_in(island: Dictionary) -> void:
	for n in island.spots.size():
		var at: Vector3 = island.spots[n]
		var turn := rng.randf() * TAU
		match island.band:
			"wild":
				for k in 9:
					var a := rng.randf() * TAU
					put("tuft", at + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.1, 1.1), Vector3.ONE * rng.randf_range(0.3, 0.8), Color(0.24, 0.4, 0.1).lerp(Color(0.6, 0.55, 0.16), rng.randf()), a)
				if n % 3 == 0: put("fern", at, Vector3.ONE * 1.5, Color(0.42, 0.60, 0.30), turn)
				if n % 3 == 1:
					for k in 5:
						var stalk := at + Vector3(rng.randf_range(-0.8, 0.8), 0, rng.randf_range(-0.8, 0.8))
						var high := rng.randf_range(0.35, 0.6)
						rod(stalk, stalk + Vector3(0, high, 0), 0.02, Color(0.22, 0.33, 0.13))
						put("flower", stalk + Vector3(0, high, 0), Vector3.ONE * rng.randf_range(0.2, 0.34), [Color(0.92, 0.88, 0.80), Color(0.85, 0.55, 0.20), Color(0.62, 0.42, 0.75)][k % 3], k)
				if n % 5 == 2:
					for k in 6: rod(at + Vector3(k * 0.32 - 0.8, 0, 0.5), at + Vector3(k * 0.32 - 0.8, 0.9 - absf(k - 2.5) * 0.14, 0.05), 0.07, Color(0.86, 0.82, 0.7))
			"space":
				put("crystal", at + Vector3(0.6, 0, 0.3), Vector3.ONE * rng.randf_range(0.5, 1.3), Color.from_hsv(rng.randf_range(0.45, 0.95), 0.6, 1.0), turn, n % 2 == 0)
				put("rock", at + Vector3(-0.6, 0.15, -0.2), Vector3.ONE * rng.randf_range(0.4, 0.9), Color(0.3, 0.27, 0.4), turn)
			_:
				match n % 5:
					0:   # rubbish, bagged
						for k in 3: put("ball", at + Vector3(k * 0.5 - 0.5, 0.25, (k % 2) * 0.4), Vector3(0.65, 0.6, 0.6), Color(0.07, 0.07, 0.09), k)
						put("box", at + Vector3(0.2, 0.2, -0.6), Vector3(0.6, 0.4, 0.45), Color(0.5, 0.36, 0.2), turn)
					1: _pot(at, Color.from_hsv(rng.randf(), 0.5, 0.55))
					2:   # a drain that breathes light, and a puddle of it
						put("box", at + Vector3(0, 0.015, 0), Vector3(1.2, 0.02, 0.8), Color(0.08, 0.08, 0.09), turn)
						for k in 4: put("box", at + Basis(Vector3.UP, turn) * Vector3(k * 0.26 - 0.4, 0.03, 0), Vector3(0.09, 0.02, 0.6), Color.from_hsv(rng.randf(), 0.7, 1.0), turn, true)
					3:   # chalk: a hopscotch that carries on
						for k in 7: put("box", at + Basis(Vector3.UP, turn) * Vector3((k % 2) * 0.3 - 0.15, 0.012, k * 0.36 - 1.2), Vector3(0.3, 0.015, 0.3), Color.from_hsv(k / 7.0, 0.4, 1.0), turn)
					4:   # cones round nothing
						for k in 3:
							var a := TAU * k / 3.0
							put("cone", at + Vector3(cos(a) * 0.7, 0.35, sin(a) * 0.7), Vector3(0.4, 0.7, 0.4), Color(1.0, 0.4, 0.08))
							put("box", at + Vector3(cos(a) * 0.7, 0.03, sin(a) * 0.7), Vector3(0.45, 0.05, 0.45), Color(0.12, 0.1, 0.1))

# A place on the way down: number counts from the top. Everything is in the place's own space.
func below(number: int, holder: Node3D, half: float, spots: Array) -> void:
	var purple := number >= 3 and number < 8
	var hot := Color(1.0, 0.36, 0.08) if not purple else Color(0.75, 0.25, 1.0)
	var bone := Color(0.8, 0.74, 0.62)
	var flesh := Color(0.45, 0.1, 0.13) if not purple else Color(0.33, 0.1, 0.42)
	for n in spots.size():
		var at := Vector3(spots[n][0], spots[n][1], spots[n][2])
		match (n + number) % 4:
			0:
				for k in 7: _candle(at + Vector3(rng.randf_range(-0.9, 0.9), 0, rng.randf_range(-0.9, 0.9)), rng.randf_range(0.12, 0.6), Color(0.3, 0.05, 0.06) if number > 2 else Color(0.8, 0.75, 0.65), hot)
			1:   # ribs coming up through the floor
				for k in 6:
					for side in [-1.0, 1.0]:
						var root := at + Vector3(side * 0.9, -0.1, k * 0.45 - 1.1)
						rod(root, root + Vector3(side * 0.25, 0.9, 0), 0.1, bone)
						rod(root + Vector3(side * 0.25, 0.9, 0), root + Vector3(-side * 0.45, 1.7, 0), 0.07, bone)
			2:   # it has noticed you
				for k in 4:
					var ball := at + Vector3(rng.randf_range(-0.7, 0.7), 0.2, rng.randf_range(-0.7, 0.7))
					var size := rng.randf_range(0.35, 0.75)
					var up := Vector3(rng.randf_range(-0.6, 0.6), 1, rng.randf_range(-0.6, 0.6)).normalized()
					put("ball", ball, Vector3.ONE * size, Color(0.9, 0.84, 0.78))
					put("ball", ball + up * size * 0.36, Vector3.ONE * size * 0.45, hot, 0.0, true)
					put("ball", ball + up * size * 0.5, Vector3.ONE * size * 0.24, Color(0.02, 0.0, 0.03))
			3:
				for k in 6:
					var a := TAU * k / 6.0
					put("cone", at + Vector3(cos(a), 0.5, sin(a)) * Vector3(0.8, 1, 0.8), Vector3(0.35, rng.randf_range(1.0, 2.0), 0.35), flesh, a, false, false, Vector3(0.2, 0, 0.2))
	# Hanging out of the dark over it, and out of the bottom.
	for k in 16:
		var a := rng.randf() * TAU
		var r := half * rng.randf_range(0.75, 1.1)
		var from := Vector3(cos(a) * r, rng.randf_range(24.0, 40.0), sin(a) * r)
		var to := from - Vector3(0, rng.randf_range(12.0, 22.0), 0)
		rod(from, to, 0.12, Color(0.12, 0.09, 0.1), false, true)
		if k % 2: put("ball", to - Vector3(0, 0.9, 0), Vector3(1.1, 2.2, 1.0), flesh, a, false, true)
		else:
			put("box", to - Vector3(0, 0.5, 0), Vector3(1.0, 1.0, 1.0), Color(0.1, 0.07, 0.08), a, false, true)
			put("ball", to - Vector3(0, 0.5, 0), Vector3.ONE * 1.15, hot, 0.0, true, true)
	for side in 4:
		var out := Vector3(1, 0, 0).rotated(Vector3.UP, side * PI * 0.5)
		for k in 9:
			var lip := out * half + out.cross(Vector3.UP) * (k - 4) / 4.0 * half
			put("cone", lip - Vector3(0, 2.2, 0), Vector3(1.6, -rng.randf_range(3.0, 7.0), 1.6), Color(0.16, 0.1, 0.13), k, false, true)
	_close(holder)

func _vine_large(from: Vector3, long: float) -> void:
	var to := from + Vector3(rng.randf_range(-0.8, 0.8), -long, rng.randf_range(-0.8, 0.8))
	rod(from, to, 0.1, Color(0.15, 0.23, 0.07), false, true)
	var many := int(long * 1.5) + 1
	for k in many:
		var t := (k + 0.4) / many
		put("leaf", from.lerp(to, t) + Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2)), Vector3(1.1, 1.4, 1.1) * lerpf(1.0, 0.45, t) * rng.randf_range(0.75, 1.25), Color(0.15, 0.25, 0.09) * rng.randf_range(0.8, 1.35), rng.randf() * TAU, false, true)

const FALL := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 tint = vec3(0.6, 0.9, 1.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() { VERTEX.x += sin(UV.y * 9.0 + TIME * 2.0) * UV.y * 0.5; VERTEX.x *= 1.0 + UV.y * 0.7; }
void fragment() {
	float run = n(vec2(UV.x * 14.0, UV.y * 7.0 - TIME * 2.6)) * 0.6 + n(vec2(UV.x * 34.0, UV.y * 19.0 - TIME * 4.5)) * 0.4;
	float edge = smoothstep(0.0, 0.18, UV.x) * smoothstep(1.0, 0.82, UV.x);
	ALBEDO = mix(tint * 0.45, vec3(0.95, 1.0, 1.0), smoothstep(0.45, 0.8, run));
	ALPHA = edge * (0.35 + 0.55 * run) * pow(1.0 - UV.y, 0.8);
}
"""
var _water: Shader
func _waterfall(at: Vector3, turn: float, tall: float, hue: Color) -> void:
	if _water == null:
		_water = Shader.new()
		_water.code = FALL
	var sheet := QuadMesh.new()
	sheet.size = Vector2(6.5, tall)
	sheet.subdivide_depth = 12
	var node := MeshInstance3D.new()
	node.mesh = sheet
	var look := ShaderMaterial.new()
	look.shader = _water
	var tint := hue.lerp(Color(0.5, 0.85, 1.0), 0.65)
	look.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	node.material_override = look
	node.position = at - Vector3(0, tall * 0.5, 0)
	node.rotation.y = turn
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 460.0
	add_child(node)

# ---------------------------------------------------------------- between them

# Chains from island to island, and washing on some of them.
func _tethers() -> void:
	var tied := {}
	for island in plan.islands:
		var near: Array = plan.islands.filter(func(o): return o.id != island.id and o.at.distance_to(island.at) < 210.0 and absf(o.at.y - island.at.y) < 90.0 and o.at.y > 100.0)
		near.sort_custom(func(p, q): return p.at.distance_squared_to(island.at) < q.at.distance_squared_to(island.at))
		for other in near.slice(0, 2):
			var key := [mini(island.id, other.id), maxi(island.id, other.id)]
			if tied.has(key): continue
			tied[key] = true
			var way := Vector3(other.at.x - island.at.x, 0, other.at.z - island.at.z).normalized()
			var a: Vector3 = island.at + way * float(island.half) - Vector3(0, 2.5, 0)
			var z: Vector3 = other.at - way * float(other.half) - Vector3(0, 2.5, 0)
			var long := a.distance_to(z)
			if long < 12.0: continue
			var washing: bool = island.band in ["low", "neon"] and tied.size() % 2 == 0
			var many := int(long / (2.6 if washing else 1.9))
			for k in many:
				var t := float(k) / many
				var p := a.lerp(z, t) - Vector3(0, sin(t * PI) * long * 0.13, 0)
				var q := a.lerp(z, (k + 1.0) / many) - Vector3(0, sin((k + 1.0) / many * PI) * long * 0.13, 0)
				if washing:
					rod(p, q, 0.05, Color(0.12, 0.1, 0.12), false, true)
					put("flag", p, Vector3(1.4, rng.randf_range(1.6, 3.0), 0.6), Color.from_hsv(rng.randf(), 0.55, 0.85), atan2(-way.z, way.x), false, true)
				else:
					# One link flat, the next on edge.
					var b := Basis.looking_at((q - p).normalized(), Vector3.UP) * Basis(Vector3.FORWARD, PI * 0.5 * (k % 2))
					_put("box", Transform3D(b * Basis.from_scale(Vector3(1.0, 0.25, p.distance_to(q) * 1.15)), (p + q) * 0.5), Color(0.2, 0.17, 0.16), false, true)

# Pieces of places that did not make it. You can stand on them; no hook holds.
func _wreckage() -> void:
	var made := 0
	for attempt in 2200:
		if made >= 230: break
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 520.0
		var at := Vector3(cos(a) * r, rng.randf_range(120.0, 1330.0), sin(a) * r)
		var band: String = Plan.band_at(at.y).name
		if not band in ["heaven", "space"]: continue     # lower down the air is kept clear: the cities are what you look at
		var size := rng.randf_range(4.0, 13.0)
		if plan._taken(at, size + 5.0): continue
		if plan.shafts.any(func(s): return Vector2(s.x - at.x, s.y - at.z).length() < size + 14.0): continue
		if world.steps_at.any(func(s): return absf(s[0].x - at.x) < size + 6.0 and absf(s[0].z - at.z) < size + 6.0 and absf(s[0].y - at.y) < 26.0): continue
		made += 1
		var turn := rng.randf() * TAU
		var top := at + Vector3(0, size * 0.2, 0)
		if band == "heaven":
			for k in 2: put("cloud", at + Vector3(rng.randf_range(-1, 1) * size, rng.randf_range(-0.2, 0.3) * size, rng.randf_range(-1, 1) * size), Vector3(1.5, 0.8, 1.5) * size * rng.randf_range(0.7, 1.1), Color.WHITE, rng.randf() * TAU)
			continue
		var stone: Color = {"low": Color(0.36, 0.31, 0.29), "wild": Color(0.38, 0.27, 0.17), "neon": Color(0.22, 0.19, 0.3)}.get(band, Color(0.3, 0.25, 0.44))
		put("rock", at, Vector3.ONE * size, stone, turn, false, true)
		var body := StaticBody3D.new()
		body.position = at + Vector3(0, -size * 0.2, 0)
		body.rotation.y = turn
		body.set_meta("slick", true)
		var shape := CollisionShape3D.new()
		var drum := CylinderShape3D.new()
		drum.radius = size * 0.44
		drum.height = size * 0.8
		shape.shape = drum
		body.add_child(shape)
		world.solids.add_child(body)
		match band:
			"low": _ruin(top, size, turn)
			"wild": _tree(top, size, turn)
			"neon": _neon_bit(top, size, turn)
			_:
				for k in 5:
					var c := rng.randf() * TAU
					put("crystal", top + Vector3(cos(c), 0, sin(c)) * size * 0.27 - Vector3(0, 0.3, 0), Vector3.ONE * rng.randf_range(1.5, 4.5), Color.from_hsv(rng.randf_range(0.45, 0.95), 0.6, 1.0), c, k < 2, true)

func _tree(at: Vector3, size: float, turn: float) -> void:
	var tall := size * rng.randf_range(0.7, 1.2)
	var bend := Vector3(cos(turn), 0, sin(turn)) * tall * 0.25
	rod(at - Vector3(0, 0.4, 0), at + Vector3(0, tall * 0.6, 0) + bend * 0.4, tall * 0.1, Color(0.27, 0.17, 0.1), false, true)
	rod(at + Vector3(0, tall * 0.55, 0) + bend * 0.38, at + Vector3(0, tall, 0) + bend, tall * 0.065, Color(0.3, 0.19, 0.11), false, true)
	var leaf := [Color(0.18, 0.38, 0.1), Color(0.75, 0.3, 0.42), Color(0.68, 0.45, 0.12), Color(0.16, 0.42, 0.36)][rng.randi() % 4] as Color
	for k in 7: put("leaf", at + bend + Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(0.75, 1.2), rng.randf_range(-0.4, 0.4)) * tall, Vector3(1.0, 0.75, 1.0) * tall * rng.randf_range(0.5, 0.75), leaf * rng.randf_range(0.8, 1.2), rng.randf() * TAU, false, true)
	for k in 8:
		var a := rng.randf() * TAU
		put("tuft", at + Vector3(cos(a), 0, sin(a)) * size * rng.randf_range(0.1, 0.36), Vector3.ONE * rng.randf_range(0.8, 1.6), Color(0.26, 0.42, 0.12), a, false, true)

func _ruin(at: Vector3, size: float, turn: float) -> void:
	var b := Basis(Vector3.UP, turn)
	match rng.randi() % 3:
		0:   # the corner of a room, still wallpapered
			var paper := Color.from_hsv(rng.randf(), 0.35, 0.6)
			put("box", at + b * Vector3(0, size * 0.22, -size * 0.25), Vector3(size * 0.55, size * 0.46, 0.25), paper, turn, false, true)
			put("box", at + b * Vector3(-size * 0.27, size * 0.16, 0), Vector3(0.25, size * 0.34, size * 0.5), paper * 0.85, turn, false, true)
			put("box", at + b * Vector3(size * 0.06, size * 0.26, -size * 0.23), Vector3(size * 0.16, size * 0.2, 0.1), Color(1.0, 0.85, 0.5), turn, true, true)
			put("box", at + b * Vector3(0, 0.05, 0), Vector3(size * 0.5, 0.1, size * 0.45), Color(0.35, 0.22, 0.13), turn, false, true)
		1:   # a piece of road that goes nowhere, with its lamp
			put("box", at + Vector3(0, 0.1, 0), Vector3(size * 0.6, 0.3, size * 1.1), Color(0.16, 0.15, 0.17), turn, false, true)
			for k in 3: put("box", at + b * Vector3(0, 0.27, (k - 1) * size * 0.33), Vector3(0.25, 0.04, size * 0.17), Color(0.95, 0.75, 0.2), turn, false, true)
			var foot := at + b * Vector3(size * 0.26, 0, 0)
			rod(foot, foot + Vector3(0, 6, 0), 0.16, Color(0.22, 0.22, 0.25), false, true)
			rod(foot + Vector3(0, 6, 0), foot + Vector3(0, 6.3, 0) - b * Vector3(1.8, 0, 0), 0.12, Color(0.22, 0.22, 0.25), false, true)
			put("box", foot + Vector3(0, 6.2, 0) - b * Vector3(1.9, 0, 0), Vector3(0.9, 0.14, 0.4), Color(1.0, 0.8, 0.5), turn, true, true)
		2:   # a chimney and the stairs up to it
			put("box", at + Vector3(0, size * 0.35, 0), Vector3(1.6, size * 0.7, 1.4), Color(0.45, 0.2, 0.15), turn, false, true)
			put("box", at + Vector3(0, size * 0.7, 0), Vector3(1.9, 0.4, 1.7), Color(0.35, 0.16, 0.12), turn, false, true)
			for k in 6: put("box", at + b * Vector3(1.6 + k * 0.1, 0.25 + k * 0.42, 1.6 - k * 0.55), Vector3(1.5, 0.3, 0.6), Color(0.5, 0.46, 0.42), turn, false, true)

func _neon_bit(at: Vector3, size: float, turn: float) -> void:
	var b := Basis(Vector3.UP, turn)
	var hue := Color.from_hsv(rng.randf(), 0.8, 1.0)
	if rng.randf() < 0.5:   # a billboard selling something you cannot read
		put("box", at + Vector3(0, size * 0.55, 0), Vector3(size * 0.95, size * 0.5, 0.35), Color(0.06, 0.05, 0.09), turn, false, true)
		for k in [-0.3, 0.3]: rod(at + b * Vector3(size * k, 0, 0), at + b * Vector3(size * k, size * 0.35, 0), 0.25, Color(0.2, 0.2, 0.26), false, true)
		for k in 6:
			var wide := rng.randf_range(0.1, 0.8) * size
			for side in [-0.2, 0.2]: put("box", at + b * Vector3((wide - size * 0.82) * 0.5, size * (0.36 + k * 0.075), side), Vector3(wide, size * 0.045, 0.04), hue if k % 3 else Color(0.3, 1.0, 0.95), turn, true, true)
	else:   # the top of a tower
		var tall := size * rng.randf_range(0.9, 1.7)
		put("box", at + Vector3(0, tall * 0.5, 0), Vector3(size * 0.42, tall, size * 0.42), Color(0.13, 0.11, 0.19), turn, false, true)
		for y in int(tall / 1.6):
			for side in 4:
				if rng.randf() < 0.45: continue
				var out := (b * Vector3(1, 0, 0)).rotated(Vector3.UP, side * PI * 0.5)
				put("box", at + out * size * 0.212 + out.cross(Vector3.UP) * rng.randf_range(-0.12, 0.12) * size + Vector3(0, 1.0 + y * 1.6, 0), Vector3(0.06, 0.8, size * 0.11), hue if rng.randf() < 0.3 else Color(1.0, 0.85, 0.55), turn + side * PI * 0.5, true, true)
		put("cone", at + Vector3(0, tall + 1.4, 0), Vector3(0.7, 2.8, 0.7), hue, 0.0, true, true)

# ---------------------------------------------------------------- what moves by itself

# Birds in rings round the islands of the wild and heaven: paper cranes further up, fish in space.
func _birds() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in [Vector3(0, 0, -0.6), Vector3(0.12, 0, 0.1), Vector3(-0.12, 0, 0.1), Vector3(-0.12, 0, 0.1), Vector3(0.12, 0, 0.1), Vector3(0, 0, 0.6), Vector3(0.08, 0, -0.2), Vector3(1.0, 0, 0.15), Vector3(0.08, 0, 0.2), Vector3(-0.08, 0, -0.2), Vector3(-0.08, 0, 0.2), Vector3(-1.0, 0, 0.15)]:
		tool.set_normal(Vector3.UP)
		tool.add_vertex(p)
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
varying vec3 c;
void vertex() {
	float a = INSTANCE_CUSTOM.x * 6.2832 + TIME * (0.12 + INSTANCE_CUSTOM.y * 0.1);
	float r = 26.0 + INSTANCE_CUSTOM.z * 30.0;
	vec3 p = VERTEX;
	p.y += abs(p.x) * sin(TIME * (6.0 + INSTANCE_CUSTOM.y * 4.0) + INSTANCE_CUSTOM.w * 20.0) * 0.8;
	float s = sin(a), k = cos(a);
	p = vec3(p.x * k + p.z * s, p.y, -p.x * s + p.z * k);
	VERTEX = p + vec3(k * r, sin(a * 3.0 + INSTANCE_CUSTOM.w * 9.0) * 5.0, -s * r);
	c = COLOR.rgb;
}
void fragment() { ALBEDO = c; }
"""
	var look := ShaderMaterial.new()
	look.shader = shader
	var mesh := tool.commit()
	for island in plan.islands:
		if island.id % 2 and island.band != "heaven": continue
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.use_custom_data = true
		many.mesh = mesh
		many.instance_count = 22
		for i in 22:
			many.set_instance_transform(i, Transform3D(Basis(), Vector3(rng.randf_range(-6, 6), rng.randf_range(-7, 7), rng.randf_range(-6, 6))))
			many.set_instance_custom_data(i, Color(rng.randf() * 0.45, rng.randf(), rng.randf(), rng.randf()))
			many.set_instance_color(i, {"low": Color(0.08, 0.07, 0.09), "wild": Color(0.9, 0.35, 0.2).lerp(Color(1.0, 0.85, 0.3), rng.randf()), "neon": Color(0.3, 1.0, 0.9), "heaven": Color(1, 1, 1)}.get(island.band, Color.from_hsv(rng.randf(), 0.5, 1.0)))
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.material_override = look
		node.position = island.at + Vector3(0, 30.0 if not island.flip else -40.0, 0)
		node.custom_aabb = AABB(Vector3(-70, -20, -70), Vector3(140, 40, 140))
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = 330.0
		add_child(node)

# Paper lanterns let go somewhere under platform 0, still rising.
func _lanterns() -> void:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, shadows_disabled;
varying vec3 c;
void vertex() {
	float y = mod(INSTANCE_CUSTOM.x * 1300.0 + TIME * (1.5 + INSTANCE_CUSTOM.y * 2.0), 1300.0);
	VERTEX += vec3(sin(TIME * 0.2 + INSTANCE_CUSTOM.z * 40.0) * 7.0, y, cos(TIME * 0.17 + INSTANCE_CUSTOM.w * 40.0) * 7.0);
	c = COLOR.rgb * (0.85 + 0.15 * sin(TIME * 5.0 + INSTANCE_CUSTOM.z * 60.0)) * (0.75 + 0.5 * UV.y);
}
void fragment() { ALBEDO = c; }
"""
	var look := ShaderMaterial.new()
	look.shader = shader
	var paper := CylinderMesh.new()
	paper.top_radius = 0.62
	paper.bottom_radius = 0.42
	paper.height = 1.3
	paper.radial_segments = 8
	paper.rings = 1
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = paper
	many.instance_count = 420
	for i in 420:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 520.0
		many.set_instance_transform(i, Transform3D(Basis(), Vector3(cos(a) * r, 40.0, sin(a) * r)))
		many.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
		many.set_instance_color(i, Color(1.0, 0.62, 0.25).lerp([Color(1.0, 0.3, 0.3), Color(1.0, 0.85, 0.45), Color(0.9, 0.5, 1.0)][i % 3], rng.randf() * 0.7))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = look
	node.custom_aabb = AABB(Vector3(-560, 0, -560), Vector3(1120, 1400, 1120))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
