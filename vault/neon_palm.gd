extends RefCounted
# The palms of Neon Shores: a ringed trunk that leans a little, a skirt of dead fronds, and drooping
# green ones cut into leaflets. Six shapes, each made once and shared. No collision: see palm().

static var _made := {}

# Hands the kit the parts of palm `n`, under the name it is then placed by.
static func ready_in(kit, n: int) -> String:
	var name := "palm_%d" % posmod(n, 6)
	if not _made.has(name):
		_made[name] = _grow(posmod(n, 6))
	if not kit._props.has(name):
		kit._props[name] = _made[name]
	return name

static func _grow(n: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 771 + n
	var tall: float = [7.6, 6.9, 6.4, 6.0, 5.2, 4.6][n]
	var lean: float = [0.5, 0.2, 1.5, 0.8, 0.3, 0.6][n]
	var bark := SurfaceTool.new()
	var dead := SurfaceTool.new()
	var leaf := SurfaceTool.new()
	for st: SurfaceTool in [bark, dead, leaf]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spine := func(t: float) -> Vector3: return Vector3(lean * t * t, tall * t, 0)
	# The trunk: rings that flare a little at each old leaf scar.
	var rings: Array = []
	var steps := 13
	for i in steps + 1:
		var t := i / float(steps)
		var r := lerpf(0.21, 0.12, t) * (1.45 if i == 0 else 1.0)
		rings.append([spine.call(t), r])
		if i < steps:
			rings.append([spine.call(t + 0.8 / steps), r * 1.16])
	for i in rings.size() - 1:
		for k in 7:
			var a := TAU * k / 7.0
			var b := TAU * (k + 1) / 7.0
			var p: Array = []
			for pair: Array in [[i, a], [i + 1, a], [i + 1, b], [i, b]]:
				var d := Vector3(cos(pair[1]), 0, sin(pair[1]))
				p.append([rings[pair[0]][0] + d * rings[pair[0]][1], d])
			for j: int in [0, 1, 2, 0, 2, 3]:
				bark.set_normal(p[j][1])
				bark.add_vertex(p[j][0])
	var crown: Vector3 = spine.call(1.0)
	for k in 9:
		_frond(dead, crown + Vector3.DOWN * 0.15, TAU * k / 9.0 + rng.randf(), -1.05 - rng.randf() * 0.3, 1.25, 0.5, 5)
	for k in 18:
		var tier := k % 3
		_frond(leaf, crown + Vector3.UP * tier * 0.05, TAU * k / 18.0 * 1.0 + rng.randf_range(-0.12, 0.12), [0.95, 0.5, 0.05][tier] + rng.randf_range(-0.12, 0.12), [2.3, 2.9, 2.7][tier] * rng.randf_range(0.9, 1.08), 1.0, 12)
	var parts: Array = []
	for spec: Array in [[bark, "palmBark"], [dead, "palmDead"], [leaf, "leafsPalm"]]:
		var mat := StandardMaterial3D.new()
		mat.resource_name = spec[1]
		var mesh: ArrayMesh = (spec[0] as SurfaceTool).commit()
		mesh.surface_set_material(0, mat)
		parts.append([mesh, Transform3D.IDENTITY])
	return parts

# One frond: the rib rises at `rise`, then its own weight takes it over; leaflets hang either side.
static func _frond(st: SurfaceTool, from: Vector3, yaw: float, rise: float, length: float, spread: float, segs: int) -> void:
	var out := Vector3(cos(yaw), 0, sin(yaw))
	var side := Vector3(-out.z, 0, out.x)
	var at := from
	var step := length / segs
	var pitch := rise
	for i in segs:
		var t := (i + 0.5) / segs
		var way := out * cos(pitch) + Vector3.UP * sin(pitch)
		var next := at + way * step
		var up := side.cross(way).normalized()
		if up.y < 0.0:
			up = -up
		var wide := 0.62 * spread * sin(clampf(t * 1.05 + 0.12, 0.0, 1.0) * PI) + 0.1
		for d: float in [-1.0, 1.0]:
			var tip: Vector3 = at.lerp(next, 0.5) + side * d * wide + way * step * 1.5 - up * wide * 0.42
			_both(st, at, next + way * step * 0.12, tip, (up + side * d * 0.35).normalized())
		_both(st, at - side * 0.025, at + side * 0.025, next, up)
		at = next
		pitch -= (0.95 + 0.55 * t) * 1.7 / segs
	
static func _both(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
	var turned := (b - a).cross(c - a).dot(normal) > 0.0
	for front in [true, false]:
		var way := normal if front else -normal
		var order: Array = [a, c, b] if turned == front else [a, b, c]
		for p: Vector3 in order:
			st.set_normal(way)
			st.add_vertex(p)
