extends "res://vault/night_city.gd"
# Redline City: an expressway and entertainment district built for cars and for fighting on foot.
# The roads come from redline_plan.gd (the race circuits drive the same points). Everything between
# them is filled block by block, with hand-placed landmarks: the tachometer tower, a drive-up car
# park, a charging station, workshops, a dealership, the AFTERBURN club, the meet under the
# expressway and the works yard. Built as the map loads: RUNTIME tells vault_builder so.

const RUNTIME := true

const Plan := preload("res://vault/redline_plan.gd")
const D := preload("res://vault/kickflip_district.gd")
const Places := preload("res://vault/kickflip_places.gd")
const Kit := preload("res://lowline_kit.gd")
const Coast := preload("res://vault/neon_shores.gd")
const GreenKit := preload("res://vault/neon_kit.gd")

const X0 := -520.0
const X1 := 520.0
const Z0 := -380.0
const Z1 := 376.0
const PINK := Color("ff2f7d")
const CYAN := Color("2fe6ff")
const AMBER := Color("ffb52f")
const LIME := Color("8dff4a")
const VIOLET := Color("9a5cff")
const NEONS := [PINK, CYAN, AMBER, LIME, VIOLET]

# Ground kept clear of the block filler, [x0, x1, z0, z1].
const RESERVED := [
	[-10.0, 40.0, 78.0, 122.0],      # the tachometer tower
	[172.0, 292.0, -112.0, 70.0],    # the car park
	[180.0, 292.0, 130.0, 268.0],    # the charging station
	[-205.0, -95.0, 214.0, 286.0],   # the dealership
	[-60.0, 74.0, 214.0, 286.0],     # the workshops
	[-428.0, -336.0, 30.0, 196.0],   # AFTERBURN
	[-300.0, -60.0, -350.0, -292.0], # the meet under the expressway
	[336.0, 426.0, -292.0, -70.0],   # the works yard
]

static func neon(s, color: Color, energy := 2.0) -> StandardMaterial3D:
	return s.m(color, 0.0, 0.4, energy)

static func say(s, text: String, at: Vector3, yaw: float, size: float, color: Color) -> void:
	Places.say(s, text, at, yaw, size, color)

# ---------------------------------------------------------------- roads

# A mesh from triangles with flat UVs in metres, and the same triangles as collision if asked.
static func _mesh(s, faces: PackedVector3Array, material: Material, solid: bool, label: String) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, faces.size(), 3):
		var normal := (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i]).normalized()
		for k in 3:
			var v := faces[i + k]
			tool.set_normal(normal)
			tool.set_uv(Vector2(v.x, v.z) / 7.0 if absf(normal.y) > 0.5 else Vector2(v.x + v.z, -v.y) / 7.0)
			tool.add_vertex(v)
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = tool.commit()
	node.material_override = material
	s.root.add_child(node)
	if solid:
		var body := StaticBody3D.new()
		body.name = label + "Body"
		var shape := CollisionShape3D.new()
		var concave := ConcavePolygonShape3D.new()
		concave.backface_collision = true
		concave.set_faces(faces)
		shape.shape = concave
		body.add_child(shape)
		s.root.add_child(body)

static func _quad(faces: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for p in [a, c, b, b, c, d]:
		faces.append(p)

static func _side(points: PackedVector3Array, i: int, closed: bool) -> Vector3:
	var n := points.size()
	var a := points[(i - 1 + n) % n] if closed or i > 0 else points[i]
	var b := points[(i + 1) % n] if closed or i < n - 1 else points[i]
	var d := b - a
	d.y = 0.0
	return d.normalized().cross(Vector3.UP)

static func _road(s, road: Dictionary, index: int, ground: Dictionary) -> void:
	var points: PackedVector3Array = road.points
	var n := points.size()
	var half: float = road.half if not road.cut else road.half
	var lift := 0.02 + index * 0.0015
	var top := PackedVector3Array()
	var under := PackedVector3Array()
	var rails := PackedVector3Array()
	var edge := PackedVector3Array()
	var dash := PackedVector3Array()
	var kerb := PackedVector3Array()
	var walked := 0.0
	for i in (n if road.closed else n - 1):
		var j := (i + 1) % n
		var a := points[i]
		var b := points[j]
		var ra := _side(points, i, road.closed)
		var rb := _side(points, j, road.closed)
		var raised := maxf(a.y, b.y) > 0.25
		var wide: float = Plan.DECK_WIDTH if raised else half
		var up := Vector3.UP * lift
		_quad(top, a - ra * wide + up, a + ra * wide + up, b - rb * wide + up, b + rb * wide + up)
		for side in [-1.0, 1.0]:
			var near := Vector3.UP * (lift + 0.012)
			_quad(edge, a + ra * side * (wide - 0.55) + near, a + ra * side * (wide - 0.3) + near, b + rb * side * (wide - 0.55) + near, b + rb * side * (wide - 0.3) + near)
		if int(walked / 3.0) % 3 == 0 and not road.cut:
			var near := Vector3.UP * (lift + 0.012)
			_quad(dash, a - ra * 0.14 + near, a + ra * 0.14 + near, b - rb * 0.14 + near, b + rb * 0.14 + near)
		walked += a.distance_to(b)
		if not raised:
			continue
		var deep_a := Vector3.UP * minf(1.0, a.y)
		var deep_b := Vector3.UP * minf(1.0, b.y)
		_quad(under, a + ra * wide - deep_a, a - ra * wide - deep_a, b + rb * wide - deep_b, b - rb * wide - deep_b)
		for side in [-1.0, 1.0]:
			var e: Vector3 = a + ra * side * wide
			var f: Vector3 = b + rb * side * wide
			_quad(under, e - deep_a, e, f - deep_b, f)
			if a.y > 0.9 or b.y > 0.9:
				_quad(rails, e, e + Vector3.UP * 1.15, f, f + Vector3.UP * 1.15)
				_quad(kerb, e + Vector3.UP * 1.15, e + Vector3.UP * 1.32, f + Vector3.UP * 1.15, f + Vector3.UP * 1.32)
		# A pillar now and then, never in a street underneath.
		if i % 9 == 0 and a.y > 4.0:
			for side in [-1.0, 1.0]:
				var foot: Vector3 = a + ra * side * (wide - 1.4)
				if Plan.clearance(ground, foot.x, foot.z) > 2.0:
					s.box(foot.x - 0.9, foot.x + 0.9, foot.z - 0.9, foot.z + 0.9, 0.0, a.y - 1.0, D.concrete(s, Color("8d8a99")))
	var tar: StandardMaterial3D = D.tarmac(s)
	if road.cut:
		tar = D.concrete(s, Color("77727f"))
	_mesh(s, top, tar, points[0].y > 0.25 or _highest(points) > 0.25, "Road%d" % index)
	_mesh(s, edge, neon(s, Color("e9e4d8"), 0.25), false, "Edge%d" % index)
	if not dash.is_empty():
		_mesh(s, dash, neon(s, AMBER, 0.45), false, "Dash%d" % index)
	if not under.is_empty():
		_mesh(s, under, D.concrete(s, Color("6f6c7c")), true, "Deck%d" % index)
		_mesh(s, rails, D.concrete(s, Color("a9a5b4")), true, "Rail%d" % index)
		_mesh(s, kerb, neon(s, CYAN if road.name == "expressway" else PINK, 1.6), false, "Glow%d" % index)

static func _highest(points: PackedVector3Array) -> float:
	var top := 0.0
	for p in points:
		top = maxf(top, p.y)
	return top

static func _ground(s) -> void:
	s.box(X0, X1, Z0, Z1, -6.0, 0.0, D.paving(s, Color("5c586b")))
	var wall: StandardMaterial3D = D.concrete(s, Color("5d596c"))
	s.box(X0 - 2, X0, Z0, Z1, 0, 7, wall)
	s.box(X1, X1 + 2, Z0, Z1, 0, 7, wall)
	s.box(X0, X1, Z0 - 2, Z0, 0, 7, wall)
	s.box(X0, X1, Z1, Z1 + 2, 0, 7, wall)
	# The ways out of the district, shut for now.
	for gate: Array in [[Vector3(510, 0, 300), PI / 2, "EASTGATE  •  CLOSED"], [Vector3(-510, 0, 300), PI / 2, "WESTGATE  •  CLOSED"], [Vector3(0, 0, 366), 0.0, "HARBOUR ROAD  •  CLOSED"]]:
		var at: Vector3 = gate[0]
		var flat: bool = gate[1] == 0.0
		var size := Vector3(22, 3.0, 1.2) if flat else Vector3(1.2, 3.0, 22)
		B.add_box(s.root, "Gate", at + Vector3.UP * 1.5, size, neon(s, Color("c98a1b"), 0.35))
		var back := Vector3(0, 0, -1) if flat else Vector3(-signf(at.x), 0, 0)
		say(s, gate[2], at + Vector3.UP * 4.6 + back * 0.8, atan2(back.x, back.z), 1.4, AMBER)

# ---------------------------------------------------------------- street furniture

static func _lamps(s, roads: Array, near_roads: Dictionary) -> void:
	var pools: Array = []
	var pole: StandardMaterial3D = s.m(Color("2a2d3c"), 0.6, 0.45)
	var side := 1.0
	for road in roads:
		if road.cut:
			continue
		var points: PackedVector3Array = road.points
		var walked := 0.0
		var k := 0
		for i in points.size() - 1:
			walked += points[i].distance_to(points[i + 1])
			if walked < 34.0:
				continue
			walked = 0.0
			side = -side
			k += 1
			var right := _side(points, i, road.closed)
			var wide: float = (Plan.DECK_WIDTH + 0.35) if points[i].y > 0.25 else (float(road.half) + 1.6)
			var foot := points[i] + right * side * wide
			if points[i].y <= 0.25 and Plan.clearance(near_roads, foot.x, foot.z) < 0.8:
				continue
			s.box(foot.x - 0.13, foot.x + 0.13, foot.z - 0.13, foot.z + 0.13, foot.y, foot.y + 8.0, pole)
			var head := foot - right * side * 2.2 + Vector3.UP * 8.0
			var turn := Vector3(0, atan2(right.x, right.z), 0)
			B.add_detail(s.root, "Arm", (foot + Vector3.UP * 8.0 + head) * 0.5, Vector3(0.14, 0.12, 2.3), pole, turn)
			B.add_detail(s.root, "Lamp", head, Vector3(0.6, 0.18, 0.9), neon(s, Color("ffd39a") if k % 3 else Color("bfe8ff"), 2.4), turn)
			pools.append([Vector3(head.x, points[i].y, head.z), k % 3 != 0])
	_pools(s, pools)

# The light each lamp throws on the road: soft additive discs in one mesh, brightening with the night.
static func _pools(s, pools: Array) -> void:
	# The disc's shape is in its alpha, so its square corners add nothing, not even fog.
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.45, Color(1, 1, 1, 0.45))
	var disc := GradientTexture2D.new()
	disc.gradient = fade
	disc.fill = GradientTexture2D.FILL_RADIAL
	disc.fill_from = Vector2(0.5, 0.5)
	disc.fill_to = Vector2(1.0, 0.5)
	for warm in [true, false]:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color.BLACK
		mat.albedo_texture = disc
		mat.roughness = 1.0
		mat.metallic_specular = 0.0
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.emission_enabled = true
		mat.emission = Color("6b3f18") if warm else Color("1c3a52")
		mat.emission_energy_multiplier = 1.5
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var any := false
		for pool: Array in pools:
			if pool[1] != warm:
				continue
			any = true
			var at: Vector3 = pool[0] + Vector3.UP * 0.09
			for corner: Array in [[-1, -1], [1, -1], [-1, 1], [1, -1], [1, 1], [-1, 1]]:
				tool.set_normal(Vector3.UP)
				tool.set_uv(Vector2(corner[0], corner[1]) * 0.5 + Vector2(0.5, 0.5))
				tool.add_vertex(at + Vector3(corner[0], 0, corner[1]) * 7.5)
		if not any:
			continue
		var node := MeshInstance3D.new()
		node.name = "LampLight"
		node.mesh = tool.commit()
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.root.add_child(node)

# Pavements, palms, planters and parked cars along the ground-level streets.
static func _roadsides(s, roads: Array, near_roads: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 911
	var kit = GreenKit.new(s.root)
	var walk: StandardMaterial3D = D.paving(s, Color("635e72"))
	var curb: StandardMaterial3D = neon(s, Color("55516a"), 0.12)
	var planted: Array[Vector3] = []
	var slabs := PackedVector3Array()
	var lips := PackedVector3Array()
	var count := 0
	for road in roads:
		if road.cut:
			continue
		var points: PackedVector3Array = road.points
		var walked := 0.0
		for i in points.size() - 1:
			var a := points[i]
			var b := points[i + 1]
			if a.y > 0.25 or b.y > 0.25:
				continue
			var ra := _side(points, i, road.closed)
			var rb := _side(points, i + 1, road.closed)
			walked += a.distance_to(b)
			for side in [-1.0, 1.0]:
				var mid: Vector3 = (a + b) * 0.5 + ra * side * (float(road.half) + 1.9)
				if Plan.clearance(near_roads, mid.x, mid.z) < 1.2:
					continue
				var up := Vector3.UP * 0.012
				var in_a: Vector3 = a + ra * side * (float(road.half) + 0.1) + up
				var out_a: Vector3 = a + ra * side * (float(road.half) + 3.6) + up
				var in_b: Vector3 = b + rb * side * (float(road.half) + 0.1) + up
				var out_b: Vector3 = b + rb * side * (float(road.half) + 3.6) + up
				if side > 0:
					_quad(slabs, in_a, out_a, in_b, out_b)
				else:
					_quad(slabs, out_a, in_a, out_b, in_b)
				var lift := Vector3.UP * 0.006
				_quad(lips, in_a - ra * side * 0.1 + lift, in_a + ra * side * 0.3 + lift, in_b - rb * side * 0.1 + lift, in_b + rb * side * 0.3 + lift)
			if walked < 21.0:
				continue
			walked = 0.0
			count += 1
			var side := 1.0 if count % 2 else -1.0
			var at := a + ra * side * (float(road.half) + 3.0)
			if Plan.clearance(near_roads, at.x, at.z) < 2.2 or planted.any(func(p): return p.distance_to(at) < 12.0):
				continue
			if RESERVED.any(func(r): return at.x > r[0] - 2 and at.x < r[1] + 2 and at.z > r[2] - 2 and at.z < r[3] + 2):
				continue
			planted.append(at)
			if count % 5 == 0:
				var yaw := atan2(b.x - a.x, b.z - a.z)
				preload("res://vault/streets.gd").vehicle(s, "Van_1" if count % 10 == 0 else "Car_1_R", at, yaw)
				kit.solid(at + Vector3.UP * 0.8, Vector3(2.0, 1.6, 4.4) if absf(cos(yaw)) > 0.7 else Vector3(4.4, 1.6, 2.0))
			else:
				s.box(at.x - 0.9, at.x + 0.9, at.z - 0.9, at.z + 0.9, 0, 0.45, D.concrete(s, Color("77728a")))
				Coast.palm(s, kit, at + Vector3.UP * 0.45, rng.randi() % 6, rng.randf_range(0.85, 1.2))
	_mesh(s, slabs, walk, false, "Pavement")
	_mesh(s, lips, curb, false, "Kerbs")
	kit.commit()

# Big lit signs over the road: where you are and what is coming.
static func _gantries(s) -> void:
	var pole: StandardMaterial3D = s.m(Color("23273a"), 0.6, 0.45)
	var board: StandardMaterial3D = s.m(Color("0c3b37"), 0.2, 0.6, 0.35)
	for g: Array in [[Vector3(120, 0, 300), PI / 2, "EXPRESSWAY  >    METRO  ^"], [Vector3(-260, 0, 300), -PI / 2, "<  AFTERBURN    WESTGATE  ^"],
			[Vector3(320, 0, 200), 0.0, "REDLINE CENTRE    PARK + CHARGE  <"], [Vector3(150, 0, -20), 0.0, "NORTH SIDE  ^    THE WORKS  >"],
			[Vector3(440, 12, -100), 0.0, "EXPRESSWAY NORTH  ^"], [Vector3(-120, 12, -320), -PI / 2, "TUNNEL  1 KM  ^"], [Vector3(0, 0, -235), -PI / 2, "THE MEET  >"]]:
		var at: Vector3 = g[0]
		var yaw: float = g[1]
		var across := Vector3(cos(yaw), 0, -sin(yaw))
		var half: float = Plan.DECK_WIDTH if at.y > 0.25 else Plan.WIDTH + 1.2
		for side in [-1.0, 1.0]:
			var foot: Vector3 = at + across * side * half
			s.box(foot.x - 0.3, foot.x + 0.3, foot.z - 0.3, foot.z + 0.3, at.y, at.y + 8.4, pole)
		B.add_detail(s.root, "Beam", at + Vector3.UP * 8.2, Vector3(half * 2.0, 0.4, 0.4), pole, Vector3(0, yaw, 0))
		B.add_detail(s.root, "Board", at + Vector3.UP * 7.2, Vector3(half * 1.6, 1.8, 0.2), board, Vector3(0, yaw, 0))
		var ahead := Vector3(sin(yaw), 0, cos(yaw))
		for face in [1.0, -1.0]:
			say(s, g[2], at + Vector3.UP * 7.2 + ahead * face * 0.14, yaw + (0.0 if face > 0 else PI), 0.9, Color("eafff9"))

static func _tunnel(s) -> void:
	var wall: StandardMaterial3D = D.concrete(s, Color("7b7689"))
	for side in [-1.0, 1.0]:
		var x: float = -440.0 + side * 12.0
		s.box(x - 0.6, x + 0.6, 10, 170, 0, 7.0, wall)
		s.trim(x - side * 0.66, x - side * 0.72, 10, 170, 1.2, 1.45, neon(s, PINK, 2.0))
		s.trim(x - side * 0.66, x - side * 0.72, 10, 170, 3.8, 4.0, neon(s, CYAN, 2.0))
	s.box(-452.6, -427.4, 10, 170, 7.0, 8.0, wall)
	for z in range(18, 170, 12):
		s.trim(-443, -437, z - 0.3, z + 0.3, 6.86, 6.98, neon(s, Color("ffe6b8"), 2.4))
	for z: float in [9.8, 170.2]:
		say(s, "REDLINE TUNNEL", Vector3(-440, 7.5, z), 0.0 if z > 90 else PI, 1.3, AMBER)

# ---------------------------------------------------------------- the blocks

static func _sign(s, rng: RandomNumberGenerator, rect: Array, face: Vector3, y: float, text: String) -> void:
	var cx: float = (rect[0] + rect[1]) * 0.5
	var cz: float = (rect[2] + rect[3]) * 0.5
	var at := Vector3(cx, y, cz) + Vector3(face.x * ((rect[1] - rect[0]) * 0.5 + 0.2), 0, face.z * ((rect[3] - rect[2]) * 0.5 + 0.2))
	var colour: Color = NEONS[rng.randi() % NEONS.size()]
	var wide := minf(text.length() * 0.85 + 1.5, maxf(rect[1] - rect[0], rect[3] - rect[2]) - 1.0)
	B.add_detail(s.root, "SignBack", at, Vector3(wide, 1.7, 0.16), s.m(Color("14111f")), Vector3(0, atan2(face.x, face.z), 0))
	say(s, text, at + face * 0.12, atan2(face.x, face.z), 1.1, colour)

# A strip of lit shopfront and an awning along the side that faces the road.
static func _front(s, rng: RandomNumberGenerator, rect: Array, face: Vector3) -> void:
	var cx: float = (rect[0] + rect[1]) * 0.5
	var cz: float = (rect[2] + rect[3]) * 0.5
	var along_x := absf(face.z) > 0.5
	var wide: float = (rect[1] - rect[0]) if along_x else (rect[3] - rect[2])
	var out: float = ((rect[3] - rect[2]) if along_x else (rect[1] - rect[0])) * 0.5
	var mid := Vector3(cx, 0, cz) + face * out
	var yaw := atan2(face.x, face.z)
	var turn := Basis(Vector3.UP, yaw)
	var glass: StandardMaterial3D = neon(s, [Color("ffd9a0"), Color("a8f0ff"), Color("ffb0d8")][rng.randi() % 3], 0.9)
	var frame: StandardMaterial3D = s.m(Color("191726"), 0.5, 0.4)
	for k in int(wide / 3.4):
		var x := -wide * 0.5 + 1.9 + k * 3.4
		B.add_detail(s.root, "Window", mid + turn * Vector3(x, 1.7, 0.08), Vector3(2.6, 2.4, 0.1), glass if rng.randf() < 0.8 else frame, Vector3(0, yaw, 0))
	B.add_detail(s.root, "Awning", mid + turn * Vector3(0, 3.35, 0.7), Vector3(wide - 0.8, 0.18, 1.5), neon(s, NEONS[rng.randi() % NEONS.size()], 0.45), Vector3(0, yaw, 0))

# Window bands round a box tower.
static func _bands(s, rng: RandomNumberGenerator, rect: Array, y0: float, floors: int, lit: StandardMaterial3D) -> void:
	var dark: StandardMaterial3D = s.m(Color("17203a"), 0.7, 0.18)
	for f in floors:
		var y := y0 + f * 3.4 + 1.4
		var mat := lit if rng.randf() < 0.35 else dark
		s.trim(rect[0] + 0.7, rect[1] - 0.7, rect[3], rect[3] + 0.08, y, y + 1.5, mat)
		s.trim(rect[0] + 0.7, rect[1] - 0.7, rect[2] - 0.08, rect[2], y, y + 1.5, mat if rng.randf() < 0.6 else dark)
		s.trim(rect[1], rect[1] + 0.08, rect[2] + 0.7, rect[3] - 0.7, y, y + 1.5, mat)
		s.trim(rect[0] - 0.08, rect[0], rect[2] + 0.7, rect[3] - 0.7, y, y + 1.5, dark)

# A bright line round a roof edge.
static func _glow_line(s, rect: Array, y: float, colour: Color) -> void:
	var mat: StandardMaterial3D = neon(s, colour, 1.5)
	s.trim(rect[0] - 0.12, rect[1] + 0.12, rect[3], rect[3] + 0.14, y, y + 0.16, mat)
	s.trim(rect[0] - 0.12, rect[1] + 0.12, rect[2] - 0.14, rect[2], y, y + 0.16, mat)
	s.trim(rect[1], rect[1] + 0.14, rect[2], rect[3], y, y + 0.16, mat)
	s.trim(rect[0] - 0.14, rect[0], rect[2], rect[3], y, y + 0.16, mat)

# A tall sign standing out from a corner of the front.
static func _blade(s, rng: RandomNumberGenerator, rect: Array, face: Vector3, height: float) -> void:
	var colour: Color = NEONS[rng.randi() % NEONS.size()]
	var cx: float = (rect[0] + rect[1]) * 0.5
	var cz: float = (rect[2] + rect[3]) * 0.5
	var along := Vector3(absf(face.z), 0, absf(face.x))
	var half_w: float = ((rect[1] - rect[0]) if along.x > 0.5 else (rect[3] - rect[2])) * 0.5
	var half_d: float = ((rect[3] - rect[2]) if along.x > 0.5 else (rect[1] - rect[0])) * 0.5
	var at := Vector3(cx, 0, cz) + face * (half_d + 0.65) + along * (half_w - 0.5)
	var tall := minf(height - 4.6, 7.0)
	if tall < 2.0:
		return
	var thin := Vector3(absf(face.x) * 1.2 + 0.14, tall, absf(face.z) * 1.2 + 0.14)
	B.add_detail(s.root, "Blade", at + Vector3.UP * (4.6 + tall * 0.5), thin, s.m(Color("171328")))
	for k in int(tall / 1.0):
		B.add_detail(s.root, "BladeLamp", at + Vector3.UP * (5.1 + k), thin * Vector3(1.15, 0, 1.15) * Vector3(0.7, 0, 0.7) + Vector3(0.02, 0.55, 0.02), neon(s, colour, 1.8))

static func _roof_clutter(s, rng: RandomNumberGenerator, rect: Array, y: float) -> void:
	var metal: StandardMaterial3D = D.iron(s, Color("55596a"))
	for i in rng.randi_range(1, 3):
		var x: float = rng.randf_range(rect[0] + 2.0, rect[1] - 3.0)
		var z: float = rng.randf_range(rect[2] + 2.0, rect[3] - 3.0)
		s.box(x, x + rng.randf_range(1.4, 3.0), z, z + rng.randf_range(1.4, 2.4), y, y + rng.randf_range(0.8, 1.6), metal)
	s.trim(rect[0], rect[1], rect[2], rect[2] + 0.4, y, y + 0.7, metal)
	s.trim(rect[0], rect[1], rect[3] - 0.4, rect[3], y, y + 0.7, metal)

# A walk-in building: a wide door on the road side, something inside, a lamp.
static func _open_house(s, rng: RandomNumberGenerator, rect: Array, face: Vector3, wall: StandardMaterial3D) -> Vector3:
	var x0: float = rect[0]
	var x1: float = rect[1]
	var z0: float = rect[2]
	var z1: float = rect[3]
	var side := ("e" if face.x > 0 else "w") if absf(face.x) > 0.5 else ("s" if face.z > 0 else "n")
	var centre := (z0 + z1) * 0.5 if side in ["e", "w"] else (x0 + x1) * 0.5
	s.room(x0, x1, z0, z1, 6.0, side, centre, 7.0, wall)
	var middle := Vector3((x0 + x1) * 0.5, 0, (z0 + z1) * 0.5)
	s.trim(middle.x - 3, middle.x + 3, middle.z - 0.3, middle.z + 0.3, 5.7, 5.85, neon(s, Color("dff4ff"), 2.0))
	var crate: StandardMaterial3D = D.corrugated(s, Color("c2703a"))
	for i in 3:
		var p := middle - face * rng.randf_range(2.0, 4.5) + Vector3(absf(face.z), 0, absf(face.x)) * rng.randf_range(-5.0, 5.0)
		s.box(p.x - 0.8, p.x + 0.8, p.z - 0.8, p.z + 0.8, 0, rng.randf_range(1.0, 2.2), crate)
	return middle

const SHOPS := ["NITRO NOODLES", "APEX TYRES", "DRIFT KING", "24/7 MART", "CHROME DINER", "TURBO CLINIC", "VOLT CHARGE", "NIGHT OWL", "PISTON BAR", "OVERDRIVE", "SLIPSTREAM", "GEARBOX ARCADE", "MIDNIGHT RAMEN", "BOOST JUICE", "THE PIT STOP"]

# One lot between the roads. `face` points at the nearest road.
static func _lot(s, kit, rng: RandomNumberGenerator, rect: Array, face: Vector3, kind: int) -> void:
	var x0: float = rect[0]
	var x1: float = rect[1]
	var z0: float = rect[2]
	var z1: float = rect[3]
	var middle := Vector3((x0 + x1) * 0.5, 0, (z0 + z1) * 0.5)
	match kind:
		0:   # shops with flats over
			var floors := rng.randi_range(2, 4)
			var h := 4.0 + floors * 3.4
			s.box(x0, x1, z0, z1, 0, h, D.tex(s, "res://art/tex/concrete.jpg", [Color("7d7791"), Color("8a6f78"), Color("667a8c"), Color("93867a")][rng.randi() % 4], 5.0))
			_front(s, rng, rect, face)
			_bands(s, rng, rect, 4.0, floors, neon(s, Color("ffcf8a"), 1.0))
			_sign(s, rng, rect, face, 4.3, SHOPS[rng.randi() % SHOPS.size()])
			_roof_clutter(s, rng, rect, h)
			_glow_line(s, rect, h + 0.7, NEONS[rng.randi() % NEONS.size()])
			_blade(s, rng, rect, face, h)
		1:   # old brick, from the housing kit
			var storeys := rng.randi_range(3, 5)
			kit.shell(x0, x1, z0, z1, 0, storeys, rng.randi() % Kit.STYLES.size())
			kit.solid(middle + Vector3.UP * storeys * 1.5, Vector3(x1 - x0, storeys * 3.0, z1 - z0))
			s.trim(x0, x1, z0, z1, storeys * 3.0 - 0.3, storeys * 3.0, D.concrete(s, Color("5b5666")))
			_roof_clutter(s, rng, rect, storeys * 3.0)
		2:   # a shed you can fight in
			_open_house(s, rng, rect, face, D.corrugated(s, [Color("5c7088"), Color("7a5060"), Color("58706a")][rng.randi() % 3]))
			_glow_line(s, rect, 5.9, NEONS[rng.randi() % NEONS.size()])
			_sign(s, rng, rect, face, 6.9, ["UNIT %d" % rng.randi_range(2, 40), "STORAGE", "PARTS", "PAINT SHOP"][rng.randi() % 4])
		3:   # a tower, stepped back
			var floors := rng.randi_range(8, 15)
			var h := floors * 3.4
			var thin := [x0 + 2.5, x1 - 2.5, z0 + 2.5, z1 - 2.5]
			s.box(x0, x1, z0, z1, 0, 7.0, D.concrete(s, Color("4d4a63")))
			_front(s, rng, rect, face)
			s.box(thin[0], thin[1], thin[2], thin[3], 7.0, 7.0 + h, s.m(Color("232c4c"), 0.6, 0.25))
			_bands(s, rng, thin, 7.0, floors, neon(s, NEONS[rng.randi() % NEONS.size()], 0.8))
			var trim: StandardMaterial3D = neon(s, NEONS[rng.randi() % NEONS.size()], 2.2)
			for c in [[thin[0], thin[2]], [thin[1], thin[3]]]:
				s.trim(c[0] - 0.14, c[0] + 0.14, c[1] - 0.14, c[1] + 0.14, 7.0, 7.0 + h + 2.0, trim)
		_:   # a yard with stacked containers
			var colours := [Color("b0503c"), Color("3c7890"), Color("b08a32")]
			for i in rng.randi_range(2, 4):
				var x := rng.randf_range(x0 + 4.0, x1 - 4.0)
				var z := rng.randf_range(z0 + 3.0, z1 - 3.0)
				var tall := rng.randi_range(1, 2)
				for level in tall:
					s.box(x - 3.6, x + 3.6, z - 1.3, z + 1.3, level * 2.7, level * 2.7 + 2.6, D.corrugated(s, colours[rng.randi() % 3]))

static func _blocks(s, roads: Dictionary, zones: Dictionary) -> void:
	var cell := 30.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 4217
	var zx := int((X1 - X0 - 20.0) / cell)
	var zz := int((Z1 - Z0 - 20.0) / cell)
	for i in zx:
		for j in zz:
			var cx := X0 + 10.0 + (i + 0.5) * cell
			var cz := Z0 + 10.0 + (j + 0.5) * cell
			var size := Vector2(cell - rng.randf_range(5.0, 9.0), cell - rng.randf_range(5.0, 9.0))
			var rect := [cx - size.x * 0.5, cx + size.x * 0.5, cz - size.y * 0.5, cz + size.y * 0.5]
			if RESERVED.any(func(r): return rect[0] < r[1] and rect[1] > r[0] and rect[2] < r[3] and rect[3] > r[2]):
				continue
			# Its corners and middles must all be clear of every road, pavement included.
			var near := INF
			for p in [[rect[0], rect[2]], [rect[1], rect[2]], [rect[0], rect[3]], [rect[1], rect[3]], [cx, rect[2]], [cx, rect[3]], [rect[0], cz], [rect[1], cz], [cx, cz]]:
				near = minf(near, Plan.clearance(roads, p[0], p[1]))
			if near < 4.6:
				continue
			var face := Vector3(1, 0, 0)
			var best := INF
			for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
				var away := Plan.clearance(roads, cx + d.x * 24.0, cz + d.z * 24.0)
				if away < best:
					best = away
					face = d
			# What stands here goes by the quarter: industry west and north-east, shops along the
			# boulevard, towers in the middle of the north side.
			var roll := rng.randf()
			var kind := 0
			if cx < -230.0:
				kind = 1 if roll < 0.42 else (2 if roll < 0.66 else (4 if roll < 0.74 else 0))
			elif cz > 140.0:
				kind = 0 if roll < 0.62 else (1 if roll < 0.82 else 2)
			elif cz < -130.0 and absf(cx) < 140.0:
				kind = 3 if roll < 0.38 else (0 if roll < 0.72 else 1)
			else:
				kind = 0 if roll < 0.42 else (1 if roll < 0.72 else (2 if roll < 0.86 else (3 if roll < 0.95 else 4)))
			var zone: Node3D = _zone_at(s, zones, cx, cz)
			var kit = zones["kit" + zone.name]
			s.root = zone
			_lot(s, kit, rng, rect, face, kind)
			if kind == 2:
				var door := Vector3(cx, 0.2, cz) + face * (size.x * 0.5 + 2.5 if absf(face.x) > 0.5 else size.y * 0.5 + 2.5)
				zones.doors.append([door, Vector3(cx, 0.2, cz)])

# Lamps only reach their own patch of the district, so each patch is its own few meshes.
static func _zone_at(s, zones: Dictionary, x: float, z: float) -> Node3D:
	var key := "Block%d_%d" % [int((x - X0) / 170.0), int((z - Z0) / 170.0)]
	if not zones.has(key):
		var zone := Node3D.new()
		zone.name = key
		zones.whole.add_child(zone)
		zones[key] = zone
		var kit = Kit.new(zone)
		kit.shade = 0.8
		zones["kit" + key] = kit
	return zones[key]

# ---------------------------------------------------------------- landmarks

# The district's mark: a rev counter the height of a tower block, needle in the red.
static func _tachometer(s) -> void:
	var c := Vector3(15, 0, 100)
	var stone: StandardMaterial3D = D.concrete(s, Color("5a5670"))
	s.box(c.x - 9, c.x + 9, c.z - 9, c.z + 9, 0, 3.0, stone)
	s.flight("Tower steps", Vector3(c.x, 0, c.z + 16), Vector3(c.x, 3.0, c.z + 9), 6.0, stone)
	for side in [-6.0, 6.0]:
		s.box(c.x + side - 1.2, c.x + side + 1.2, c.z - 1.6, c.z + 1.6, 3.0, 26.0, s.m(Color("262a44"), 0.6, 0.35))
		s.trim(c.x + side - 1.3, c.x + side + 1.3, c.z - 1.7, c.z + 1.7, 14.0, 14.4, neon(s, CYAN, 2.4))
	var hub := c + Vector3(0, 38, 0)
	for face in [-1.0, 1.0]:
		B.add_detail(s.root, "Dial", hub + Vector3(0, 0, face * 0.4), Vector3(23, 23, 0.3), s.m(Color("0f0d1c")), Vector3(0, 0, PI / 4))
		B.add_detail(s.root, "Dial2", hub + Vector3(0, 0, face * 0.5), Vector3(23, 23, 0.2), s.m(Color("0f0d1c")))
		for i in 25:
			var a := lerpf(PI * 1.2, -PI * 0.2, i / 24.0)
			var out := Vector3(cos(a), sin(a), 0)
			var red := i >= 19
			B.add_detail(s.root, "Tick", hub + out * 12.2 + Vector3(0, 0, face * 0.8), Vector3(2.4 if i % 3 == 0 else 1.4, 0.45, 0.2), neon(s, PINK if red else Color("eaf6ff"), 2.6 if red else 1.6), Vector3(0, 0, a))
		var a := lerpf(PI * 1.2, -PI * 0.2, 0.84)
		B.add_detail(s.root, "Needle", hub + Vector3(cos(a), sin(a), 0) * 5.0 + Vector3(0, 0, face * 0.95), Vector3(11.0, 0.55, 0.2), neon(s, AMBER, 3.0), Vector3(0, 0, a))
		say(s, "REDLINE", hub + Vector3(0, -5.5, face * 0.8), 0.0 if face > 0 else PI, 2.6, PINK)
		say(s, "CITY", hub + Vector3(0, -8.4, face * 0.8), 0.0 if face > 0 else PI, 1.6, CYAN)

# A car park you can drive up: two decks and a roof, a ramp between each, open sides.
static func _car_park(s) -> void:
	var deck: StandardMaterial3D = D.concrete(s, Color("716d80"))
	var paint: StandardMaterial3D = neon(s, Color("e9e4d8"), 0.25)
	var x0 := 190.0
	var x1 := 274.0
	var z0 := -100.0
	var z1 := 58.0
	for level in [1, 2]:
		var y: float = level * 5.0
		# Each deck leaves the ramp's slot open: the east side for the first, the west for the second.
		var slot_x := x1 - 12.0 if level == 1 else x0
		s.box(x0, x1, z0, z0 + 48.0, y - 0.4, y, deck)
		s.box(x0, x1, z0 + 112.0, z1, y - 0.4, y, deck)
		if level == 1:
			s.box(x0, slot_x, z0 + 48.0, z0 + 112.0, y - 0.4, y, deck)
		else:
			s.box(x0 + 12.0, x1, z0 + 48.0, z0 + 112.0, y - 0.4, y, deck)
		for edge: Array in [[x0, x0 + 0.4, z0, z1], [x1 - 0.4, x1, z0, z1], [x0, x1, z0, z0 + 0.4], [x0, x1, z1 - 0.4, z1]]:
			s.box(edge[0], edge[1], edge[2], edge[3], y, y + 1.0, deck)
			s.trim(edge[0] - 0.05, edge[1] + 0.05, edge[2] - 0.05, edge[3] + 0.05, y + 1.0, y + 1.12, neon(s, CYAN if level == 1 else PINK, 1.8))
		for k in 7:
			s.trim(x0 + 8.0 + k * 9.0, x0 + 8.3 + k * 9.0, z0 + 6.0, z0 + 20.0, y + 0.02, y + 0.04, paint)
	for x in [x0 + 0.8, x0 + 28.0, x1 - 28.0, x1 - 0.8]:
		for z in [z0 + 0.8, z0 + 46.0, z0 + 114.0, z1 - 0.8]:
			s.box(x - 0.5, x + 0.5, z - 0.5, z + 0.5, 0, 9.6, deck)
	B.add_ramp(s.root, "Park ramp 1", Vector3(x1 - 6.0, 0, z0 + 100.0), Vector3(x1 - 6.0, 5.0, z0 + 48.0), 11.0, deck)
	s.ramps.append({"entry": Vector3(x1 - 6.0, 0, z0 + 100.0), "landing": Vector3(x1 - 6.0, 5.0, z0 + 48.0)})
	B.add_ramp(s.root, "Park ramp 2", Vector3(x0 + 6.0, 5.0, z0 + 60.0), Vector3(x0 + 6.0, 10.0, z0 + 112.0), 11.0, deck)
	s.ramps.append({"entry": Vector3(x0 + 6.0, 5.0, z0 + 60.0), "landing": Vector3(x0 + 6.0, 10.0, z0 + 112.0)})
	say(s, "PARK + CHARGE", Vector3((x0 + x1) * 0.5, 12.4, z1), 0.0, 3.0, CYAN)
	say(s, "PARK + CHARGE", Vector3(x0, 12.4, (z0 + z1) * 0.5), -PI / 2, 3.0, CYAN)

static func _charging(s) -> void:
	var white: StandardMaterial3D = s.m(Color("c9c6d6"), 0.2, 0.5)
	for x in [196.0, 224.0, 252.0]:
		for z in [156.0, 196.0, 236.0]:
			s.box(x - 0.45, x + 0.45, z - 0.45, z + 0.45, 0, 5.4, white)
			s.box(x + 3.0, x + 4.0, z - 0.8, z + 0.8, 0, 2.2, s.m(Color("182a38"), 0.6, 0.3))
			s.trim(x + 2.96, x + 4.04, z - 0.5, z + 0.5, 1.4, 1.9, neon(s, LIME, 2.2))
	s.box(188, 264, 148, 244, 5.4, 6.2, white)
	s.trim(187.8, 264.2, 147.8, 244.2, 5.6, 5.95, neon(s, LIME, 1.8))
	for x in [204.0, 232.0, 256.0]:
		for z in [170.0, 214.0]:
			s.trim(x - 3, x + 3, z - 1, z + 1, 5.32, 5.4, neon(s, Color("f4fff0"), 2.0))
	say(s, "VOLTLINE  CHARGE", Vector3(226, 7.4, 244.3), 0.0, 1.8, LIME)
	say(s, "VOLTLINE  CHARGE", Vector3(226, 7.4, 147.7), PI, 1.8, LIME)

static func _dealership(s) -> void:
	var stone: StandardMaterial3D = D.concrete(s, Color("b9b4c6"))
	s.room(-195, -105, 220, 280, 7.0, "n", -150, 14.0, stone)
	var glass: StandardMaterial3D = s.m(Color("24425e"), 0.8, 0.12, 0.12)
	for x in range(-190, -108, 9):
		if absf(x + 150) > 9:
			s.trim(x, x + 7.5, 219.9, 220.0, 0.8, 5.6, glass)
			s.trim(x, x + 7.5, 219.86, 219.9, 5.65, 5.8, neon(s, PINK, 1.8))
			s.trim(x + 3.7, x + 3.82, 219.86, 219.9, 0.8, 5.6, s.m(Color("c9c6d6"), 0.6, 0.3))
	for i in 3:
		var at := Vector3(-178.0 + i * 28.0, 0, 252)
		s.box(at.x - 5, at.x + 5, at.z - 3.5, at.z + 3.5, 0, 0.5, s.m(Color("201d30"), 0.8, 0.2))
		s.trim(at.x - 5.1, at.x + 5.1, at.z - 3.6, at.z + 3.6, 0.42, 0.52, neon(s, NEONS[i], 2.2))
		preload("res://vault/streets.gd").vehicle(s, "Car_1_R", at + Vector3.UP * 0.5, 0.6 + i)
	for x in [-180.0, -150.0, -120.0]:
		s.trim(x - 4, x + 4, 249.6, 250.4, 6.7, 6.85, neon(s, Color("f6f2ff"), 2.0))
	say(s, "APEX MOTORS", Vector3(-150, 8.6, 219.6), PI, 2.6, PINK)

# Three tuning bays with roller doors up and a car on each floor.
static func _workshops(s) -> void:
	var names := ["TURBO CLINIC", "SIDEWAYS GARAGE", "PAINT + WRAP"]
	for i in 3:
		var x0 := -56.0 + i * 43.0
		s.room(x0, x0 + 38.0, 228, 276, 6.5, "n", x0 + 19.0, 16.0, D.corrugated(s, [Color("6a7492"), Color("8a586a"), Color("5c7c74")][i]))
		say(s, names[i], Vector3(x0 + 19.0, 7.8, 227.6), PI, 1.7, NEONS[i])
		s.box(x0 + 12, x0 + 26, 250, 258, 0, 0.35, D.iron(s))
		preload("res://vault/streets.gd").vehicle(s, "Car_1_R", Vector3(x0 + 19.0, 0.35, 254), PI / 2 + i * 0.25)
		for k in 4:
			s.box(x0 + 1.5 + k * 2.0, x0 + 2.9 + k * 2.0, 272, 274.4, 0, 0.9 + (k % 2) * 0.8, D.iron(s, Color("8c3040")))
		s.trim(x0 + 8, x0 + 30, 252, 252.4, 6.2, 6.34, neon(s, Color("eaf4ff"), 2.0))
		# The door frame lit, strip lights down the walls and a tool board at the back.
		for x in [x0 + 10.6, x0 + 27.2]:
			s.trim(x, x + 0.2, 227.8, 228.0, 0.1, 5.0, neon(s, NEONS[i], 2.0))
		s.trim(x0 + 10.6, x0 + 27.4, 227.8, 228.0, 5.0, 5.2, neon(s, NEONS[i], 2.0))
		for y in [1.6, 4.2]:
			s.trim(x0 + 0.55, x0 + 0.65, 232, 272, y, y + 0.12, neon(s, Color("eaf4ff"), 1.4))
			s.trim(x0 + 37.35, x0 + 37.45, 232, 272, y, y + 0.12, neon(s, NEONS[i], 1.4))
		s.trim(x0 + 10, x0 + 28, 275.3, 275.45, 2.2, 4.4, neon(s, Color("ffd9a0"), 0.6))

static func _club(s) -> void:
	var wall: StandardMaterial3D = D.brick(s, Color("70506c"))
	s.room(-424, -340, 40, 188, 9.0, "e", 114, 12.0, wall)
	# A stage, a bar, a balcony with stairs, and light on the floor.
	s.box(-420, -402, 80, 148, 0, 1.4, D.iron(s, Color("231d33")))
	s.flight("Stage steps", Vector3(-397, 0, 90), Vector3(-402, 1.4, 90), 3.0, D.iron(s))
	for z in [92.0, 114.0, 136.0]:
		s.box(-420, -416, z - 4, z + 4, 1.4, 6.0, s.m(Color("12101c")))
		s.trim(-415.9, -415.8, z - 3, z + 3, 2.0, 5.4, neon(s, NEONS[int(z) % 5], 1.6))
	for i in 9:
		for k in 5:
			if (i + k) % 2 == 0:
				s.trim(-394 + k * 6.0, -388.4 + k * 6.0, 84 + i * 7.0, 90 + i * 7.0, 0.01, 0.03, neon(s, NEONS[(i + k * 2) % 5], 0.5))
	s.box(-360, -342, 150, 186, 0, 1.2, D.iron(s, Color("3a2236")))
	s.box(-424, -340.6, 40.6, 62, 4.6, 5.0, D.concrete(s, Color("4a4460")))
	s.flight("Balcony stairs", Vector3(-352, 0, 86), Vector3(-352, 5.0, 62), 4.0, D.iron(s))
	for x in range(-420, -340, 16):
		s.trim(x, x + 8, 113, 115, 8.6, 8.75, neon(s, NEONS[posmod(x, 5)], 2.0))
	say(s, "AFTERBURN", Vector3(-339.6, 10.6, 114), PI / 2, 4.0, PINK)
	for k in 12:
		var z := 46.0 + k * 12.4
		s.trim(-423.45, -423.3, z, z + 0.3, 1.0, 8.0, neon(s, NEONS[k % 5], 1.6))
		s.trim(-340.7, -340.55, z, z + 0.3, 1.0, 8.0, neon(s, NEONS[(k + 2) % 5], 1.2))
	for y in [2.6, 6.4]:
		s.trim(-423, -341, 40.55, 40.7, y, y + 0.14, neon(s, PINK, 1.6))
		s.trim(-423, -341, 187.3, 187.45, y, y + 0.14, neon(s, CYAN, 1.6))
	for k in 6:
		s.trim(-360, -359.8, 152.0 + k * 5.6, 155.0 + k * 5.6, 1.2, 1.3, neon(s, AMBER, 2.0))

# The meet: cars under the expressway, lit from underneath.
static func _meet(s) -> void:
	for i in 7:
		var at := Vector3(-282.0 + i * 33.0, 0, -321.0 + (8.0 if i % 2 else -8.0))
		preload("res://vault/streets.gd").vehicle(s, "Car_1_R" if i % 3 else "Van_1", at, 0.4 + i * 1.3)
		s.trim(at.x - 2.4, at.x + 2.4, at.z - 2.4, at.z + 2.4, 0.02, 0.05, neon(s, NEONS[i % 5], 1.3))
		s.box(at.x + 4.0, at.x + 4.9, at.z - 0.5, at.z + 0.4, 0, 1.1, D.iron(s, Color("5a2a22")))
		s.trim(at.x + 4.15, at.x + 4.75, at.z - 0.35, at.z + 0.25, 1.1, 1.35, neon(s, AMBER, 2.6))
	for x in [-250.0, -120.0]:
		s.box(x - 8, x + 8, -296, -294, 0, 5.0, D.brick(s))
		Places.painted(s, Vector3(x - 7.5, 2.4, -296), Vector3(x + 7.5, 2.4, -296), PI, int(absf(x)), 6.0)
	say(s, "THE MEET  •  MIDNIGHT", Vector3(-180, 7.4, -310.4), 0.0, 1.8, VIOLET)

static func _works(s) -> void:
	var brick: StandardMaterial3D = D.brick(s, Color("8c5a54"))
	var iron: StandardMaterial3D = D.iron(s, Color("6a6f80"))
	for i in 3:
		var z := -268.0 + i * 24.0
		s.box(350, 358, z - 4, z + 4, 0, 34.0, brick)
		s.trim(349.8, 358.2, z - 4.2, z + 4.2, 31.0, 31.6, neon(s, PINK, 2.0))
	for side in [-1.0, 1.0]:
		var x: float = 381.0 + side * 34.0
		s.box(x - 0.8, x + 0.8, -181.6, -180.0, 0, 18.0, iron)
		s.box(x - 0.8, x + 0.8, -121.6, -120.0, 0, 18.0, iron)
	for z in [-180.8, -120.8]:
		s.box(345, 418, z - 0.7, z + 0.7, 18.0, 19.2, neon(s, Color("c98a1b"), 0.3))
	s.box(372, 376, -182, -120, 17.0, 18.0, iron)
	B.add_detail(s.root, "Hook", Vector3(374, 12.0, -150), Vector3(0.14, 10.0, 0.14), iron)
	for i in 8:
		var x := 348.0 + (i % 4) * 20.0
		var z := -168.0 + (i / 4) * 30.0
		for level in (1 + i % 3):
			s.box(x - 4, x + 4, z - 1.3, z + 1.3, level * 2.7, level * 2.7 + 2.6, D.corrugated(s, [Color("b0503c"), Color("3c7890"), Color("b08a32")][(i + level) % 3]))
	s.room(344, 392, -112, -78, 8.0, "w", -95, 9.0, brick)
	for x in [352.0, 368.0, 384.0]:
		s.box(x - 2, x + 2, -108, -102, 0, 3.0, iron)
	say(s, "THE WORKS", Vector3(343.6, 9.4, -95), -PI / 2, 2.4, AMBER)

# Painted boards on the district's walls of light: advertising, and something watching.
static func _billboards(s) -> void:
	var frame: StandardMaterial3D = s.m(Color("14111f"), 0.5, 0.5)
	for b: Array in [[Vector3(398, 10, 250), -0.9, "NITRO  NOODLES", "open till the sun", PINK], [Vector3(-398, 10, 252), 0.9, "SIDEWAYS  SEASON", "every friday  •  the meet", LIME],
			[Vector3(362, 22, -282), -0.7, "VOLTLINE", "charge fast. drive faster.", CYAN], [Vector3(-188, 14, -20), PI / 2, "APEX  MOTORS", "no brakes, no refunds", AMBER],
			[Vector3(92, 14, -20), -PI / 2, "AFTERBURN", "live on the west side", VIOLET]]:
		var at: Vector3 = b[0]
		var yaw: float = b[1]
		var out := Vector3(sin(yaw), 0, cos(yaw))
		for side in [-5.0, 5.0]:
			var foot: Vector3 = at + Vector3(cos(yaw), 0, -sin(yaw)) * side
			s.box(foot.x - 0.25, foot.x + 0.25, foot.z - 0.25, foot.z + 0.25, 0, at.y - 3.0, frame)
		B.add_detail(s.root, "Billboard", at, Vector3(15, 6.4, 0.4), frame, Vector3(0, yaw, 0))
		B.add_detail(s.root, "BillboardEdge", at + out * 0.05, Vector3(15.4, 0.22, 0.45), neon(s, b[4], 2.4), Vector3(0, yaw, 0))
		say(s, b[2], at + out * 0.3 + Vector3.UP * 0.7, yaw, 1.7, b[4])
		say(s, b[3], at + out * 0.3 + Vector3.DOWN * 1.7, yaw, 0.7, Color("f0ecff"))

# ---------------------------------------------------------------- where people walk and drive

# One graph over every road: points along each, joined to their neighbours and to any other road's
# point beside them at the same height.
static func _graphs(s, roads: Array, doors: Array) -> void:
	var made: Array = []
	var count := 0
	for road in roads:
		var points: PackedVector3Array = road.points
		var walked := 99.0
		var last := ""
		var first := ""
		for i in points.size():
			if i > 0:
				walked += points[i].distance_to(points[i - 1])
			if walked < 16.0 and i < points.size() - 1:
				continue
			walked = 0.0
			var at := points[i] + Vector3.UP * 0.2
			var key := ""
			for other: String in made:
				var p: Vector3 = s.nav[other]
				if Vector2(p.x - at.x, p.z - at.z).length() < 7.0 and absf(p.y - at.y) < 0.6:
					key = other
					break
			if key == "":
				key = "r%d" % count
				count += 1
				s.node(key, at)
				s.vnode(key, at)
				made.append(key)
			if last != "" and last != key:
				s.chain([last, key])
				s.vchain([last, key])
			if first == "":
				first = key
			last = key
		if road.closed and last != first:
			s.chain([last, first])
			s.vchain([last, first])
	# Crossroads and near misses: join what is within reach across two roads.
	for i in made.size():
		var a: Vector3 = s.nav[made[i]]
		for j in range(i + 1, made.size()):
			var b: Vector3 = s.nav[made[j]]
			if a.distance_to(b) < 15.0 and absf(a.y - b.y) < 0.6:
				s.chain([made[i], made[j]])
				s.vchain([made[i], made[j]])
	for door: Array in doors:
		var best := ""
		var far := INF
		for key: String in made:
			var d: float = s.nav[key].distance_to(door[0])
			if d < far:
				far = d
				best = key
		var outside := "d%d" % count
		var inside := "d%d" % (count + 1)
		count += 2
		s.node(outside, door[0])
		s.node(inside, door[1])
		s.chain([best, outside, inside])

static func _loot(s) -> void:
	for p: Vector3 in [Vector3(0, 0.2, 280), Vector3(-70, 0.2, 224), Vector3(120, 0.2, 100), Vector3(-30, 0.2, -60), Vector3(150, 0.2, -20),
			Vector3(232, 0.2, -30), Vector3(232, 5.2, -80), Vector3(232, 10.2, 20), Vector3(226, 0.2, 176), Vector3(-150, 0.2, 235),
			Vector3(-37, 0.2, 240), Vector3(49, 0.2, 240), Vector3(-380, 0.2, 110), Vector3(-411, 1.6, 114), Vector3(-380, 5.2, 50),
			Vector3(-180, 0.2, -312), Vector3(366, 0.2, -95), Vector3(381, 0.2, -150), Vector3(15, 3.2, 92), Vector3(-230, 0.2, -20),
			Vector3(60, 7.2, -62), Vector3(440, 12.2, -200), Vector3(0, 12.2, -320), Vector3(-440, 0.2, 90), Vector3(320, 0.2, -190)]:
		s.spots.append(p)
	for p: Array in [[Vector3(30, 0.2, 280), "health"], [Vector3(-120, 0.2, -60), "health"], [Vector3(232, 5.2, 30), "health"], [Vector3(-390, 0.2, 170), "health"],
			[Vector3(200, 0.2, 200), "health"], [Vector3(-60, 0.2, -185), "health"], [Vector3(232, 10.2, -60), "sniper"], [Vector3(15, 3.2, 108), "rail"],
			[Vector3(-352, 0.2, 170), "shotgun"], [Vector3(381, 0.2, -205), "launcher"]]:
		s.pickups.append({"pos": p[0], "kind": p[1], "fixed": true})
	for p: Vector3 in [Vector3(0, 0.2, 262), Vector3(-30, 0.2, -36), Vector3(180, 0.2, 130), Vector3(-260, 0.2, 100), Vector3(120, 0.2, -180),
			Vector3(-340, 0.2, 210), Vector3(232, 0.2, 84), Vector3(-200, 0.2, -200), Vector3(290, 0.2, -190), Vector3(-96, 0.2, 250)]:
		s.spawns.append(p)
	for bay: Array in [[Vector3(-20, 0.2, 289), "car", -PI / 2], [Vector3(8, 0.2, 311), "bike", -PI / 2], [Vector3(150, 0.2, -90), "car", 0.0], [Vector3(-320, 0.2, 40), "bike", PI],
			[Vector3(210, 0.2, 140), "car", 0.0], [Vector3(-150, 0.2, -210), "car", PI], [Vector3(232, 0.2, -30), "bike", 0.0], [Vector3(-230, 0.2, 160), "car", PI]]:
		s.vspawns.append({"pos": bay[0], "kind": bay[1], "yaw": bay[2]})

# The district's people: dancing, working, meeting and walking the boulevard.
static func _people(s, crowd) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	for i in 14:
		Places.person(s, crowd, rng, "dance", Vector3(-392 + (i % 4) * 6.0 + rng.randf(), 0.05, 92 + (i / 4) * 11.0 + rng.randf()), rng.randf() * TAU)
	for p: Array in [[Vector3(-412, 1.4, 112), PI / 2], [Vector3(-357, 0, 168), -PI / 2], [Vector3(-44, 0, 246), PI / 3], [Vector3(11, 0, 249), -0.8], [Vector3(56, 0, 252), 1.9],
			[Vector3(363, 0, -92), 0.4], [Vector3(-168, 0, 246), 2.6], [Vector3(199, 0, 158), -1.2]]:
		Places.person(s, crowd, rng, "work", p[0], p[1])
	for i in 16:
		var car := Vector3(-282.0 + (i % 7) * 33.0, 0, -321.0 + (8.0 if (i % 7) % 2 else -8.0))
		var away := Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * 4.2
		Places.person(s, crowd, rng, "idle", car + away, atan2(-away.x, -away.z) + PI)
	for p: Vector3 in [Vector3(-335, 0, 104), Vector3(-335, 0, 124), Vector3(207, 0, 176), Vector3(235, 0, 214), Vector3(-146, 0, 214), Vector3(26, 0, 90), Vector3(2, 0, 116)]:
		Places.person(s, crowd, rng, "idle", p, rng.randf() * TAU)
	for i in 10:
		var x := -250.0 + i * 52.0
		var z := 312.6 if i % 2 else 287.4
		Places.person(s, crowd, rng, "walk", Vector3(x, 0.02, z), 0.0, {"b": Vector3(x + 18.0, 0.02, z), "speed": rng.randf_range(0.8, 1.3)})

# Ambient traffic goes round the metropolitan loop, which never leaves the ground.
static func _traffic() -> Dictionary:
	var nodes := {}
	var edges: Array = []
	var points := Plan.line(Plan.METRO)
	var walked := 99.0
	var count := 0
	for i in points.size():
		if i > 0:
			walked += points[i].distance_to(points[i - 1])
		if walked >= 24.0 and points[i].distance_to(points[0]) > (12.0 if count > 0 else -1.0):
			walked = 0.0
			nodes["t%d" % count] = points[i] + Vector3.UP * 0.2
			count += 1
	for i in count:
		edges.append(["t%d" % i, "t%d" % ((i + 1) % count)])
	return {"vehicle_ai_nodes": nodes, "vehicle_ai_edges": edges}

static func build(s) -> Dictionary:
	var whole: Node3D = s.root
	var roads := Plan.roads()
	var everything := Plan.index(roads)
	var ground := Plan.index(roads.filter(func(r): return _highest(r.points) < 0.25))
	var zones := {"whole": whole, "doors": []}

	var base := Node3D.new()
	base.name = "Ground"
	whole.add_child(base)
	s.root = base
	_ground(s)
	s.join_static(base)

	# Each road is its own mesh and body: the deck of one never hides another's collision.
	var tar := Node3D.new()
	tar.name = "Roads"
	whole.add_child(tar)
	s.root = tar
	for i in roads.size():
		_road(s, roads[i], i, ground)

	var works := Node3D.new()
	works.name = "Furniture"
	whole.add_child(works)
	s.root = works
	_lamps(s, roads, everything)
	_gantries(s)
	_billboards(s)
	tile_boxes(works)
	s.join_static(works, 260.0, false)

	var verge := Node3D.new()
	verge.name = "Roadsides"
	whole.add_child(verge)
	s.root = verge
	_roadsides(s, roads, everything)
	tile_boxes(verge)
	s.join_static(verge, 200.0, false)

	var built := Node3D.new()
	built.name = "Blocks"
	whole.add_child(built)
	zones.whole = built
	_blocks(s, everything, zones)
	for key: String in zones:
		if key.begins_with("Block"):
			tile_boxes(zones[key])
			zones["kit" + key].commit()
	s.join_static(built, 240.0, false)

	for part: Callable in [_tachometer, _car_park, _charging, _dealership, _workshops, _club, _meet, _works, _tunnel]:
		var zone := Node3D.new()
		zone.name = String(part.get_method()).trim_prefix("_").capitalize()
		whole.add_child(zone)
		s.root = zone
		part.call(s)
		tile_boxes(zone)
		s.join_static(zone, 200.0, false)

	var sky := Node3D.new()
	sky.name = "Skyline"
	whole.add_child(sky)
	s.root = sky
	skyline(s, 530, 390, false)
	tile_boxes(sky)
	s.join_static(sky, 600.0, false)
	s.root = whole
	_graphs(s, roads, zones.doors.slice(0, 40))
	_loot(s)
	var crowd = preload("res://civilians.gd").new()
	crowd.name = "RedlineCivilians"
	whole.add_child(crowd)
	_people(s, crowd)
	var extra := _traffic()
	extra.large = true
	return extra
