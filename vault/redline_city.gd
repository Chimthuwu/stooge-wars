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
const CityKit := preload("res://vault/city_kit.gd")
const Blocks := preload("res://vault/redline_blocks.gd")
const Venues := preload("res://vault/redline_venues.gd")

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
	var ground: StaticBody3D = B.add_box(s.root, "Ground", Vector3((X0 + X1) * 0.5, -3.0, (Z0 + Z1) * 0.5), Vector3(X1 - X0, 6.0, Z1 - Z0), s.m(Color.BLACK))
	for mesh in ground.find_children("*", "MeshInstance3D", true, false):
		mesh.free()      # what is seen of it is poured by the city kit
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
			var mark := Props.begin(s)
			s.box(foot.x - 0.09, foot.x + 0.09, foot.z - 0.09, foot.z + 0.09, foot.y, foot.y + 8.0, pole)
			s.trim(foot.x - 0.2, foot.x + 0.2, foot.z - 0.2, foot.z + 0.2, foot.y, foot.y + 0.7, pole)
			var head := foot - right * side * 2.2 + Vector3.UP * 8.0
			var turn := Vector3(0, atan2(right.x, right.z), 0)
			B.add_detail(s.root, "Arm", (foot + Vector3.UP * 8.0 + head) * 0.5, Vector3(0.14, 0.12, 2.3), pole, turn)
			B.add_detail(s.root, "Lamp", head, Vector3(0.6, 0.18, 0.9), neon(s, Color("ffd39a") if k % 5 else Color("bfe8ff"), 2.4), turn)
			pools.append([Vector3(head.x, points[i].y, head.z), k % 5 != 0, 12.0])
			Props.end(mark, "lamp", [Vector3(head.x, points[i].y, head.z)])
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
		mat.emission = Color("8a5426") if warm else Color("24465e")
		mat.emission_energy_multiplier = 1.5
		mat.disable_fog = true                 # or haze turns the discs grey
		mat.set_meta("street_light", true)      # out by day, where there is weather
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
				tool.add_vertex(at + Vector3(corner[0], 0, corner[1]) * (pool[2] if pool.size() > 2 else 9.5))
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
				var mark := Props.begin(s)
				s.box(at.x - 0.9, at.x + 0.9, at.z - 0.9, at.z + 0.9, 0, 0.45, D.concrete(s, Color("77728a")))
				Coast.palm(s, kit, at + Vector3.UP * 0.45, rng.randi() % 6, rng.randf_range(0.85, 1.2))
				Props.end(mark, "tree")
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

# ---------------------------------------------------------------- plain blocks
# Redline's own lots are redline_blocks.gd now; Midnight Interchange still builds with these.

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

const SHOPS := ["NITRO NOODLES", "APEX TYRES", "DRIFT KING", "24/7 MART", "CHROME DINER", "TURBO CLINIC", "VOLT CHARGE", "NIGHT OWL", "PISTON BAR", "OVERDRIVE", "SLIPSTREAM", "GEARBOX ARCADE", "MIDNIGHT RAMEN", "BOOST JUICE", "THE PIT STOP"]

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

# From where people and guns start to the street on foot, found by tools/redline_walkways.gd.
static func _walkways(s, file := "res://vault/redline_walkways.gd") -> void:
	var streets: Array = s.nav.keys().filter(func(id): return id.begins_with("r") or id.begins_with("d"))
	var made := {}
	for way: Array in load(file).WAYS:
		var last := ""
		for i in way.size():
			var at: Vector3 = way[i] + Vector3.UP * 0.2
			var key := ""
			if i == way.size() - 1:
				for id: String in streets:
					if key == "" or s.nav[id].distance_to(at) < s.nav[key].distance_to(at):
						key = id
			else:
				key = made.get(at.snappedf(0.1), "")
				if key == "":
					key = "w%d" % made.size()
					made[at.snappedf(0.1)] = key
					s.node(key, at)
			if last != "" and last != key:
				s.chain([last, key])
			last = key
	var places := {}
	for id: String in s.nav:
		places[Vector3i(((s.nav[id] - Vector3.UP * 0.2) * 10.0).round())] = id
	for link: Array in load(file).LINKS:
		if places.has(link[0]) and places.has(link[1]):
			s.chain([places[link[0]], places[link[1]]])

static func _loot(s) -> void:
	for p: Vector3 in [Vector3(0, 0.2, 280), Vector3(-70, 0.2, 224), Vector3(120, 0.2, 100), Vector3(-30, 0.2, -60), Vector3(150, 0.2, -20),
			Vector3(232, 0.2, -30), Vector3(232, 5.2, -80), Vector3(235, 10.2, 20), Vector3(226, 0.2, 176), Vector3(-150, 0.2, 235),
			Vector3(-37, 0.2, 240), Vector3(49, 0.2, 240), Vector3(-380, 0.2, 110), Vector3(-411, 1.6, 114), Vector3(-372.5, 5.2, 55),
			Vector3(-177.5, 0.2, -310), Vector3(366, 0.2, -95), Vector3(381, 0.2, -150), Vector3(15, 3.2, 92), Vector3(-230, 0.2, -20),
			Vector3(60, 7.2, -62), Vector3(440, 12.2, -200), Vector3(0, 12.2, -320), Vector3(-440, 0.2, 90), Vector3(320, 0.2, -190)]:
		s.spots.append(p)
	for p: Array in [[Vector3(30, 0.2, 280), "health"], [Vector3(-120, 0.2, -60), "health"], [Vector3(232, 5.2, 30), "health"], [Vector3(-390, 0.2, 170), "health"],
			[Vector3(200, 0.2, 200), "health"], [Vector3(-60, 0.2, -185), "health"], [Vector3(232, 10.2, -60), "sniper"], [Vector3(15, 3.2, 108), "rail"],
			[Vector3(-352, 0.2, 170), "shotgun"], [Vector3(381, 0.2, -205), "launcher"],
			[Vector3(-7, 0.2, 256), "laser"], [Vector3(303, 0.2, -195), "nailer"], [Vector3(-255, 0.2, 106), "grenade"], [Vector3(238, 0.2, 90), "arc"]]:
		s.pickups.append({"pos": p[0], "kind": p[1], "fixed": true})
	for p: Vector3 in [Vector3(0, 0.2, 262), Vector3(-30, 0.2, -36), Vector3(180, 0.2, 130), Vector3(-260, 0.2, 100), Vector3(120, 0.2, -180),
			Vector3(-335.5, 0.2, 210), Vector3(232, 0.2, 84), Vector3(-200, 0.2, -200), Vector3(290, 0.2, -190), Vector3(-96, 0.2, 250)]:
		s.spawns.append(p)
	for bay: Array in [[Vector3(-20, 0.2, 289), "car", -PI / 2], [Vector3(8, 0.2, 311), "bike", -PI / 2], [Vector3(150, 0.2, -90), "car", 0.0], [Vector3(-320, 0.2, 40), "bike", PI],
			[Vector3(210, 0.2, 140), "car", 0.0], [Vector3(-150, 0.2, -210), "car", PI], [Vector3(232, 0.2, -30), "bike", 0.0], [Vector3(-230, 0.2, 160), "car", PI]]:
		s.vspawns.append({"pos": bay[0], "kind": bay[1], "yaw": bay[2]})

# People out on the pavements, walking a stretch and back. Everybody with a reason to be somewhere is
# placed with that place (redline_blocks, redline_venues).
static func _people(roads: Array, near_roads: Dictionary, city) -> void:
	city.at(0, 0, 0)
	city.rng.seed = 5150
	var count := 0
	for road in roads:
		if road.cut:
			continue
		var points: PackedVector3Array = road.points
		var walked := 0.0
		for i in points.size() - 8:
			walked += points[i].distance_to(points[i + 1])
			if walked < 15.0 or points[i].y > 0.25 or points[i + 7].y > 0.25:
				continue
			walked = 0.0
			count += 1
			var side := 1.0 if count % 2 else -1.0
			var off: float = float(road.half) + (1.2 if count % 3 else 1.9)
			var a: Vector3 = points[i] + _side(points, i, road.closed) * side * off
			var b: Vector3 = points[i + 7] + _side(points, i + 7, road.closed) * side * off
			if Plan.clearance(near_roads, a.x, a.z) < 0.8 or Plan.clearance(near_roads, b.x, b.z) < 0.8 or a.distance_to(b) < 9.0 or (a.x < -424.0 and a.z > -2.0 and a.z < 182.0):
				continue
			city.person("walk", a + Vector3.UP * 0.02, 0.0, b + Vector3.UP * 0.02)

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

# Everyday traffic both ways round all three circuits: two lanes a side on the boulevard, so the metro
# keeps to the kerb and the expressway to the middle.
static func _civil() -> Dictionary:
	var Traffic := preload("res://civil_traffic.gd")
	var routes: Array = []
	for plan: Array in [[Plan.METRO, 6.9], [Plan.EXPRESSWAY, 2.9], [Plan.TECHNICAL, 5.0]]:
		var middle := Plan.line(plan[0])
		for way in 2:
			if way == 1:
				middle.reverse()
			var lane: Array = []
			var n := middle.size()
			for i in n:
				var ahead := middle[(i + 1) % n] - middle[posmod(i - 1, n)]
				ahead.y = 0.0
				var p := middle[i] + ahead.normalized().cross(Vector3.UP) * float(plan[1]) + Vector3.UP * 0.06
				if lane.is_empty() or p.distance_to(lane[-1]) > 0.8:
					lane.append(p)
			routes.append(Traffic.lane(lane, 1.2))
	var crossings := [[Vector3(320, 0, 300), 30.0], [Vector3(-320, 0, 300), 30.0], [Vector3(-230, 0, -60), 15.0], [Vector3(-150, 0, -110), 15.0]]
	return {"routes": routes, "crossings": crossings, "cars": 44, "speed": 12.5, "night": 0.8}

static func build(s) -> Dictionary:
	var whole: Node3D = s.root
	var roads := Plan.roads()
	var everything := Plan.index(roads)
	var ground := Plan.index(roads.filter(func(r): return _highest(r.points) < 0.25))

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

	var crowd = preload("res://civilians.gd").new()
	crowd.name = "RedlineCivilians"
	whole.add_child(crowd)
	var built := Node3D.new()
	built.name = "Blocks"
	whole.add_child(built)
	s.root = built
	var models = GreenKit.new(built)
	var city: CityKit = CityKit.new(built, 7411)
	city.setup(s, models, crowd)
	city.at(0, 0, 0)
	city.floor_(X0, X1, Z0, Z1, CityKit.ASPHALT, Color(0.30, 0.29, 0.31), 0.0)
	Blocks.build(city)
	Venues.build(city, s)
	_people(roads, everything, city)
	city.commit()
	models.commit()
	tile_boxes(city.cars_root)
	s.join_static(city.cars_root, 240.0, false)     # the rest is already in batches, with colours a join would drop
	built.set_meta("neon", city.neon)
	_pools(s, city.pools)

	var sky := Node3D.new()
	sky.name = "Skyline"
	whole.add_child(sky)
	s.root = sky
	skyline(s, 530, 390, false)
	tile_boxes(sky)
	s.join_static(sky, 600.0, false)
	s.root = whole
	_graphs(s, roads, s.get_meta("doors", []))
	_walkways(s)
	_loot(s)
	var extra := _traffic()
	extra.civil_traffic = _civil()
	extra.large = true
	return extra
