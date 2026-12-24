extends RefCounted
# Rideable concrete: curved transitions and poured height fields, drawn and collided from the same
# triangles so what you see is what you roll on. Also the flat ground with pits left out of it.
const Builder := preload("res://arena_builder.gd")

static var _n := 0

static func _body(s, label: String, verts: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array, indices: PackedInt32Array, mat: StandardMaterial3D, at := Transform3D.IDENTITY) -> void:
	_n += 1
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var body := StaticBody3D.new()
	body.name = "%s%d" % [label, _n]
	body.transform = at
	var drawn := MeshInstance3D.new()
	drawn.mesh = mesh
	drawn.material_override = mat
	body.add_child(drawn)
	var shape := CollisionShape3D.new()
	var faces := PackedVector3Array()
	for i in indices:
		faces.append(verts[i])
	var poly := ConcavePolygonShape3D.new()
	poly.backface_collision = true
	poly.set_faces(faces)
	shape.shape = poly
	body.add_child(shape)
	s.root.add_child(body)

# A floor whose height is `height.call(x, z)`, sampled every `step` metres. With `whole` the
# material's picture is stretched once over the rectangle instead of tiling.
static func field(s, x0: float, x1: float, z0: float, z1: float, step: float, height: Callable, mat: StandardMaterial3D, whole := false) -> void:
	var nx := int(ceil((x1 - x0) / step))
	var nz := int(ceil((z1 - z0) / step))
	var tile := float(mat.get_meta("tile", 4.0))
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for j in nz + 1:
		var z := minf(z0 + j * step, z1)
		for i in nx + 1:
			var x := minf(x0 + i * step, x1)
			verts.append(Vector3(x, height.call(x, z), z))
			var dx: float = height.call(x + 0.2, z) - height.call(x - 0.2, z)
			var dz: float = height.call(x, z + 0.2) - height.call(x, z - 0.2)
			normals.append(Vector3(-dx / 0.4, 1.0, -dz / 0.4).normalized())
			uvs.append(Vector2((x - x0) / (x1 - x0), (z - z0) / (z1 - z0)) if whole else Vector2(x, z) / tile)
	for j in nz:
		for i in nx:
			var a := j * (nx + 1) + i
			var b := a + nx + 1
			indices.append_array([a, a + 1, b, a + 1, b + 1, b])
	_body(s, "Pour", verts, normals, uvs, indices, mat)

# A quarter pipe. `foot` is the middle of its floor edge; it climbs towards local -Z turned by `yaw`
# to `height`, leaving the floor flat and reaching `degrees` at the lip. Returns the lip's middle.
static func quarter(s, foot: Vector3, yaw: float, width: float, height: float, degrees: float, mat: StandardMaterial3D, coping: StandardMaterial3D = null) -> Vector3:
	var top := deg_to_rad(degrees)
	var radius := height / (1.0 - cos(top))
	var tile := float(mat.get_meta("tile", 4.0))
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
		var base := verts.size()
		for p: Vector3 in [a, b, c, d]:
			verts.append(p)
			normals.append(n)
			uvs.append(Vector2(p.x + p.z * 0.3, p.z + p.y) / tile)
		indices.append_array([base, base + 1, base + 2, base + 1, base + 3, base + 2])
	var half := width * 0.5
	var steps := 14
	for i in steps:
		var t0 := top * i / steps
		var t1 := top * (i + 1) / steps
		var p := Vector3(0, radius * (1.0 - cos(t0)), -radius * sin(t0))
		var q := Vector3(0, radius * (1.0 - cos(t1)), -radius * sin(t1))
		var n := Vector3(0, cos((t0 + t1) * 0.5), sin((t0 + t1) * 0.5))
		var left := Vector3(half, 0, 0)
		quad.call(q - left, q + left, p - left, p + left, n)
		# The two cheeks under this slice of curve.
		var floor_p := Vector3(0, 0, p.z)
		var floor_q := Vector3(0, 0, q.z)
		quad.call(p - left, floor_p - left, q - left, floor_q - left, Vector3.LEFT)
		quad.call(q + left, floor_q + left, p + left, floor_p + left, Vector3.RIGHT)
	var lip := Vector3(0, height, -radius * sin(top))
	var across := Vector3(half, 0, 0)
	var down := Vector3(0, height, 0)
	quad.call(lip + across, lip - across, lip + across - down, lip - across - down, Vector3.FORWARD)
	var at := Transform3D(Basis(Vector3.UP, yaw), foot)
	_body(s, "Transition", verts, normals, uvs, indices, mat, at)
	if coping != null:
		Builder.add_detail(s.root, "Coping%d" % _n, at * lip, Vector3(width, 0.1, 0.12), coping, Vector3(0, yaw, 0))
	return at * lip

# The fill under a ramp that climbs along x from `foot` to `top`: a poured wedge, a hair inside the
# ramp's own slab, so a launch in the open has sides and a back instead of being a tilted plank.
static func wedge(s, foot: Vector3, top: Vector3, width: float, mat: StandardMaterial3D) -> void:
	var tile := float(mat.get_meta("tile", 4.0))
	var half := width * 0.5 - 0.02
	var way := signf(top.x - foot.x)
	var dip := 0.06
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var near := Vector3(foot.x + way * dip * absf(top.x - foot.x) / (top.y - foot.y), foot.y, foot.z)
	var high := Vector3(top.x - way * 0.02, top.y - dip, top.z)
	var low := Vector3(high.x, foot.y, high.z)
	var side := Vector3(0, 0, half)
	for face in [[near - side, high - side, low - side, Vector3.FORWARD], [near + side, low + side, high + side, Vector3.BACK],
			[high - side, high + side, low - side, Vector3(way, 0, 0)], [low - side, high + side, low + side, Vector3(way, 0, 0)],
			[near - side, near + side, high - side, Vector3.UP], [high - side, near + side, high + side, Vector3.UP]]:
		var normal: Vector3 = face[3]
		var tri := [face[0], face[1], face[2]]
		# Godot draws clockwise faces: turn the ones that come out facing inwards.
		if (tri[1] - tri[0]).cross(tri[2] - tri[0]).dot(normal) > 0.0:
			tri = [face[0], face[2], face[1]]
		for p: Vector3 in tri:
			indices.append(verts.size())
			verts.append(p)
			normals.append(normal)
			uvs.append(Vector2(p.x + p.z * absf(normal.x), p.y if normal.y == 0.0 else p.z) / tile)
	_body(s, "Wedge", verts, normals, uvs, indices, mat)

# The outward run of a quarter pipe of that height and lip angle.
static func run_of(height: float, degrees: float) -> float:
	var top := deg_to_rad(degrees)
	return height / (1.0 - cos(top)) * sin(top)

# Flat ground (or a floor slab) over a rectangle, with rectangles [x0, x1, z0, z1] left out.
static func slab(s, rect: Array, holes: Array, y0: float, y1: float, mat: StandardMaterial3D) -> void:
	var zs := [rect[2], rect[3]]
	for h: Array in holes:
		for z in [h[2], h[3]]:
			if z > rect[2] and z < rect[3] and not z in zs:
				zs.append(z)
	zs.sort()
	for k in zs.size() - 1:
		var za: float = zs[k]
		var zb: float = zs[k + 1]
		var cuts: Array = []
		for h: Array in holes:
			if h[2] < zb and h[3] > za:
				cuts.append([h[0], h[1]])
		cuts.sort_custom(func(a, b): return a[0] < b[0])
		var x: float = rect[0]
		for c: Array in cuts:
			if c[0] > x:
				s.box(x, minf(c[0], rect[1]), za, zb, y0, y1, mat)
			x = maxf(x, c[1])
		if x < rect[1]:
			s.box(x, rect[1], za, zb, y0, y1, mat)
