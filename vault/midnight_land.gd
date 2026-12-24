extends RefCounted
# Midnight Interchange's mountain: the ground, the cedar forest on it, the stream, the footpath to the
# summit and the country beyond the boundary. Heights come from midnight_plan.gd.

const Plan := preload("res://vault/midnight_plan.gd")
const X0 := -500.0
const X1 := 500.0
const Z0 := -480.0
const Z1 := 420.0
const CELL := 5.0
const NX := 201
const NZ := 181

var heights := PackedFloat32Array()
var root: Node3D
var skin: ShaderMaterial

func _init() -> void:
	skin = ShaderMaterial.new()
	skin.shader = load("res://vault/midnight_land.gdshader")
	skin.set_shader_parameter("concrete_tex", load("res://art/tex/concrete.jpg"))
	skin.set_shader_parameter("road_tex", load("res://art/tex/road.jpg"))

func h(i: int, j: int) -> float:
	return heights[clampi(j, 0, NZ - 1) * NX + clampi(i, 0, NX - 1)]

# The ground as it is drawn and walked on, between the corners of its two triangles.
func ground(x: float, z: float) -> float:
	var u := clampf((x - X0) / CELL, 0.0, NX - 1.001)
	var v := clampf((z - Z0) / CELL, 0.0, NZ - 1.001)
	var i := int(u)
	var j := int(v)
	u -= i
	v -= j
	var b := h(i + 1, j)
	var c := h(i, j + 1)
	if u + v <= 1.0:
		var a := h(i, j)
		return a + (b - a) * u + (c - a) * v - 0.07
	var d := h(i + 1, j + 1)
	return d + (c - d) * (1.0 - u) + (b - d) * (1.0 - v) - 0.07

func _normal(i: int, j: int) -> Vector3:
	return Vector3(h(i - 1, j) - h(i + 1, j), CELL * 2.0, h(i, j - 1) - h(i, j + 1)).normalized()

# What somebody has made of the ground: paving in the city, trodden earth in the village.
func _tint(x: float, z: float, y: float) -> Color:
	if z > -46.0 and y < 0.6:
		return Color(0.25, 0.24, 0.26, 1.0)
	if x > 145.0 and x < 325.0 and z > -200.0 and z < -134.0:
		return Color(0.30, 0.27, 0.23, 0.85)
	if y < 0.6 and z > -136.0 and x > -296.0 and x < 334.0:
		return Color(0.25, 0.225, 0.17, 0.75 if x > 90.0 else 0.3)
	if y > 55.5 and y < 56.6 and x > 4.0 and x < 76.0 and z > -364.0 and z < -306.0:
		return Color(0.30, 0.29, 0.28, 0.9)
	return Color(0.2, 0.2, 0.2, 0.0)

func build(parent: Node3D, noise: FastNoiseLite, index: Dictionary) -> void:
	root = parent
	heights.resize(NX * NZ)
	for j in NZ:
		for i in NX:
			heights[j * NX + i] = Plan.height(noise, index, X0 + i * CELL, Z0 + j * CELL)
	var faces := PackedVector3Array()
	var tools := {}
	for j in NZ - 1:
		for i in NX - 1:
			var x := X0 + i * CELL
			var z := Z0 + j * CELL
			# The hillside stops short of a tunnel mouth: the portal wall covers the gap.
			var mouth := false
			for t: Array in Plan.TUNNELS:
				var along: Vector2 = (t[1] - t[0]).normalized()
				for end: Vector2 in [t[0], t[1]]:
					var off := Vector2(x + CELL * 0.5, z + CELL * 0.5) - end
					if absf(off.dot(along)) < CELL * 0.75 and absf(off.dot(along.orthogonal())) < Plan.WIDTH + 6.0:
						mouth = true
			if mouth:
				continue
			var key := Vector2i(i / 40, j / 45)
			if not tools.has(key):
				tools[key] = SurfaceTool.new()
				tools[key].begin(Mesh.PRIMITIVE_TRIANGLES)
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1)]:
				var a := i + q.x
				var b := j + q.y
				var p := Vector3(X0 + a * CELL, h(a, b) - 0.07, Z0 + b * CELL)
				tools[key].set_normal(_normal(a, b))
				tools[key].set_color(_tint(p.x, p.z, p.y))
				tools[key].add_vertex(p)
				faces.append(p)
	for key: Vector2i in tools:
		_show(tools[key], "Land%d_%d" % [key.x, key.y], skin)
	var body := StaticBody3D.new()
	body.name = "LandBody"
	var shape := CollisionShape3D.new()
	var concave := ConcavePolygonShape3D.new()
	concave.backface_collision = true
	concave.set_faces(faces)
	shape.shape = concave
	body.add_child(shape)
	root.add_child(body)
	_beyond(noise)

func _show(tool: SurfaceTool, label: String, material: Material, shadow := true) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = tool.commit()
	node.material_override = material
	if not shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)
	return node

# The range goes on past the boundary: the same land, climbing, in cells of 25 m and then 75 m.
func _far_height(noise: FastNoiseLite, x: float, z: float) -> float:
	var out := maxf(maxf(absf(x) - 500.0, -480.0 - z), 0.0)
	var here := Plan.wild(noise, x, z)
	if absf(x) <= 500.0 and z >= -480.0:
		return ground(x, z)
	var edge := ground(clampf(x, X0, X1), clampf(z, Z0, Z1))
	var north := smoothstep(-70.0, -330.0, z)
	var ridge := (noise.get_noise_2d(x * 0.35, z * 0.35) * 0.5 + 0.62) * 190.0 + noise.get_noise_2d(x * 1.3, z * 1.3) * 34.0
	var land := here + ridge * smoothstep(20.0, 420.0, out) * lerpf(0.32, 1.0, north) * smoothstep(10.0, -90.0, z)
	return lerpf(edge, land, smoothstep(0.0, 60.0, out))

func _beyond(noise: FastNoiseLite) -> void:
	for band: Array in [[25.0, 700.0, -680.0], [75.0, 1400.0, -1430.0]]:
		var step: float = band[0]
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var cols := int(band[1] * 2.0 / step)
		var rows := int((-5.0 - band[2]) / step)
		var got := {}
		var at := func(i: int, j: int) -> Vector3:
			var key := Vector2i(i, j)
			if not got.has(key):
				var x: float = -band[1] + i * step
				var z: float = band[2] + j * step
				got[key] = Vector3(x, _far_height(noise, x, z) - 0.09 - (6.0 if step > 50.0 and absf(x) < 720.0 and z > -700.0 else 0.0), z)
			return got[key]
		for j in rows:
			for i in cols:
				var x: float = -band[1] + (i + 0.5) * step
				var z: float = band[2] + (j + 0.5) * step
				if absf(x) < 500.0 and z > -480.0:
					continue
				if step > 50.0 and absf(x) < 640.0 and z > -620.0:
					continue
				for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1)]:
					var a := i + q.x
					var b := j + q.y
					var l: Vector3 = at.call(a - 1, b)
					var r: Vector3 = at.call(a + 1, b)
					var u: Vector3 = at.call(a, b - 1)
					var d: Vector3 = at.call(a, b + 1)
					tool.set_normal(Vector3(l.y - r.y, step * 2.0, u.y - d.y).normalized())
					tool.set_color(Color(0.055, 0.085, 0.045, 0.85))       # seen from here it is all treetops
					tool.add_vertex(at.call(a, b))
		_show(tool, "Beyond%d" % int(step), skin, false)

# ---------------------------------------------------------------- trees

# One cedar, a metre tall: skirts of drooping branches round a trunk. `rows` and `sides` set its cost.
static func cedar(seed_: int, rows: int, sides: int, slim: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var put := func(p: Vector3, n: Vector3, c: Color) -> void:
		tool.set_normal(n)
		tool.set_color(c)
		tool.add_vertex(p)
	var bark := Color(0.17, 0.115, 0.08)
	for k in 5:
		var a0 := TAU * k / 5.0
		var a1 := TAU * (k + 1) / 5.0
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		for v: Array in [[d0 * 0.022, d0], [d0 * 0.012 + Vector3.UP * 0.5, d0], [d1 * 0.022, d1], [d1 * 0.022, d1], [d0 * 0.012 + Vector3.UP * 0.5, d0], [d1 * 0.012 + Vector3.UP * 0.5, d1]]:
			put.call(v[0], v[1], bark)
	for r in rows:
		var t := float(r) / rows
		var top := lerpf(0.42, 1.0, float(r + 1) / rows)
		var foot := lerpf(0.16, 0.86, pow(t, 0.92))
		var wide := slim * lerpf(1.0, 0.24, pow(t, 0.85)) * rng.randf_range(0.9, 1.1)
		var lean := Vector3(rng.randf_range(-0.01, 0.01), 0, rng.randf_range(-0.01, 0.01))
		var spin := rng.randf() * TAU
		var rim: Array = []
		for k in sides * 2:
			var a := spin + TAU * k / (sides * 2)
			var out := wide * (rng.randf_range(0.92, 1.12) if k % 2 == 0 else rng.randf_range(0.52, 0.68))
			rim.append(Vector3(cos(a) * out, foot + (0.0 if k % 2 == 0 else 0.045) + rng.randf_range(-0.012, 0.012), sin(a) * out) + lean)
		var tip := Vector3(0, top, 0) + lean
		var dark := Color(0.050, 0.082, 0.040).lerp(Color(0.085, 0.130, 0.052), t)
		for k in sides * 2:
			var p: Vector3 = rim[k]
			var q: Vector3 = rim[(k + 1) % (sides * 2)]
			var np := Vector3(p.x, wide * 0.7, p.z).normalized()
			var nq := Vector3(q.x, wide * 0.7, q.z).normalized()
			put.call(tip, Vector3(np.x + nq.x, 1.2, np.z + nq.z).normalized(), dark * 0.62)
			put.call(p, np, dark * (1.75 if k % 2 == 0 else 0.8))
			put.call(q, nq, dark * (0.8 if k % 2 == 0 else 1.75))
	return tool.commit()

# A fern or a tussock: blades leaning out of one spot.
static func fern(seed_: int, col: Color) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 9:
		var a := TAU * k / 9.0 + rng.randf() * 0.4
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x) * 0.13
		var mid := out * rng.randf_range(0.35, 0.5) + Vector3.UP * rng.randf_range(0.45, 0.7)
		var end := out * rng.randf_range(0.8, 1.05) + Vector3.UP * rng.randf_range(0.15, 0.45)
		for v: Array in [[Vector3.ZERO, 0.5], [mid - side, 1.0], [mid + side, 1.0], [mid - side, 1.0], [end, 1.4], [mid + side, 1.0]]:
			tool.set_normal((Vector3.UP + out * 0.4).normalized())
			tool.set_color(col * float(v[1]))
			tool.add_vertex(v[0])
	return tool.commit()

static func boulder(seed_: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var ball := SphereMesh.new()
	ball.radial_segments = 9
	ball.rings = 5
	ball.radius = 1.0
	ball.height = 2.0
	var arrays := ball.get_mesh_arrays()
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var cuts: Array = []
	for i in 7:
		cuts.append([Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 1), rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.55, 0.85)])
	for i in v.size():
		for cut: Array in cuts:
			var over: float = v[i].dot(cut[0]) - cut[1]
			if over > 0.0:
				v[i] -= cut[0] * over
		v[i] *= Vector3(1.15, 0.8, 0.95)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(0, index.size(), 3):
		var a := v[index[k]]
		var b := v[index[k + 1]]
		var c := v[index[k + 2]]
		var n := (c - a).cross(b - a)
		if n.length() < 0.0001:
			continue
		n = n.normalized()
		var col := Color(0.25, 0.235, 0.21).lerp(Color(0.11, 0.15, 0.06), clampf(n.y - 0.35, 0.0, 0.6)) * rng.randf_range(0.85, 1.1)
		for p in [a, b, c]:
			tool.set_normal(n)
			tool.set_color(col)
			tool.add_vertex(p)
	return tool.commit()

func _many(mesh: Mesh, spots: Array, tints: Array, near: float, far: float, label: String) -> void:
	if spots.is_empty():
		return
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = mesh
	multi.instance_count = spots.size()
	for i in spots.size():
		multi.set_instance_transform(i, spots[i])
		multi.set_instance_color(i, tints[i])
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = multi
	node.material_override = _leaf()
	node.visibility_range_begin = near
	node.visibility_range_end = far
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)

var leaf_mat: StandardMaterial3D
func _leaf() -> StandardMaterial3D:
	if leaf_mat == null:
		leaf_mat = StandardMaterial3D.new()
		leaf_mat.vertex_color_use_as_albedo = true
		leaf_mat.roughness = 1.0
		leaf_mat.metallic_specular = 0.1
		leaf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return leaf_mat

# Whether something is built, or walked, or running here.
func _kept(x: float, z: float) -> bool:
	for p: Array in Plan.PADS:
		if x > p[0] - 3.0 and x < p[1] + 3.0 and z > p[2] - 3.0 and z < p[3] + 3.0:
			return true
	for p: Array in Plan.SHELVES:
		if x > p[0] - 4.0 and x < p[1] + 4.0 and z > p[2] - 3.0 and z < p[3] + 8.0:
			return true
	return (x > -24.0 and x < 60.0 and z > -326.0 and z < -126.0 and Plan.trail(x, z).x < 3.2) or (x > -140.0 and x < 20.0 and z < -130.0 and Plan.from_stream(x, z) < 6.0)

const PATCH := 125.0

# The lookouts look out: nothing tall grows in front of the summit's platform or of Kirimi.
func _in_view(x: float, z: float, y: float) -> bool:
	if z > -311.0 and z < -215.0 and absf(x - 61.0) < 16.0 + (z + 311.0) * 0.35:
		return y + 15.0 > 57.0 - (z + 311.0) * 0.12
	if x < -354.0 and x > -440.0 and absf(z + 252.0) < 22.0 + (-354.0 - x) * 0.35:
		return y + 15.0 > 41.5 - (-354.0 - x) * 0.12
	return false

func forest(everything: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3301
	var near := [cedar(1, 7, 6, 0.17), cedar(2, 6, 6, 0.21), cedar(3, 8, 6, 0.145)]
	var far := [cedar(1, 3, 3, 0.18), cedar(2, 3, 3, 0.22), cedar(3, 3, 3, 0.155)]
	var ferns := [fern(5, Color(0.10, 0.17, 0.055)), fern(6, Color(0.20, 0.19, 0.075))]
	var stones := [boulder(3), boulder(8)]
	var trees := {}
	var low := {}
	var rocks := {}
	var trunk := CylinderShape3D.new()
	trunk.radius = 0.36
	trunk.height = 6.0
	var bodies := {}
	var add := func(into: Dictionary, key: Array, spot: Transform3D, tint: Color) -> void:
		if not into.has(key):
			into[key] = [[], []]
		into[key][0].append(spot)
		into[key][1].append(tint)
	var x := X0 + 4.0
	while x < X1 - 3.0:
		var z := Z0 + 4.0
		while z < 190.0:
			var px := x + rng.randf_range(-3.2, 3.2)
			var pz := z + rng.randf_range(-3.2, 3.2)
			z += 7.6
			var spur := Vector2(px + 430.0, pz - 104.0).length() < 82.0
			if pz > -74.0 and not spur:
				continue
			var y := ground(px, pz)
			if spur and y < 1.4:
				continue
			var clear: float = Plan.Line.clearance(everything, px, pz)
			var key_at := Vector2i(floori(px / PATCH), floori(pz / PATCH))
			var slope := maxf(absf(ground(px + 4.0, pz) - y), absf(ground(px, pz + 4.0) - y)) / 4.0
			if Plan.tunnelled(px, pz, 6.0) >= 0 and (y < 13.5 or absf(y - 62.0) < 7.5):
				continue
			if _kept(px, pz) or _in_view(px, pz, y):
				continue
			for k in 2:         # what grows under and between them
				var fx := px + rng.randf_range(-3.5, 3.5)
				var fz := pz + rng.randf_range(-3.5, 3.5)
				if slope < 0.8 and Plan.Line.clearance(everything, fx, fz) > 2.0 and not _kept(fx, fz):
					var n := rng.randi() % 2
					add.call(low, [n, key_at], Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.5)), Vector3(fx, ground(fx, fz) - 0.05, fz)), Color.WHITE * rng.randf_range(0.8, 1.2))
			if (slope > 0.75 and rng.randf() < 0.5 and clear > 2.5) or (clear > 4.0 and rng.randf() < 0.035):
				var n := rng.randi() % 2
				add.call(rocks, [n, key_at], Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, 0)).scaled(Vector3.ONE * rng.randf_range(0.7, 2.6)), Vector3(px, y - 0.1, pz)), Color.WHITE * rng.randf_range(0.8, 1.15))
				continue
			if slope > 1.35 or clear < 5.2 or rng.randf() < 0.08:
				continue
			var kind := rng.randi() % 3
			var tall := rng.randf_range(10.0, 19.0) * (0.72 if clear < 9.0 else 1.0)
			var spot := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(tall, tall, tall)), Vector3(px, y - 0.25, pz))
			add.call(trees, [kind, key_at], spot, Color(rng.randf_range(0.8, 1.35), rng.randf_range(0.85, 1.15), rng.randf_range(0.8, 1.1)))
			if not bodies.has(key_at):
				var body := StaticBody3D.new()
				body.name = "Trunks%d_%d" % [key_at.x, key_at.y]
				root.add_child(body)
				bodies[key_at] = [body]
			var owner: int = bodies[key_at][0].create_shape_owner(bodies[key_at][0])
			bodies[key_at][0].shape_owner_set_transform(owner, Transform3D(Basis(), Vector3(px, y + 2.6, pz)))
			bodies[key_at][0].shape_owner_add_shape(owner, trunk)
		x += 7.6
	# Past the boundary they are only looked at.
	var noise := Plan.noise()
	for i in 5200:
		var fx := rng.randf_range(-820.0, 820.0)
		var fz := rng.randf_range(-800.0, -76.0)
		if absf(fx) < 502.0 and fz > -482.0:
			continue
		var tall := rng.randf_range(13.0, 22.0)
		add.call(trees, [3 + rng.randi() % 3, Vector2i(floori(fx / 320.0), floori(fz / 320.0))], Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(tall, tall, tall)), Vector3(fx, _far_height(noise, fx, fz) - 1.2, fz)), Color(rng.randf_range(0.8, 1.2), 1.0, 0.95))
	for key: Array in trees:
		if key[0] > 2:
			_many(far[key[0] - 3], trees[key][0], trees[key][1], 0.0, 0.0, "FarTrees")
		else:
			_many(near[key[0]], trees[key][0], trees[key][1], 0.0, 230.0, "Trees")
			_many(far[key[0]], trees[key][0], trees[key][1], 230.0, 0.0, "TreesAfar")
	for key: Array in low:
		_many(ferns[key[0]], low[key][0], low[key][1], 0.0, 130.0, "Ferns")
	for key: Array in rocks:
		_many(stones[key[0]], rocks[key][0], rocks[key][1], 0.0, 420.0, "Rocks")

# ---------------------------------------------------------------- water and the way up

# The stream down its bed, with falls where it drops, and the pool at the foot of it.
func stream(water: Material, k) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var line: Array = []
	for i in Plan.STREAM.size() - 1:
		var a := Vector2(Plan.STREAM[i][0], Plan.STREAM[i][1])
		var b := Vector2(Plan.STREAM[i + 1][0], Plan.STREAM[i + 1][1])
		var n := int(a.distance_to(b) / 4.0)
		for q in n:
			line.append(a.lerp(b, float(q) / n))
	line.append(Vector2(-18.0, -146.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 71
	var last: Array = []
	for i in line.size():
		var p: Vector2 = line[i] + Vector2(sin(i * 0.7), cos(i * 0.9)) * 0.8
		var way: Vector2 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		var side := Vector2(-way.y, way.x) * (2.4 + 0.7 * sin(i * 1.3))
		var y := ground(p.x, p.y) + 0.5
		if not last.is_empty():
			y = minf(y, last[2].y)
		var now := [Vector3(p.x - side.x, y, p.y - side.y), Vector3(p.x + side.x, y, p.y + side.y), Vector3(p.x, y, p.y)]
		if not last.is_empty():
			for v: Array in [[last[0], 0], [now[0], 1], [last[1], 0], [last[1], 0], [now[0], 1], [now[1], 1]]:
				tool.set_normal(Vector3.UP)
				tool.set_uv(Vector2(0.0 if v[0] == last[0] or v[0] == now[0] else 1.0, (i + v[1]) * 0.8))
				tool.add_vertex(v[0])
		last = now
		if i % 2 == 0 and i > 2:
			for s in [-1.0, 1.0]:
				var at := Vector3(p.x + side.x * s * 1.15, 0, p.y + side.y * s * 1.15)
				k.drum("rock", Vector3(at.x, ground(at.x, at.z) - 0.3, at.z), rng.randf_range(0.6, 1.3), 0.4, rng.randf_range(0.7, 1.4), Color(0.34, 0.33, 0.31), true, 7)
	for q in 20:     # the pool
		var a0 := TAU * q / 20.0
		var a1 := TAU * (q + 1) / 20.0
		for v: Vector3 in [Vector3(-18, 0.42, -146), Vector3(-18 + cos(a0) * 8.6, 0.42, -146 + sin(a0) * 6.4), Vector3(-18 + cos(a1) * 8.6, 0.42, -146 + sin(a1) * 6.4)]:
			tool.set_normal(Vector3.UP)
			tool.set_uv(Vector2(v.x, v.z) * 0.12)
			tool.add_vertex(v)
	_show(tool, "Stream", water, false)

func trail(k) -> Array:
	var way: Array = []
	for i in Plan.TRAIL.size() - 1:
		var n := int(Plan.TRAIL[i].distance_to(Plan.TRAIL[i + 1]) / 1.5)
		for q in n:
			way.append(Plan.TRAIL[i].lerp(Plan.TRAIL[i + 1], float(q) / n))
	way.append(Plan.TRAIL[-1])
	var nodes: Array = []
	for i in way.size() - 1:
		var p: Vector2 = way[i]
		var d: Vector2 = (way[i + 1] - p).normalized()
		var yaw := atan2(d.x, d.y)
		var y := ground(p.x, p.y)
		# Log steps let into the slope, gravel between them.
		k.box("paint", Vector3(p.x, y - 0.02, p.y), Vector3(2.3, 0.16, 0.2), Color(0.30, 0.21, 0.14), false, Vector3(0, yaw, 0))
		if i % 2 == 0:
			k.box("rock", Vector3(p.x + d.x * 0.7, ground(p.x + d.x * 0.7, p.y + d.y * 0.7) - 0.03, p.y + d.y * 0.7), Vector3(1.7, 0.09, 1.1), Color(0.36, 0.33, 0.28), false, Vector3(0, yaw, 0))
		if i % 4 == 0:
			var s := Vector2(-d.y, d.x) * 1.45
			var q := p + s
			k.box("paint", Vector3(q.x, ground(q.x, q.y) + 0.4, q.y), Vector3(0.12, 0.95, 0.12), Color(0.26, 0.18, 0.13), false)
			var next: Vector2 = way[mini(i + 4, way.size() - 1)] + s
			var a := Vector3(q.x, ground(q.x, q.y) + 0.72, q.y)
			var b := Vector3(next.x, ground(next.x, next.y) + 0.72, next.y)
			if a.distance_to(b) < 8.0:
				k.tube("paint", a, b, 0.035, Color(0.52, 0.45, 0.33), false, 5)
		if i % 9 == 0:
			nodes.append(Vector3(p.x, y + 0.2, p.y))
	nodes.append(Vector3(Plan.TRAIL[-1].x, 56.2, Plan.TRAIL[-1].y))
	return nodes
