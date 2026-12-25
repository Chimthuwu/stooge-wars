extends RefCounted
# Midnight Interchange's own architecture, modelled here: tiled gable roofs with upturned eaves,
# plaster and timber walls with lattice windows, shop fronts with curtains and paper lanterns, the
# shrine's gate and hall, vending machines and utility poles. Call with an ArenaSite, whose root is
# the zone being built; face is the way the front looks.

const Props := preload("res://destruction/props.gd")
const B := preload("res://arena_builder.gd")
const Places := preload("res://vault/kickflip_places.gd")
const R := preload("res://vault/redline_city.gd")

const TILE := [Color("2b3040"), Color("3a2c33"), Color("25393b"), Color("4a2f2a")]
const PLASTER := [Color("b9b2a4"), Color("a39a8e"), Color("c4b59a"), Color("8f969c"), Color("9c7f72")]
const TIMBER := Color("2a1d17")

static func wood(s) -> StandardMaterial3D:
	return s.m(TIMBER, 0.0, 0.8)

static func glow(s, color: Color, energy := 1.4) -> StandardMaterial3D:
	return s.m(color, 0.0, 0.5, energy)

static func _add(node_root: Node3D, mesh: ArrayMesh, mat: Material, label: String) -> void:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.material_override = mat
	node.set_meta("no_batch", false)
	node_root.add_child(node)

static func _tri(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (c - a).cross(b - a).normalized()
	for v in [a, b, c]:
		tool.set_normal(n)
		tool.set_uv(Vector2(v.x + v.z, v.y) * 0.25)
		tool.add_vertex(v)

static func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_tri(tool, a, b, c)
	_tri(tool, c, b, d)

# A gable roof over the footprint, ridge along x (or z). The eaves stand out and kick up at the
# corners; rows of round tiles run down both slopes. Walkable.
static func roof(s, x0: float, x1: float, z0: float, z1: float, y: float, rise: float, tint: int, along_x := true) -> void:
	var turn := Basis() if along_x else Basis(Vector3.UP, PI / 2)
	var centre := Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5)
	var half_l: float = ((x1 - x0) if along_x else (z1 - z0)) * 0.5 + 0.7
	var half_w: float = ((z1 - z0) if along_x else (x1 - x0)) * 0.5 + 0.9
	var at := func(u: float, v: float, w: float) -> Vector3:
		return centre + turn * Vector3(u, v, w)
	var mat: StandardMaterial3D = s.m(TILE[tint % TILE.size()], 0.35, 0.45)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	for side in [-1.0, 1.0]:
		var profile := [Vector2(0.0, rise), Vector2(half_w * 0.55, rise * 0.34), Vector2(half_w * 0.86, 0.04), Vector2(half_w, 0.16)]
		for i in 3:
			var p: Vector2 = profile[i]
			var q: Vector2 = profile[i + 1]
			var a: Vector3 = at.call(-half_l, p.y, p.x * side)
			var b: Vector3 = at.call(half_l, p.y, p.x * side)
			var c: Vector3 = at.call(-half_l, q.y, q.x * side)
			var d: Vector3 = at.call(half_l, q.y, q.x * side)
			if side < 0:
				_quad(tool, b, a, d, c)
			else:
				_quad(tool, a, b, c, d)
			faces.append_array([a, c, b, b, c, d])
	# The gable ends.
	for end in [-half_l + 0.7, half_l - 0.7]:
		var a: Vector3 = at.call(end, rise, 0.0)
		var b: Vector3 = at.call(end, 0.0, -half_w + 0.9)
		var c: Vector3 = at.call(end, 0.0, half_w - 0.9)
		if end < 0:
			_tri(tool, a, c, b)
		else:
			_tri(tool, a, b, c)
	_add(s.root, tool.commit(), mat, "Roof")
	var body := StaticBody3D.new()
	body.name = "RoofBody"
	var shape := CollisionShape3D.new()
	var concave := ConcavePolygonShape3D.new()
	concave.backface_collision = true
	concave.set_faces(faces)
	shape.shape = concave
	body.add_child(shape)
	s.root.add_child(body)
	# Ridge, eave boards, upturned corner tips and the tile rows.
	var dark: StandardMaterial3D = s.m(TILE[tint % TILE.size()].darkened(0.45), 0.4, 0.4)
	var yaw := 0.0 if along_x else PI / 2
	B.add_detail(s.root, "Ridge", at.call(0.0, rise + 0.16, 0.0), Vector3(half_l * 2.0 + 0.3, 0.34, 0.42), dark, Vector3(0, yaw, 0))
	for side in [-1.0, 1.0]:
		B.add_detail(s.root, "Eave", at.call(0.0, 0.1, (half_w - 0.02) * side), Vector3(half_l * 2.0, 0.16, 0.14), wood(s), Vector3(0, yaw, 0))
		for end in [-1.0, 1.0]:
			B.add_detail(s.root, "Tip", at.call(half_l * end, 0.34, (half_w - 0.1) * side), Vector3(0.5, 0.18, 0.5), dark, Vector3(0.0, yaw, end * 0.5))
	for side in [-1.0, 1.0]:
		var top := Vector2(0.15, rise - 0.05)
		var foot := Vector2(half_w * 0.86, 0.04)
		var run := Vector2(foot.x - top.x, foot.y - top.y)
		var u := -half_l + 0.4
		while u < half_l - 0.2:
			var mid: Vector3 = at.call(u, (top.y + foot.y) * 0.5 - rise * 0.1, (top.x + foot.x) * 0.5 * side)
			var lean := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -atan2(run.y, run.x) * side)
			var rib := B.add_detail(s.root, "Rib", mid + Vector3.UP * 0.06, Vector3(0.13, 0.08, run.length()), dark)
			rib.basis = lean
			u += 0.75

# A small roof over a door or along a shop front.
static func awning(s, at: Vector3, face: Vector3, wide: float, tint: int) -> void:
	var yaw := atan2(face.x, face.z)
	var lean := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, 0.32)
	var slab := B.add_detail(s.root, "Awning", at + face * 0.75, Vector3(wide, 0.14, 1.7), s.m(TILE[tint % TILE.size()], 0.35, 0.45))
	slab.basis = lean
	for k in int(wide / 0.7):
		var rib := B.add_detail(s.root, "AwningRib", at + face * 0.75 + Basis(Vector3.UP, yaw) * Vector3(-wide * 0.5 + 0.4 + k * 0.7, 0.1, 0.0), Vector3(0.11, 0.07, 1.7), s.m(TILE[tint % TILE.size()].darkened(0.4), 0.4, 0.4))
		rib.basis = lean

static func lantern(s, at: Vector3, color := Color("ff5a3c"), size := 1.0) -> void:
	B.add_detail_cylinder(s.root, "Lantern", at, 0.22 * size, 0.22 * size, 0.55 * size, glow(s, color, 1.5))
	for y in [0.31, -0.31]:
		B.add_detail_cylinder(s.root, "LanternCap", at + Vector3.UP * y * size, 0.13 * size, 0.13 * size, 0.08 * size, wood(s))

static func _point(centre: Vector3, face: Vector3, half_d: float, u: float, y: float, out: float) -> Vector3:
	var along := Vector3(face.z, 0, -face.x)
	return centre + face * (half_d + out) + along * u + Vector3.UP * y

# Timber posts and rails on a plaster front, with lit lattice windows between them.
static func _front_detail(s, centre: Vector3, face: Vector3, wide: float, half_d: float, y: float, rng: RandomNumberGenerator, lit: bool) -> void:
	var yaw := atan2(face.x, face.z)
	var turn := Vector3(0, yaw, 0)
	var bays := maxi(1, int(wide / 3.0))
	var step := wide / bays
	for i in bays + 1:
		B.add_detail(s.root, "Post", _point(centre, face, half_d, -wide * 0.5 + i * step, y + 1.55, 0.02), Vector3(0.18, 3.1, 0.14), wood(s), turn)
	B.add_detail(s.root, "Beam", _point(centre, face, half_d, 0, y + 3.0, 0.03), Vector3(wide, 0.22, 0.16), wood(s), turn)
	for i in bays:
		var u := -wide * 0.5 + (i + 0.5) * step
		var on := lit and rng.randf() < 0.65
		var pane: StandardMaterial3D = glow(s, [Color("ffd79a"), Color("ffe9c8"), Color("cfe8ff")][rng.randi() % 3], 0.85) if on else s.m(Color("14202e"), 0.7, 0.2)
		B.add_detail(s.root, "Window", _point(centre, face, half_d, u, y + 1.6, 0.02), Vector3(step - 0.8, 1.4, 0.07), pane, turn)
		for k in 3:
			B.add_detail(s.root, "Mullion", _point(centre, face, half_d, u + (k - 1) * (step - 0.8) * 0.25, y + 1.6, 0.07), Vector3(0.05, 1.4, 0.04), wood(s), turn)
		B.add_detail(s.root, "Transom", _point(centre, face, half_d, u, y + 1.6, 0.07), Vector3(step - 0.8, 0.05, 0.04), wood(s), turn)

# One house or shop. Open ones have a doorway into a furnished room; returns the doorway point.
static func house(s, rng: RandomNumberGenerator, rect: Array, y: float, face: Vector3, floors: int, name := "", open := false) -> Vector3:
	var x0: float = rect[0]
	var x1: float = rect[1]
	var z0: float = rect[2]
	var z1: float = rect[3]
	var centre := Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5)
	var facing_z := absf(face.z) > 0.5
	var wide: float = (x1 - x0) if facing_z else (z1 - z0)
	var half_d: float = ((z1 - z0) if facing_z else (x1 - x0)) * 0.5
	var tint := rng.randi_range(0, 3)
	var wall: StandardMaterial3D = s.m(PLASTER[rng.randi() % PLASTER.size()], 0.0, 0.9)
	var h := floors * 3.2
	var yaw := atan2(face.x, face.z)
	# A stone footing.
	s.trim(x0 - 0.12, x1 + 0.12, z0 - 0.12, z1 + 0.12, y - 0.2, y + 0.3, s.m(Color("56545e"), 0.0, 0.95))
	if open:
		var side := ("e" if face.x > 0 else "w") if not facing_z else ("s" if face.z > 0 else "n")
		s.room(x0, x1, z0, z1, 3.2, side, (x0 + x1) * 0.5 if facing_z else (z0 + z1) * 0.5, 3.0, wall, y)
		if floors > 1:
			s.box(x0, x1, z0, z1, y + 3.4, y + h, wall)
		# Counter, stools and a light inside.
		var back: Vector3 = centre - face * (half_d - 1.6)
		var along := Vector3(face.z, 0, -face.x)
		var counter := along.abs() * minf(wide - 3.0, 5.0) + face.abs() * 0.8
		s.box(back.x - counter.x * 0.5, back.x + counter.x * 0.5, back.z - counter.z * 0.5, back.z + counter.z * 0.5, y, y + 1.05, wood(s))
		for k in 3:
			var stool := back + face * 1.0 + along * (k - 1) * 1.3
			B.add_detail_cylinder(s.root, "Stool", stool + Vector3.UP * 0.55, 0.26, 0.26, 0.08, s.m(Color("7a2e2a")))
			B.add_detail_cylinder(s.root, "StoolLeg", stool + Vector3.UP * 0.27, 0.07, 0.07, 0.54, s.m(Color("333640"), 0.7, 0.4))
		for k in 4:
			lantern(s, centre + along * (-2.4 + k * 1.6) - face * (half_d - 1.6) + Vector3.UP * 2.5, Color("ffb45a"), 0.8)
		B.add_detail(s.root, "Menu", back - face * 1.1 + Vector3.UP * 2.0, Vector3(along.abs().x * 3.4 + 0.08, 0.9, along.abs().z * 3.4 + 0.08), glow(s, Color("fff0d0"), 0.7))
	else:
		s.box(x0, x1, z0, z1, y, y + h, wall)
	for floor_at in floors:
		if floor_at == 0 and open:
			for u in [-wide * 0.5 + 0.1, -1.6, 1.6, wide * 0.5 - 0.1]:
				B.add_detail(s.root, "Post", _point(centre, face, half_d, u, 1.6, 0.04), Vector3(0.2, 3.2, 0.16), wood(s), Vector3(0, yaw, 0))
		else:
			_front_detail(s, centre, face, wide, half_d, floor_at * 3.2, rng, true)
		_front_detail(s, centre, -face, wide, half_d, floor_at * 3.2, rng, false)
		# The gable ends are not left blank: smaller windows between posts, one lit in three.
		var end := Vector3(face.z, 0, -face.x)
		for dir: Vector3 in [end, -end]:
			_front_detail(s, centre, dir, half_d * 2.0, wide * 0.5, floor_at * 3.2, rng, rng.randf() < 0.4)
	if floors > 1:
		awning(s, centre + face * half_d + Vector3.UP * 3.25, face, wide + 0.4, tint)
	if name != "":
		var cloth: StandardMaterial3D = s.m([Color("7c1f28"), Color("1f3a5c"), Color("2f5140"), Color("5a2c56")][rng.randi() % 4])
		for k in 4:
			B.add_detail(s.root, "Noren", _point(centre, face, half_d, -1.35 + k * 0.9, 2.55, 0.12), Vector3(0.82, 0.75, 0.04), cloth, Vector3(0, yaw, 0))
		B.add_detail(s.root, "Board", _point(centre, face, half_d, 0, 3.55, 0.14), Vector3(name.length() * 0.42 + 0.8, 0.72, 0.1), wood(s), Vector3(0, yaw, 0))
		Places.say(s, name, _point(centre, face, half_d, 0, 3.55, 0.22), yaw, 0.55, Color("ffe6b0"))
		for u in [-wide * 0.5 + 0.7, wide * 0.5 - 0.7]:
			lantern(s, _point(centre, face, half_d, u, 2.5, 0.55))
	elif not open:
		B.add_detail(s.root, "Door", _point(centre, face, half_d, 0, 1.15, 0.1), Vector3(1.5, 2.3, 0.08), s.m(Color("3a2a20"), 0.0, 0.7), Vector3(0, yaw, 0))
	roof(s, x0, x1, z0, z1, y + h, minf(2.6, half_d * 0.45 + 0.6), tint, facing_z)
	return centre + face * (half_d + 2.0)

# The gate to the shrine.
static func torii(s, at: Vector3, yaw: float, size := 1.0) -> void:
	var red: StandardMaterial3D = s.m(Color("b4321f"), 0.0, 0.6, 0.12)
	var black: StandardMaterial3D = s.m(Color("17121a"), 0.2, 0.5)
	var across := Basis(Vector3.UP, yaw) * Vector3.RIGHT
	for side in [-2.6, 2.6]:
		var foot: Vector3 = at + across * side * size
		s.box(foot.x - 0.24 * size, foot.x + 0.24 * size, foot.z - 0.24 * size, foot.z + 0.24 * size, foot.y, foot.y + 4.8 * size, red)
	B.add_detail(s.root, "Lintel", at + Vector3.UP * 3.9 * size, Vector3(6.0, 0.28, 0.3) * size, red, Vector3(0, yaw, 0))
	B.add_detail(s.root, "Crown", at + Vector3.UP * 4.9 * size, Vector3(7.2, 0.4, 0.55) * size, red, Vector3(0, yaw, 0))
	B.add_detail(s.root, "CrownCap", at + Vector3.UP * 5.18 * size, Vector3(7.5, 0.2, 0.7) * size, black, Vector3(0, yaw, 0))

static func stone_lantern(s, at: Vector3) -> void:
	var mark := Props.begin(s)
	var stone: StandardMaterial3D = s.m(Color("77747e"), 0.0, 0.95)
	s.box(at.x - 0.35, at.x + 0.35, at.z - 0.35, at.z + 0.35, at.y, at.y + 0.3, stone)
	s.box(at.x - 0.14, at.x + 0.14, at.z - 0.14, at.z + 0.14, at.y + 0.3, at.y + 1.3, stone)
	B.add_detail(s.root, "LampBox", at + Vector3.UP * 1.55, Vector3(0.5, 0.5, 0.5), glow(s, Color("ffbe6a"), 1.6))
	B.add_detail(s.root, "LampCap", at + Vector3.UP * 1.9, Vector3(0.85, 0.2, 0.85), stone)
	Props.end(mark, "bollard")

static func vending(s, at: Vector3, yaw: float, hue: int) -> void:
	var mark := Props.begin(s)
	var turn := Basis(Vector3.UP, yaw)
	var shell: StandardMaterial3D = s.m([Color("b9262e"), Color("e4e6ee"), Color("1f5fb0")][hue % 3], 0.3, 0.4)
	var size := turn * Vector3(1.2, 2.0, 0.8)
	s.box(at.x - absf(size.x) * 0.5, at.x + absf(size.x) * 0.5, at.z - absf(size.z) * 0.5, at.z + absf(size.z) * 0.5, at.y, at.y + 2.0, shell)
	B.add_detail(s.root, "VendGlass", at + turn * Vector3(0, 1.35, 0.42), Vector3(1.0, 0.95, 0.04), glow(s, Color("eaf6ff"), 1.3), Vector3(0, yaw, 0))
	for row in 3:
		for k in 5:
			B.add_detail(s.root, "Can", at + turn * Vector3(-0.38 + k * 0.19, 1.0 + row * 0.3, 0.46), Vector3(0.11, 0.2, 0.04), s.m([Color("c92f3a"), Color("2f8fc9"), Color("3fae58"), Color("e0b020"), Color("7a4ac0")][(row + k + hue) % 5]), Vector3(0, yaw, 0))
	B.add_detail(s.root, "VendTray", at + turn * Vector3(0, 0.45, 0.42), Vector3(0.9, 0.22, 0.04), s.m(Color("121218")), Vector3(0, yaw, 0))
	Props.end(mark, "vending")

# A utility pole with its crossarms and a transformer, strung to the next one.
static func pole(s, at: Vector3, to := Vector3.INF) -> void:
	var mark := Props.begin(s)
	var concrete: StandardMaterial3D = s.m(Color("6e6b74"), 0.0, 0.9)
	s.box(at.x - 0.16, at.x + 0.16, at.z - 0.16, at.z + 0.16, at.y, at.y + 9.0, concrete)
	for y in [8.6, 8.0]:
		B.add_detail(s.root, "Cross", at + Vector3.UP * y, Vector3(1.5, 0.09, 0.09), wood(s))
	B.add_detail_cylinder(s.root, "Transformer", at + Vector3(0.36, 6.9, 0), 0.24, 0.24, 0.7, s.m(Color("8d9298"), 0.6, 0.4))
	if to == Vector3.INF:
		Props.end(mark, "pole")
		return
	var wire: StandardMaterial3D = s.m(Color("101014"))
	for offset in [Vector3(-0.6, 8.65, 0), Vector3(0.6, 8.65, 0), Vector3(0, 8.05, 0)]:
		var a: Vector3 = at + offset
		var b: Vector3 = to + offset
		var last := a
		for k in range(1, 5):
			var t := k / 4.0
			var p := a.lerp(b, t) + Vector3.DOWN * 0.7 * sin(t * PI)
			var span := B.add_detail(s.root, "Wire", (last + p) * 0.5, Vector3(0.03, 0.03, last.distance_to(p)), wire)
			span.basis = Basis.looking_at(p - last, Vector3.UP)
			last = p
	Props.end(mark, "pole")
