extends RefCounted
# Neon Shores' city blocks. Each function fills one zone; neon_shores.gd joins it. The plan (x east,
# z south): quarantine x -215..-133, hotels x -115..115, multistorey x 135..213, all z -90..-12; club
# x -213..-135, restaurant lane x -117..-10, aquarium x 14..113, pool park x 135..213, all z 14..88.

const B := preload("res://arena_builder.gd")
const Site := preload("res://arena_site.gd")
const D := preload("res://vault/kickflip_district.gd")
const Places := preload("res://vault/kickflip_places.gd")
const Streets := preload("res://vault/streets.gd")

# The district module holds the materials and helpers; loaded late, as it loads this one.
static func N() -> GDScript:
	return load("res://vault/neon_shores.gd")

static func say(s, text: String, at: Vector3, yaw: float, size: float, color: Color) -> void:
	Places.say(s, text, at, yaw, size, color)

static func person(s, crowd, rng: RandomNumberGenerator, role: String, at: Vector3, yaw: float, extra := {}) -> void:
	Places.person(s, crowd, rng, role, at, yaw, extra)

# ---------------------------------------------------------------- facades
# Deco windows on a wall from `a` to `b` (left to right seen from outside): a ledge at every floor
# and a band of panes, some lit.
static func face(s, rng: RandomNumberGenerator, a: Vector3, b: Vector3, floors: int, ledge: StandardMaterial3D, step := 3.2) -> void:
	var along := b - a
	var length := along.length()
	var right := along / length
	var out := right.cross(Vector3.UP)
	var yaw := atan2(out.x, out.z)
	var turn := Vector3(0, yaw, 0)
	var dark: StandardMaterial3D = s.m(Color("1c2a44"), 0.7, 0.15)
	var warm: StandardMaterial3D = s.m(Color("ffcf8a"), 0.0, 0.3, 0.9)
	var cool: StandardMaterial3D = s.m(Color("8fe0ea"), 0.0, 0.3, 0.7)
	var panes := maxi(1, int((length - 1.0) / 2.6))
	var wide := (length - 1.0) / panes
	for f in floors:
		var y := a.y + f * step
		B.add_detail(s.root, "Ledge", a + right * length * 0.5 + out * 0.35 + Vector3.UP * (y - a.y + step - 0.15), Vector3(length + 0.3, 0.22, 0.8), ledge, turn)
		for k in panes:
			var roll := rng.randf()
			var mat := warm if roll < 0.2 else (cool if roll < 0.3 else dark)
			var at := a + right * (0.5 + (k + 0.5) * wide) + out * 0.06
			at.y = y + 1.5
			B.add_detail(s.root, "Pane", at, Vector3(wide - 0.35, 1.9, 0.1), mat, turn)

# All four faces of a box tower.
static func faces(s, rng: RandomNumberGenerator, x0: float, x1: float, z0: float, z1: float, y0: float, floors: int, ledge: StandardMaterial3D) -> void:
	face(s, rng, Vector3(x0, y0, z1), Vector3(x1, y0, z1), floors, ledge)
	face(s, rng, Vector3(x1, y0, z0), Vector3(x0, y0, z0), floors, ledge)
	face(s, rng, Vector3(x1, y0, z1), Vector3(x1, y0, z0), floors, ledge)
	face(s, rng, Vector3(x0, y0, z0), Vector3(x0, y0, z1), floors, ledge)

# An eight-sided solid drawn as a drum: two boxes turned across each other, nothing sticking out.
static func round_solid(s, x: float, z: float, r: float, y0: float, y1: float, mat: StandardMaterial3D) -> void:
	B.add_detail_cylinder(s.root, "Drum", Vector3(x, (y0 + y1) * 0.5, z), r, r, y1 - y0, mat)
	var side := r * 1.38
	for turn in [0.0, PI / 4]:
		var body := StaticBody3D.new()
		body.position = Vector3(x, (y0 + y1) * 0.5, z)
		body.rotation.y = turn
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(side, y1 - y0, side)
		shape.shape = box
		body.add_child(shape)
		s.root.add_child(body)

# ---------------------------------------------------------------- the streets' own furniture
static func streetscape(s, kit, crowd) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var n := N()
	var pole: StandardMaterial3D = s.m(Color("2b2f45"), 0.6, 0.45)
	# Lamps with a neon collar down every street, and palms between them.
	var i := 0
	for x in range(-204, 210, 24):
		for side in [-1.0, 1.0]:
			if absf(x) < 14 or absf(absf(x) - 125.0) < 12 or absf(absf(x) - 36.0) < 4 or absf(absf(x) - 91.0) < 4:
				continue
			s.box(x - 0.14, x + 0.14, side * 10.4 - 0.14, side * 10.4 + 0.14, 0, 6.4, pole)
			B.add_detail(s.root, "Arm", Vector3(x, 6.35, side * 9.6), Vector3(0.12, 0.12, 1.8), pole)
			B.add_detail(s.root, "Lamp", Vector3(x, 6.2, side * 8.8), Vector3(0.5, 0.16, 0.7), n.glow(s, Color("ffd9a8") , 2.0))
			s.trim(x - 0.2, x + 0.2, side * 10.4 - 0.2, side * 10.4 + 0.2, 4.0, 4.18, n.glow(s, Color("ff5fa8") if i % 2 else Color("4ff0dd"), 2.0))
			i += 1
			if i % 3 == 0:
				n.plant(s, kit, Vector3(x + 3.0, 0, side * 10.6), i)
	for z in range(-80, 90, 16):
		if absf(z) < 14:
			continue
		for cx: float in [-125.0, 0.0, 125.0]:
			var half := 9.6 if cx == 0.0 else 7.4
			for at: Vector3 in [Vector3(cx - half, 0, z), Vector3(cx + half, 0, z + 8)]:
				if (absf(absf(at.x) - 9.5) < 2.5 or absf(absf(at.x) - 117.5) < 2.5) and at.z > -40 and at.z < -6:
					continue
				n.palm(s, kit, at, int(z + cx), 0.85)
	# Parked cars along Flamingo Way, clear of the lane.
	for x in [-190.0, -160.0, -76.0, -52.0, 52.0, 76.0, 160.0, 196.0]:
		Streets.vehicle(s, ["Car_1_R", "Van_1", "Pick_Up_1"][int(absf(x)) % 3], Vector3(x, 0, 7.4 if x < 0 else -7.4), PI / 2)
	# Arches at both ends of Flamingo Way: the landmarks you steer by.
	for d in [-1.0, 1.0]:
		var x: float = d * 213.0
		for z in [-10.8, 10.8]:
			s.box(x - 0.8, x + 0.8, z - 0.8, z + 0.8, 0, 10, n.stucco(s, Color("f08fa0")))
		s.trim(x - 0.5, x + 0.5, -10.8, 10.8, 9, 11, s.m(Color("2b1f4a")))
		s.trim(x - 0.55, x + 0.55, -10.8, 10.8, 11.0, 11.25, n.glow(s, Color("4ff0dd"), 2.4))
		say(s, "FLAMINGO WAY", Vector3(x + d * 0.6, 10, 0), d * PI / 2, 1.3, Color("ffd36b"))
		say(s, "FLAMINGO WAY", Vector3(x - d * 0.6, 10, 0), -d * PI / 2, 1.3, Color("ffd36b"))
	for walk in [[Vector3(-118, 0, 11.6), Vector3(-20, 0, 11.6)], [Vector3(20, 0, -11.6), Vector3(112, 0, -11.6)], [Vector3(-112, 0, -11.6), Vector3(-30, 0, -11.6)], [Vector3(30, 0, 11.6), Vector3(110, 0, 11.6)], [Vector3(10, 0, 20), Vector3(10, 0, 80)], [Vector3(-10, 0, -80), Vector3(-10, 0, -20)]]:
		person(s, crowd, rng, "walk", walk[0], 0.0, {"b": walk[1], "speed": rng.randf_range(0.8, 1.3)})

# ---------------------------------------------------------------- the hotels
const HOTELS := [[-115.0, "MIRAGE", "f4a6b0"], [-60.0, "FLAMINGO", "7fd6cc"], [12.0, "AZURE", "e8ecf6"], [67.0, "SOLARIS", "ffc27a"]]

static func hotels(s, kit, crowd) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var n := N()
	var trim: StandardMaterial3D = n.stucco(s, Color("fff1e4"))
	for i in HOTELS.size():
		var x0: float = HOTELS[i][0]
		_podium(s, kit, crowd, rng, i, x0, x0 + 48.0, Color(HOTELS[i][2]), HOTELS[i][1])
	# The towers stand on the north half of each podium; the south half is its terrace.
	var pink: StandardMaterial3D = n.stucco(s, Color("f4a6b0"))
	# Mirage: a stepped pyramid of floors with a fin up the front and a needle.
	var y := 5.0
	for tier in 3:
		var in_by := tier * 5.0
		var floors: int = [5, 3, 3][tier]
		s.box(-113 + in_by, -69 - in_by, -82 + tier * 3.0, -60, y, y + floors * 3.2, pink)
		faces(s, rng, -113 + in_by, -69 - in_by, -82 + tier * 3.0, -60, y, floors, trim)
		y += floors * 3.2
		s.trim(-113.4 + in_by, -68.6 - in_by, -60.4, -59.6, y, y + 0.35, n.glow(s, Color("ff5fa8"), 2.2))
	s.box(-92.5, -89.5, -60, -58.6, 5, y + 7, trim)
	s.trim(-91.25, -90.75, -58.6, -58.5, 8, y + 7, n.glow(s, Color("ff5fa8"), 2.4))
	B.add_detail_cylinder(s.root, "Needle", Vector3(-91, y + 14, -70), 0.05, 0.7, 14, trim)
	say(s, "MIRAGE", Vector3(-91, y - 1.6, -58.45), 0.0, 2.6, Color("fff6d8"))
	# Flamingo: a tower that bends round the pool in seven panels.
	var teal: StandardMaterial3D = n.stucco(s, Color("7fd6cc"))
	for k in 7:
		var t := (k - 3) / 3.0
		var at := Vector3(-36.0 + t * 19.0, 0, -76.0 + t * t * 12.0)
		var yaw := -atan(t * 24.0 / 19.0)
		var tall := 8 + (3 - absi(k - 3))
		var body := B.add_box(s.root, "Curve", at + Vector3.UP * (5 + tall * 1.6), Vector3(7.4, tall * 3.2, 9.0), teal)
		body.rotation.y = yaw
		var basis := Basis(Vector3.UP, yaw)
		var half := basis.x * 3.6
		face(s, rng, at + basis.z * 4.5 - half + Vector3.UP * 5, at + basis.z * 4.5 + half + Vector3.UP * 5, tall, trim)
		face(s, rng, at - basis.z * 4.5 + half + Vector3.UP * 5, at - basis.z * 4.5 - half + Vector3.UP * 5, tall, trim)
		B.add_detail(s.root, "Crown", at + Vector3.UP * (5.2 + tall * 3.2), Vector3(7.5, 0.3, 9.2), n.glow(s, Color("4ff0dd"), 1.8), Vector3(0, yaw, 0))
	say(s, "FLAMINGO", Vector3(-36, 42.6, -71.3), 0.0, 2.6, Color("ff7ab0"))
	# Azure: two slender blades joined high up.
	var white: StandardMaterial3D = n.stucco(s, Color("e8ecf6"))
	for pair in [[14.0, 28.0, 14], [44.0, 58.0, 11]]:
		s.box(pair[0], pair[1], -82, -62, 5, 5 + pair[2] * 3.2, white)
		faces(s, rng, pair[0], pair[1], -82, -62, 5, pair[2], n.stucco(s, Color("5f9fd8")))
		var top: float = 5 + pair[2] * 3.2
		s.trim(pair[0] - 0.3, pair[1] + 0.3, -82.3, -61.7, top, top + 0.4, n.glow(s, Color("5fb8ff"), 2.0))
		s.box((pair[0] + pair[1]) * 0.5 - 0.5, (pair[0] + pair[1]) * 0.5 + 0.5, -78, -66, top, top + 6, white)
	for h in [18.0, 30.0]:
		s.box(28, 44, -74, -70, h, h + 1.6, n.stucco(s, Color("5f9fd8")))
		s.trim(28, 44, -70.05, -69.95, h + 0.6, h + 1.0, n.glow(s, Color("ffe6b0"), 1.4))
	say(s, "AZURE", Vector3(21, 46, -61.4), 0.0, 2.4, Color("8ad8ff"))
	# Solaris: a drum ringed with balconies under a golden disc.
	var sun: StandardMaterial3D = n.stucco(s, Color("ffc27a"))
	round_solid(s, 91, -71, 12.0, 5, 40, sun)
	for f in range(1, 11):
		B.add_detail_cylinder(s.root, "Balcony", Vector3(91, 5 + f * 3.2, -71), 13.2, 13.2, 0.3, trim)
		for k in 20:
			var a := TAU * k / 20.0
			var mat: StandardMaterial3D = s.m(Color("ffcf8a"), 0.0, 0.3, 0.9) if rng.randf() < 0.3 else s.m(Color("1c2a44"), 0.7, 0.15)
			B.add_detail(s.root, "Pane", Vector3(91 + sin(a) * 12.05, 5 + f * 3.2 - 1.6, -71 + cos(a) * 12.05), Vector3(2.6, 2.0, 0.1), mat, Vector3(0, a, 0))
	B.add_detail_cylinder(s.root, "Disc", Vector3(91, 43, -71), 15.0, 15.0, 1.0, n.glow(s, Color("ffb648"), 1.2))
	B.add_detail_cylinder(s.root, "Cap", Vector3(91, 45, -71), 4.0, 9.0, 3.0, sun)
	say(s, "SOLARIS", Vector3(91, 9, -58.6), 0.0, 2.2, Color("fff6d8"))
	B.add_grapple_box(s.root, "Sky hook", Vector3(91, 47.5, -71), Vector3(3, 1.5, 3), n.glow(s, Color("4ff0dd"), 2.0))
	# Through every lobby from side street to side street, by the side doors.
	N().path(s, [-125.0, -91.0, -36.0, 36.0, 91.0, 125.0].map(func(x): return Vector3(x, 0.2, -37)))
	_roof_route(s, crowd, rng)

# A podium: a walk-in ground floor with a lobby, and a roof terrace with a pool.
static func _podium(s, kit, crowd, rng: RandomNumberGenerator, i: int, x0: float, x1: float, tint: Color, name: String) -> void:
	var n := N()
	var wall: StandardMaterial3D = n.stucco(s, tint)
	var trim: StandardMaterial3D = n.stucco(s, Color("fff1e4"))
	var mid := (x0 + x1) * 0.5
	var neon: StandardMaterial3D = n.glow(s, [Color("ff5fa8"), Color("4ff0dd"), Color("5fb8ff"), Color("ffb648")][i], 2.2)
	# Walls, with a wide front door and two side doors.
	s.box(x0, x1, -84, -83.4, 0, 4.4, wall)
	for x in [x0, x1 - 0.6]:
		s.box(x, x + 0.6, -83.4, -40, 0, 4.4, wall)
		s.box(x, x + 0.6, -34, -20.6, 0, 4.4, wall)
		s.box(x, x + 0.6, -40, -34, 3.4, 4.4, wall)
	for part: Array in [[x0, mid - 7.0], [mid + 7.0, x1]]:
		s.box(part[0], part[1], -20.6, -20, 0, 0.6, trim)
		s.box(part[0], part[1], -20.6, -20, 3.5, 4.4, wall)
		var x: float = part[0]
		while x <= part[1] - 0.3:
			s.box(x, x + 0.3, -20.6, -20, 0.6, 3.5, trim)
			x += 4.1
	s.box(mid - 7, mid + 7, -20.6, -20, 3.6, 4.4, wall)
	s.box(x0, x1, -84, -20, 4.4, 5.0, trim)
	s.trim(x0 - 0.1, x1 + 0.1, -20.05, -19.9, 4.5, 4.75, neon)
	# The portico.
	s.box(mid - 9, mid + 9, -20, -14.5, 4.1, 4.45, trim)
	for d in [-1, 1]:
		s.box(mid + d * 8.4 - 0.3, mid + d * 8.4 + 0.3, -15.6, -15.0, 0, 4.1, trim)
		n.palm(s, kit, Vector3(mid + d * 13.0, 0, -16.5), i + d + 1, 0.9)
	s.trim(mid - 9, mid + 9, -14.55, -14.45, 4.1, 4.45, neon)
	say(s, "HOTEL " + name, Vector3(mid, 3.95, -14.4), 0.0, 0.9, Color("fff6d8"))
	# Lobby: a red walk in, the desk, lounge sets and a dining side.
	s.trim(mid - 3, mid + 3, -60, -20, 0.02, 0.04, s.m(Color("a02c4e"), 0.0, 0.9))
	s.trim(x0 + 0.6, x1 - 0.6, -83.4, -20.6, 0.008, 0.016, D.tex(s, "res://art/tex/walk.jpg", Color("e8d2c4"), 3.0))
	s.box(mid - 6, mid + 6, -72, -70.6, 0, 1.1, D.brick(s, tint))
	s.trim(mid - 6.2, mid + 6.2, -72.2, -70.4, 1.1, 1.18, trim)
	for k in 7:
		kit.prop("bookcaseOpen", Vector3(mid - 3.0 + k * 1.0, 0, -82.6), 0.0)
	N().board(s, i % 6, Vector3(mid - 12, 2.4, -83.3), 0.0, 6.0)
	N().board(s, (i + 2) % 6, Vector3(mid + 12, 2.4, -83.3), 0.0, 6.0)
	person(s, crowd, rng, "work", Vector3(mid - 2, 0, -74), 0.0)
	for dx in [-7.0, 7.0]:
		for z in [-66.0, -56.0, -44.0, -32.0]:
			s.box(mid + dx - 0.35, mid + dx + 0.35, z - 0.35, z + 0.35, 0, 4.4, trim)
			s.trim(mid + dx - 0.42, mid + dx + 0.42, z - 0.42, z + 0.42, 3.5, 3.7, neon)
	for k in 12:
		var a := TAU * k / 12.0
		B.add_detail(s.root, "Chandelier", Vector3(mid + sin(a) * 2.6, 3.7, -46.0 + cos(a) * 2.6), Vector3(0.22, 0.7 + (k % 3) * 0.2, 0.22), n.glow(s, Color("ffd9a0"), 2.4))
	for side in [-1.0, 1.0]:
		var sx: float = mid + side * 14.0
		for z in [-62.0, -50.0]:
			s.trim(sx - 3.4, sx + 3.4, z - 3.0, z + 3.0, 0.03, 0.045, s.m(tint.darkened(0.45), 0.0, 0.95))
			kit.prop("loungeSofa", Vector3(sx, 0, z - 2.2), 0.0, 1.3)
			kit.prop("loungeChair", Vector3(sx - 2.4, 0, z), PI / 2, 1.3)
			kit.prop("tableCoffee", Vector3(sx, 0, z), 0.0, 1.2)
			kit.food("cup-coffee", Vector3(sx + 0.2, 0.5, z), 0.0, 0.5)
			kit.solid(Vector3(sx, 0.45, z - 2.2), Vector3(3.0, 0.9, 1.0))
			kit.prop("pottedPlant", Vector3(sx + side * 4.0, 0, z), 0.0, 1.6)
		for k in 3:
			var z := -38.0 + k * 5.5
			kit.prop("tableRound", Vector3(sx, 0, z), 0.0)
			for d in [-1.0, 1.0]:
				kit.prop("chair", Vector3(sx + d * 1.15, 0, z), d * -PI / 2)
			kit.food("bowl-broth" if k % 2 else "cup-coffee", Vector3(sx, 0.75, z), 0.0, 0.45)
			kit.solid(Vector3(sx, 0.4, z), Vector3(1.1, 0.8, 1.1))
		person(s, crowd, rng, "idle", Vector3(sx + side * 2.0, 0, -44), rng.randf() * TAU)
	for z in [-66.0, -34.0]:
		s.trim(x0 + 4, x1 - 4, z - 0.15, z + 0.15, 4.32, 4.4, n.glow(s, Color("ffe3b0"), 2.0))
		B.add_arena_fill(s.root, Vector3(mid, 3.4, z), Color(1.0, 0.8, 0.62), 15.0)
	# Terrace: a pool, loungers, umbrellas, a glass rail along the front.
	var water: StandardMaterial3D = s.m(Color("2fc4d6"), 0.2, 0.06, 0.45)
	s.trim(mid - 11, mid + 11, -48, -34, 5.01, 5.06, water)
	for edge: Array in [[mid - 11.6, mid + 11.6, -48.6, -48.0], [mid - 11.6, mid + 11.6, -34.0, -33.4], [mid - 11.6, mid - 11.0, -48.0, -34.0], [mid + 11.0, mid + 11.6, -48.0, -34.0]]:
		s.trim(edge[0], edge[1], edge[2], edge[3], 5.0, 5.14, trim)
	for k in 5:
		var x := mid - 12.0 + k * 6.0
		s.trim(x - 0.45, x + 0.45, -30.5, -28.0, 5.25, 5.45, n.stucco(s, Color("ffffff")))
		s.trim(x - 0.45, x + 0.45, -31.0, -30.5, 5.3, 6.0, n.stucco(s, Color("ffffff")))
		if k % 2 == 0:
			B.add_detail_cylinder(s.root, "Stem", Vector3(x + 1.4, 6.2, -29.2), 0.05, 0.05, 2.4, D.iron(s))
			B.add_detail_cylinder(s.root, "Shade", Vector3(x + 1.4, 7.5, -29.2), 0.05, 1.9, 0.6, neon)
	var glass: StandardMaterial3D = s.m(Color("8fe0ea"), 0.5, 0.1, 0.25)
	s.box(x0, x1, -20.3, -20.1, 5.0, 5.9, glass)
	for x in [x0 + 3.0, x1 - 3.0]:
		n.palm(s, kit, Vector3(x, 5, -24), i + int(x), 0.55)
	person(s, crowd, rng, "idle", Vector3(mid + 15, 5, -40), -PI / 2)
	person(s, crowd, rng, "walk", Vector3(mid - 16, 5, -27), 0.0, {"b": Vector3(mid + 16, 5, -27), "speed": 0.8})
	# Foot routes: in at the front and up the lobby.
	N().path(s, [Vector3(mid, 0.2, 0), Vector3(mid, 0.2, -37), Vector3(mid, 0.2, -66)])

# Stairs up to the terraces, bridges between them, and the garage and quarantine at either end.
static func _roof_route(s, crowd, rng: RandomNumberGenerator) -> void:
	var n := N()
	var deck: StandardMaterial3D = n.planks(s)
	var iron: StandardMaterial3D = D.iron(s)
	var steps: StandardMaterial3D = D.concrete(s, Color("b7a9a2"))
	for span: Array in [[-133.0, -115.0], [-67.0, -60.0], [-12.0, 12.0], [60.0, 67.0], [115.0, 135.0]]:
		s.box(span[0], span[1], -45, -39, 4.6, 5.0, deck)
		for z in [-44.9, -39.1]:
			D.rail(s, Vector3(span[0], 6.0, z), Vector3(span[1], 6.0, z), iron, int((span[1] - span[0]) / 4) + 1, 5.0, 5.0)
	# A stair at the outer end of each pair, down to the side street.
	for x: float in [-117.5, -9.5, 9.5, 117.5]:
		s.flight("Terrace stairs", Vector3(x, 0, -17), Vector3(x, 5, -31), 2.6, steps)
		s.box(x - 1.6, x + 1.6, -37, -31, 4.6, 5.0, steps)
	for x: float in [-117.5, -9.5, 9.5, 117.5]:
		n.path(s, [Vector3(x, 0.2, 0), Vector3(x, 0.2, -13), Vector3(x, 5.2, -33), Vector3(x, 5.2, -42)])
	n.path(s, [Vector3(-117.5, 5.2, -42), Vector3(-91, 5.2, -42), Vector3(-63, 5.2, -42), Vector3(-36, 5.2, -28), Vector3(-9.5, 5.2, -42), Vector3(9.5, 5.2, -42), Vector3(36, 5.2, -28), Vector3(63, 5.2, -42), Vector3(91, 5.2, -42), Vector3(117.5, 5.2, -42), Vector3(140, 5.2, -42)])
	s.pickups.append({"kind": "rail", "pos": Vector3(-36, 5.8, -26), "fixed": true})
	s.pickups.append({"kind": "health", "pos": Vector3(36, 5.8, -26), "fixed": true})
	s.spots.append_array([Vector3(-91, 5.8, -26), Vector3(91, 5.8, -26), Vector3(-36, 0.8, -66), Vector3(36, 0.8, -66), Vector3(0, 5.8, -42)])

# ---------------------------------------------------------------- the multistorey
static func garage(s, kit, crowd) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 64
	var n := N()
	var deck: StandardMaterial3D = D.concrete(s, Color("b4aaa6"))
	var post: StandardMaterial3D = n.stucco(s, Color("cfa8c8"))
	var paint: StandardMaterial3D = s.m(Color("eee8da"), 0.0, 0.7, 0.15)
	D.Skate.slab(s, [135.0, 213.0, -88.0, -14.0], [[160.0, 180.0, -24.0, -14.0]], 4.5, 5.0, deck)
	D.Skate.slab(s, [135.0, 213.0, -88.0, -14.0], [[160.0, 180.0, -88.0, -78.0]], 9.5, 10.0, deck)
	s.ramp_x("Garage 1", Vector3(160, 0, -19), Vector3(180, 5, -19), 9.0, deck)
	s.ramp_x("Garage 2", Vector3(180, 5, -83), Vector3(160, 10, -83), 9.0, deck)
	for level in 3:
		var y := level * 5.0
		for x in [135.6, 147.0, 158.0, 188.0, 200.0, 212.4]:
			for z in [-87.4, -68.0, -34.0, -14.6]:
				if level < 2:
					s.box(x - 0.4, x + 0.4, z - 0.4, z + 0.4, y, y + 4.5, post)
		if level > 0:
			var neon: StandardMaterial3D = n.glow(s, Color("4ff0dd") if level == 1 else Color("ff5fa8"), 1.6)
			for run: Array in [[135.0, 213.0, -88.0, -87.6], [135.0, 213.0, -14.4, -14.0]]:
				s.box(run[0], run[1], run[2], run[3], y, y + 1.0, post)
				s.trim(run[0], run[1], run[2] - 0.05, run[3] + 0.05, y - 0.45, y - 0.15, neon)
			# Side parapets, open for the bridge and the roof jumps.
			var west: Array = [[-88.0, -45.0], [-39.0, -14.0]] if level == 1 else [[-88.0, -47.0], [-37.0, -14.0]]
			var east: Array = [[-88.0, -14.0]] if level == 1 else [[-88.0, -63.0], [-53.0, -14.0]]
			for part: Array in west:
				s.box(135.0, 135.4, part[0], part[1], y, y + 1.0, post)
			for part: Array in east:
				s.box(212.6, 213.0, part[0], part[1], y, y + 1.0, post)
		for x in range(140, 212, 6):
			if x > 154 and x < 186:
				continue
			for z in [-74.0, -26.0]:
				s.trim(x, x + 0.14, z - 5, z + 5, y + 0.02, y + 0.035, paint)
		if level < 2:
			for x in [147.0, 170.0, 195.0]:
				s.trim(x - 1.5, x + 1.5, -51.2, -50.8, y + 4.4, y + 4.48, n.glow(s, Color("ffd9a0"), 2.0))
			say(s, "LEVEL %d" % level, Vector3(135.5, y + 2.8, -60), PI / 2, 0.8, Color("fff6d8"))
	for i in 13:
		var level := i % 3
		var x := 141.0 + (i * 6) % 18 if i % 2 else 189.0 + (i * 6) % 24
		Streets.vehicle(s, ["Car_1_R", "Van_1", "Pick_Up_1"][i % 3], Vector3(x, level * 5.0, -74.0 if i % 3 else -26.0), 0.0 if i % 4 else PI)
	for spec: Array in [[141.0, -20.0], [147.0, -20.0], [196.0, -20.0], [202.0, -76.0], [208.0, -26.0]]:
		Streets.vehicle(s, "Car_1_R", Vector3(spec[0], 10, spec[1]), 0.0)
	for x in [137.0, 174.0, 211.0]:
		for z in [-16.0, -86.0]:
			s.box(x - 0.1, x + 0.1, z - 0.1, z + 0.1, 10, 14.5, D.iron(s))
			B.add_detail(s.root, "Lamp", Vector3(x, 14.6, z), Vector3(0.7, 0.25, 0.7), n.glow(s, Color("ffd9a0"), 2.4))
	# The roof jumps: west onto the Solaris terrace, east out over the ring road.
	var launch: StandardMaterial3D = D.corrugated(s, Color("e2794a"))
	s.ramp_x("Roof jump west", Vector3(147, 10, -42), Vector3(136, 12, -42), 8.0, launch)
	s.ramp_x("Roof jump east", Vector3(200, 10, -58), Vector3(212, 12, -58), 8.0, launch)
	s.box(196, 197, -88, -87, 10, 14, post)
	s.box(150, 151, -88, -87, 10, 14, post)
	s.trim(148, 199, -87.8, -87.2, 13, 16.6, s.m(Color("2b1f4a")))
	say(s, "SKY PARK  -  LONG VIEW", Vector3(173, 14.8, -87.1), 0.0, 2.0, Color("ff7ab0"))
	N().board(s, 5, Vector3(174, 3.0, -13.9), 0.0, 9.0)
	N().board(s, 1, Vector3(146, 2.6, -13.9), 0.0, 8.0)
	N().board(s, 0, Vector3(200, 2.6, -13.9), 0.0, 8.0)
	person(s, crowd, rng, "idle", Vector3(190, 10, -30), 0.5)
	person(s, crowd, rng, "idle", Vector3(192, 10, -31), -1.4)
	person(s, crowd, rng, "work", Vector3(146, 0, -54), 1.2)
	n.path(s, [Vector3(125, 0.2, -19), Vector3(159, 0.2, -19), Vector3(181, 5.2, -19), Vector3(190, 5.2, -50), Vector3(190, 5.2, -83), Vector3(181, 5.2, -83), Vector3(159, 10.2, -83), Vector3(150, 10.2, -60), Vector3(150, 10.2, -30)], true)
	n.path(s, [Vector3(125, 0.2, -52), Vector3(170, 0.2, -52), Vector3(218, 0.2, -52), Vector3(230, 0.2, -52)], true)
	n.path(s, [Vector3(140, 5.2, -42), Vector3(160, 5.2, -50), Vector3(190, 5.2, -50)])
	s.pickups.append({"kind": "sniper", "pos": Vector3(196, 10.8, -40), "fixed": true})
	s.spots.append_array([Vector3(148, 0.8, -40), Vector3(196, 5.8, -66), Vector3(144, 10.8, -70), Vector3(204, 0.8, -76)])

# ---------------------------------------------------------------- the quarantine
static func quarantine(s, kit, crowd) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 707
	var n := N()
	var fence: StandardMaterial3D = D.iron(s, Color("5b6168"))
	var sheet: StandardMaterial3D = D.corrugated(s, Color("8c6a52"))
	var grey: StandardMaterial3D = D.concrete(s, Color("7f857e"))
	var tarp: StandardMaterial3D = s.m(Color("9a9678"), 0.0, 0.95)
	var sick: StandardMaterial3D = n.glow(s, Color("b8ef48"), 1.8)
	var amber: StandardMaterial3D = n.glow(s, Color("ff993c"), 1.8)
	s.trim(-218, -133, -92, -10, 0.008, 0.018, D.concrete(s, Color("5f625c")))
	# A broken wire fence with barriers in the gaps.
	for x in range(-214, -134, 4):
		if x > -180 and x < -164:
			continue
		for z in [-90.0, -12.0]:
			s.box(x, x + 0.12, z - 0.06, z + 0.06, 0, 3.0, fence)
			if x % 20 != 0:
				for y in [0.9, 1.9, 2.8]:
					s.trim(x, x + 4, z - 0.02, z + 0.02, y, y + 0.05, fence)
	for x in [-180.0, -164.0]:
		for z in [-91.0, -13.0]:
			s.box(x - 1.6, x + 1.6, z - 0.3, z + 0.3, 0, 0.9, s.m(Color("e8c33a"), 0.0, 0.7, 0.2))
	# The gate.
	for x in [-181.0, -163.0]:
		s.box(x - 0.5, x + 0.5, -11.8, -10.8, 0, 7, grey)
	s.trim(-181, -163, -11.6, -11.0, 5.4, 7.0, s.m(Color("23251f")))
	say(s, "QUARANTINE  -  NO ENTRY", Vector3(-172, 6.2, -10.9), 0.0, 1.0, Color("ffc45a"))
	# The clinic: two floors, gutted below, with cots and lamps that stutter.
	var x0 := -212.0
	var x1 := -184.0
	s.box(x0, x1, -86, -85.4, 0, 4.4, grey)
	s.box(x0, x0 + 0.6, -85.4, -50, 0, 4.4, grey)
	s.box(x1 - 0.6, x1, -85.4, -68, 0, 4.4, grey)
	s.box(x1 - 0.6, x1, -60, -50, 0, 4.4, grey)
	for part: Array in [[x0, -202.0], [-194.0, x1]]:
		s.box(part[0], part[1], -50.6, -50, 0, 4.4, grey)
	s.box(x0, x1, -86, -50, 4.4, 5.0, grey)
	s.box(x0 + 1, x1 - 1, -84, -56, 5.0, 11.0, D.concrete(s, Color("6d726c")))
	faces(s, rng, x0 + 1, x1 - 1, -84, -56, 5.0, 2, D.concrete(s, Color("55584f")))
	say(s, "COASTAL CLINIC", Vector3(-198, 4.7, -49.9), 0.0, 1.1, Color("ff6a50"))
	for k in 5:
		for d in [-1.0, 1.0]:
			var at := Vector3(-198.0 + d * 8.0, 0, -80.0 + k * 6.0)
			kit.prop("bedSingle", at, -d * PI / 2, 1.0)
			kit.solid(at + Vector3.UP * 0.3, Vector3(2.2, 0.6, 1.1))
			s.trim(at.x - 1.4, at.x + 1.4, at.z + 2.2, at.z + 2.3, 0, 2.2, tarp)
	for z in [-76.0, -62.0]:
		s.trim(-199, -197, z - 0.2, z + 0.2, 4.3, 4.4, sick)
		B.add_arena_fill(s.root, Vector3(-198, 3.4, z), Color(0.65, 1.0, 0.5), 13.0)
	# Tents, containers, ambulances, floodlights.
	for k in 4:
		var x := -172.0 + (k % 2) * 16.0
		var z := -74.0 + (k / 2) * 26.0
		for d in [-1.0, 1.0]:
			B.add_detail(s.root, "Canvas", Vector3(x + d * 2.0, 2.3, z), Vector3(4.6, 0.12, 9), tarp, Vector3(0, 0, -d * 0.55))
			for zz in [z - 4.4, z + 4.4]:
				s.box(x + d * 3.7 - 0.1, x + d * 3.7 + 0.1, zz - 0.1, zz + 0.1, 0, 1.4, fence)
		kit.prop("table", Vector3(x, 0, z), 0.0, 1.2)
		say(s, "TRIAGE %d" % (k + 1), Vector3(x, 3.9, z + 4.6), 0.0, 0.6, Color("ffc45a"))
	for c: Array in [[-206.0, -40.0, 0.0], [-206.0, -30.0, 0.0], [-190.0, -36.0, 0.25], [-152.0, -84.0, 0.0]]:
		var body := B.add_box(s.root, "Container", Vector3(c[0], 1.5, c[1]), Vector3(10, 3, 4), sheet)
		body.rotation.y = c[2]
		B.add_detail(s.root, "Stripe", Vector3(c[0], 2.5, c[1]), Vector3(10.1, 0.3, 4.1), amber, Vector3(0, c[2], 0))
	for at in [Vector3(-146, 0, -40), Vector3(-176, 0, -30), Vector3(-158, 0, -20)]:
		Streets.vehicle(s, "Van_1", at, rng.randf() * TAU)
	for k in 16:
		kit.food("barrel", Vector3(-214.0 + (k % 4) * 1.1, 0, -22.0 - (k / 4) * 1.1), 0.0, 1.3)
	kit.solid(Vector3(-212.3, 0.6, -23.6), Vector3(4.4, 1.2, 4.4))
	for spot: Vector2 in [Vector2(-214, -88), Vector2(-136, -88), Vector2(-136, -14)]:
		Places.floodlight(s, spot.x, spot.y, Vector3(-175, 0, -52))
	for text: Array in [["EVACUATE VIA PIER 3", -175.0], ["DO NOT ENTER THE WATER", -150.0]]:
		s.trim(text[1] - 5, text[1] + 5, -89.9, -89.8, 1.2, 3.0, s.m(Color("23251f")))
		say(s, text[0], Vector3(text[1], 2.1, -89.7), 0.0, 0.62, Color("ffc45a"))
	# The catwalk in from the hotels, with its stair down.
	var deck: StandardMaterial3D = sheet
	s.box(-156, -133, -45, -39, 4.6, 5.0, deck)
	D.rail(s, Vector3(-156, 6.0, -44.9), Vector3(-133, 6.0, -44.9), fence, 6, 5.0, 5.0)
	D.rail(s, Vector3(-151.8, 6.0, -39.1), Vector3(-133, 6.0, -39.1), fence, 5, 5.0, 5.0)
	s.flight("Catwalk stairs", Vector3(-154, 0, -24), Vector3(-154, 5, -39), 3.0, grey)
	for x in [-150.0, -138.0]:
		s.box(x - 0.2, x + 0.2, -44.5, -44.1, 0, 4.6, fence)
	person(s, crowd, rng, "work", Vector3(-170, 0, -48), 2.0)
	person(s, crowd, rng, "idle", Vector3(-200, 0, -56), 0.3)
	person(s, crowd, rng, "walk", Vector3(-150, 0, -16), 0.0, {"b": Vector3(-200, 0, -16), "speed": 0.6})
	n.path(s, [Vector3(-125, 0.2, -52), Vector3(-160, 0.2, -52), Vector3(-181, 0.2, -64), Vector3(-198, 0.2, -64), Vector3(-198, 0.2, -80)])
	n.path(s, [Vector3(-172, 0.2, 0), Vector3(-172, 0.2, -30), Vector3(-160, 0.2, -52)])
	n.path(s, [Vector3(-154, 0.2, -20), Vector3(-154, 5.2, -41), Vector3(-134, 5.2, -42), Vector3(-117.5, 5.2, -42)])
	s.pickups.append({"kind": "launcher", "pos": Vector3(-198, 0.8, -70), "fixed": true})
	s.spots.append_array([Vector3(-172, 0.8, -60), Vector3(-148, 0.8, -70), Vector3(-205, 0.8, -46)])

# ---------------------------------------------------------------- the night club
static func club(s, kit, crowd) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 245
	var n := N()
	var wall: StandardMaterial3D = n.stucco(s, Color("5a3b86"))
	var black: StandardMaterial3D = s.m(Color("1b1826"), 0.2, 0.7)
	var steel: StandardMaterial3D = D.iron(s, Color("6a7280"))
	var pink: StandardMaterial3D = n.glow(s, Color("ff4fa0"), 2.4)
	var cyan: StandardMaterial3D = n.glow(s, Color("55e6ff"), 2.4)
	s.trim(-213, -135, 14, 88, 0.01, 0.035, s.m(Color("2a2438"), 0.4, 0.35))
	B.add_wall(s.root, "ClubW", "x", -213.0, -212.2, 14.0, 88.0, 0.0, 11.0, [{"lo": 44.0, "hi": 58.0, "top": 4.6}], wall)
	B.add_wall(s.root, "ClubE", "x", -135.8, -135.0, 14.0, 88.0, 0.0, 11.0, [{"lo": 44.0, "hi": 58.0, "top": 4.6}], wall)
	B.add_wall(s.root, "ClubN", "z", 14.0, 14.8, -212.2, -135.8, 0.0, 11.0, [], wall)
	B.add_wall(s.root, "ClubS", "z", 87.2, 88.0, -212.2, -135.8, 0.0, 11.0, [{"lo": -184.0, "hi": -164.0, "top": 5.0}], wall)
	D.Skate.slab(s, [-213.0, -135.0, 14.0, 88.0], [], 11.0, 11.6, black)
	# The front: a marquee, neon ribs and a queue rope.
	s.box(-187, -161, 88, 92, 5.2, 5.8, black)
	s.trim(-187, -161, 92, 92.1, 5.2, 5.8, pink)
	say(s, "CLUB UNDERTOW", Vector3(-174, 8.6, 88.15), 0.0, 3.0, Color("ff7ad0"))
	say(s, "UNTIL THE TIDE TURNS", Vector3(-174, 5.5, 92.2), 0.0, 0.7, Color("8affea"))
	for x in range(-210, -135, 5):
		if x > -188 and x < -160:
			continue
		s.trim(x, x + 0.3, 88.0, 88.3, 0, 11, pink if (x / 5) % 2 else cyan)
	for x in [-186.0, -162.0]:
		n.board(s, 2, Vector3(x + (-12 if x < -174 else 12), 3.4, 88.1), 0.0, 9.0)
		for k in 4:
			s.box(x - 0.1, x + 0.1, 89.5 + k * 0.9 - 0.1, 89.5 + k * 0.9 + 0.1, 0, 1.0, steel)
	person(s, crowd, rng, "work", Vector3(-163, 0, 90), 0.0)
	for k in 3:
		person(s, crowd, rng, "idle", Vector3(-186.0 - k * 1.3, 0, 91), PI / 2)
	# DJ booth on a stage at the north end, speaker walls either side.
	s.box(-190, -158, 14.8, 26, 0, 1.2, black)
	s.trim(-190, -158, 25.9, 26.05, 1.0, 1.2, cyan)
	s.box(-178, -170, 21, 23, 1.2, 2.3, black)
	s.trim(-178, -170, 23.0, 23.1, 1.6, 2.0, pink)
	person(s, crowd, rng, "work", Vector3(-174, 1.2, 19.5), 0.0)
	s.flight("DJ steps", Vector3(-192.6, 0, 30), Vector3(-191, 1.2, 25), 2.4, black)
	s.box(-192.2, -190, 20, 25, 0, 1.2, black)
	for x in [-186.0, -162.0]:
		for level in 3:
			s.box(x - 1.6, x + 1.6, 15, 17.2, 1.2 + level * 1.7, 2.8 + level * 1.7, black)
			for d in [-0.7, 0.7]:
				B.add_detail_cylinder(s.root, "Cone", Vector3(x + d, 2.0 + level * 1.7, 17.25), 0.55, 0.55, 0.08, steel, Vector3(PI / 2, 0, 0))
	n.board(s, 2, Vector3(-174, 6.6, 14.9), 0.0, 15.0)
	# Bars down the east side, a VIP balcony down the west.
	s.box(-142, -140.6, 62, 82, 0, 1.15, D.brick(s, Color("8c5f90")))
	s.trim(-142.2, -140.4, 61.8, 82.2, 1.15, 1.22, cyan)
	for k in 17:
		kit.food(["soda-bottle", "bottle-ketchup", "soda-can"][k % 3], Vector3(-141.2, 1.22, 63.0 + k * 1.1), 0.0, 0.55)
		if k % 2 == 0:
			kit.prop("stoolBar", Vector3(-143.6, 0, 63.0 + k * 1.1), 0.0, 0.8)
		kit.prop("bookcaseOpen", Vector3(-136.6, 0, 63.0 + k * 1.1), -PI / 2)
	person(s, crowd, rng, "work", Vector3(-138.6, 0, 70), -PI / 2)
	s.box(-212.2, -200, 14.8, 72, 4.6, 5.0, black)
	s.trim(-200.1, -199.9, 14.8, 72, 4.6, 4.8, pink)
	for z in [20.0, 34.0, 62.0]:
		s.box(-200.4, -200, z - 0.2, z + 0.2, 0, 4.6, steel)
	D.rail(s, Vector3(-200.2, 6.0, 14.8), Vector3(-200.2, 6.0, 72), steel, 16, 5.0, 5.0)
	s.flight("Balcony stairs", Vector3(-206, 0, 85), Vector3(-206, 5, 72), 4.0, black)
	say(s, "V I P", Vector3(-212.1, 8, 40), PI / 2, 2.0, Color("ffd36b"))
	for z in [22.0, 36.0, 50.0, 64.0]:
		kit.prop("loungeSofa", Vector3(-209.5, 5, z), PI / 2, 1.3)
		kit.prop("tableCoffee", Vector3(-207.2, 5, z), 0.0)
		kit.solid(Vector3(-209.5, 5.45, z), Vector3(1.0, 0.9, 3.0))
		person(s, crowd, rng, "idle", Vector3(-204, 5, z + 2), PI / 2)
	# Ground sofas, the dance crowd, trusses overhead.
	for k in 3:
		kit.prop("loungeSofa", Vector3(-150.0, 0, 20.0 + k * 9.0), -PI / 2, 1.3)
		kit.solid(Vector3(-150, 0.45, 20.0 + k * 9.0), Vector3(1.0, 0.9, 3.0))
	for i in 16:
		person(s, crowd, rng, "dance", Vector3(-188.0 + (i % 4) * 7.0 + rng.randf(), 0, 36.0 + (i / 4) * 8.0 + rng.randf()), PI + rng.randf_range(-0.6, 0.6))
	for z in [30.0, 50.0, 70.0]:
		s.trim(-212, -136, z - 0.15, z + 0.15, 9.4, 9.7, steel)
		for x in range(-204, -138, 9):
			s.trim(x - 0.35, x + 0.35, z - 0.35, z + 0.35, 8.9, 9.4, black)
			s.trim(x - 0.25, x + 0.25, z - 0.25, z + 0.25, 8.84, 8.9, pink if (x / 9) % 2 else cyan)
	for z in [30.0, 62.0]:
		B.add_arena_fill(s.root, Vector3(-174, 6.5, z), Color(1.0, 0.45, 0.8) if z < 40 else Color(0.4, 0.75, 1.0), 26.0)
	n.path(s, [Vector3(-125, 0.2, 51), Vector3(-148, 0.2, 51), Vector3(-174, 0.2, 51), Vector3(-200, 0.2, 51), Vector3(-224, 0.2, 51)])
	n.path(s, [Vector3(-174, 0.2, 51), Vector3(-174, 0.2, 80), Vector3(-174, 0.2, 104)])
	n.path(s, [Vector3(-200, 0.2, 51), Vector3(-206, 0.2, 86), Vector3(-206, 5.2, 70), Vector3(-204, 5.2, 30)])
	s.pickups.append({"kind": "shotgun", "pos": Vector3(-174, 0.8, 44), "fixed": true})
	s.pickups.append({"kind": "health", "pos": Vector3(-206, 5.8, 18), "fixed": true})
	s.spots.append_array([Vector3(-174, 2.0, 24), Vector3(-146, 0.8, 74), Vector3(-204, 5.8, 56)])

# ---------------------------------------------------------------- the restaurant lane
const SHOPS := [["diner", "PALM DINER"], ["ice", "GELATO GALAXY"], ["surf", "REEF SURF"], ["bar", "TIKI ELECTRIC"], ["arcade", "STARFISH ARCADE"], ["clothes", "SWIM SOCIAL"],
	["diner", "THE CRAB SHACK"], ["records", "VINYL TIDE"], ["corner", "BEACH MART"], ["bar", "BLUE HOUR"], ["ice", "COCO COLD"], ["surf", "WAVE SUPPLY"]]

static func lane(s, kit, crowd) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3302
	var n := N()
	var tints := ["f4a6b0", "7fd6cc", "ffc27a", "c3a6e8", "8fc0f0", "f28f7c"]
	var width := 17.8
	for i in 12:
		var north := i < 6
		var x0 := -117.0 + (i % 6) * width
		_shop(s, kit, crowd, rng, i, x0 + 0.1, x0 + width - 0.1, 14.0 if north else 66.0, 36.0 if north else 88.0, Color(tints[(i + i / 6) % 6]), north)
	# The lane between them: tables, parasols, strings of bulbs, palms down the middle.
	s.trim(-117, -10, 36, 66, 0.01, 0.03, D.tex(s, "res://art/tex/walk.jpg", Color("f0c0a8"), 4.0))
	var wire: StandardMaterial3D = D.iron(s)
	for k in 27:
		var x := -115.0 + k * 4.0
		s.trim(x, x + 1.2, 37.0, 65.0, 0.03, 0.038, n.stucco(s, Color("7fd6cc") if k % 2 else Color("fff1e4")))
	for z in [38.0, 63.4]:
		s.trim(-117, -10, z, z + 0.6, 0.038, 0.046, n.stucco(s, Color("c3567a")))
	for k in 8:
		var x := -110.0 + k * 13.4
		n.palm(s, kit, Vector3(x, 0, 54.5 if k % 2 else 47.5 + 6.0), k, 0.8)
		for d in [-1.0, 1.0]:
			if k >= 5:
				continue
			var at := Vector3(-99.2 + k * 17.8, 0, 51.0 + d * 8.0)
			kit.prop("tableRound", at, 0.0)
			for e in [-1.0, 1.0]:
				kit.prop("chair", at + Vector3(e * 1.15, 0, 0), e * -PI / 2)
			kit.food(["cup-coffee", "bowl-broth", "soda-can", "orange"][(k + int(d)) & 3], at + Vector3.UP * 0.75, 0.0, 0.45)
			kit.solid(at + Vector3.UP * 0.4, Vector3(1.1, 0.8, 1.1))
			B.add_detail_cylinder(s.root, "Stem", at + Vector3.UP * 1.6, 0.04, 0.04, 2.0, wire)
			B.add_detail_cylinder(s.root, "Shade", at + Vector3.UP * 2.7, 0.05, 1.6, 0.5, n.stucco(s, Color(tints[k % 6])))
			if (k + int(d)) % 3 == 0:
				crowd.sit(Places.face(rng, k % 2 == 0, false), at + Vector3(1.15, 0.55, 0), PI / 2, true)
		for j in 14:
			var t := j / 13.0
			B.add_detail(s.root, "Bulb", Vector3(x + 3.0, 5.0 - sin(t * PI) * 0.8, 36.0 + t * 30.0), Vector3(0.1, 0.13, 0.1), n.glow(s, Color("ffd9a0"), 2.6))
		B.add_detail(s.root, "Wire", Vector3(x + 3.0, 4.7, 51), Vector3(0.03, 0.03, 30), wire)
	for walk in [[Vector3(-112, 0, 44), Vector3(-16, 0, 44)], [Vector3(-16, 0, 58), Vector3(-112, 0, 58)]]:
		for k in 2:
			person(s, crowd, rng, "walk", walk[0].lerp(walk[1], k * 0.45), 0.0, {"b": walk[1], "speed": rng.randf_range(0.7, 1.1)})
	for k in 3:
		B.add_arena_fill(s.root, Vector3(-96.0 + k * 34.0, 4.5, 51), Color(1.0, 0.75, 0.55), 20.0)
	n.path(s, [-125.0, -108.1, -90.3, -72.5, -54.7, -36.9, -19.1, 0.0].map(func(x): return Vector3(x, 0.2, 47)))
	s.pickups.append({"kind": "health", "pos": Vector3(-64, 0.8, 57), "fixed": true})
	s.spots.append_array([Vector3(-104, 0.8, 58), Vector3(-30, 0.8, 58), Vector3(-64, 0.8, 24), Vector3(-30, 0.8, 78)])

# One unit: doors front and back, a roof you can stand on, a sign, and its own trade inside.
static func _shop(s, kit, crowd, rng: RandomNumberGenerator, i: int, x0: float, x1: float, z0: float, z1: float, tint: Color, north: bool) -> void:
	var n := N()
	var wall: StandardMaterial3D = n.stucco(s, tint)
	var trim: StandardMaterial3D = n.stucco(s, Color("fff1e4"))
	var kind: String = SHOPS[i][0]
	var mid := (x0 + x1) * 0.5
	var front := z1 if north else z0
	var back := z0 if north else z1
	var into := -1.0 if north else 1.0
	var neon: StandardMaterial3D = n.glow(s, [Color("ff5fa8"), Color("4ff0dd"), Color("ffb648")][i % 3], 2.2)
	for x in [x0, x1 - 0.3]:
		s.box(x, x + 0.3, z0, z1, 0, 4.4, wall)
	for f: Array in [[front, into, 3.0], [back, -into, 1.4]]:
		var z: float = f[0]
		var door: float = f[2]
		var lo := minf(z, z + f[1] * 0.3)
		for part: Array in [[x0, mid - door], [mid + door, x1]]:
			s.box(part[0], part[1], lo, lo + 0.3, 0, 0.8, wall)
			s.box(part[0], part[1], lo, lo + 0.3, 3.2, 4.4, wall)
			for x in [part[0], (part[0] + part[1]) * 0.5, part[1] - 0.2]:
				s.box(x, x + 0.2, lo, lo + 0.3, 0.8, 3.2, trim)
		s.box(mid - door, mid + door, lo, lo + 0.3, 3.2, 4.4, wall)
	s.box(x0, x1, z0, z1, 4.4, 5.0, trim)
	s.trim(x0 + 0.3, x1 - 0.3, z0 + 0.3, z1 - 0.3, 0.035, 0.05, D.tex(s, "res://art/tex/walk.jpg", Color("e9d3b8"), 2.0))
	# Deco crown, sign and awning on the front; a smaller sign on the back.
	for d: Array in [[front, -into], [back, into]]:
		var z: float = d[0]
		var out: float = d[1]
		s.trim(x0, x1, z - 0.2, z + 0.2, 5.0, 5.7, wall)
		s.trim(mid - 4, mid + 4, z - 0.22, z + 0.22, 5.7, 6.7, wall)
		s.trim(x0, x1, z - 0.24, z + 0.24, 5.7, 5.85, neon)
		say(s, SHOPS[i][1], Vector3(mid, 3.8, z + out * 0.25), 0.0 if out > 0 else PI, 0.85, Color("fff6d8"))
		var awning := B.add_detail(s.root, "Awning", Vector3(mid, 3.15, z + out * 1.0), Vector3(x1 - x0 - 1.0, 0.08, 1.9), n.stucco(s, tint.darkened(0.25)))
		awning.rotation.x = out * 0.2
	for x in [mid - 4.0, mid + 4.0]:
		s.trim(x - 0.1, x + 0.1, z0 + 3, z1 - 3, 4.32, 4.4, n.glow(s, Color("ffe3b0"), 2.0))
	B.add_arena_fill(s.root, Vector3(mid, 3.4, (z0 + z1) * 0.5), Color(1.0, 0.8, 0.6), 9.0)
	var zc := (z0 + z1) * 0.5
	var wall_x0 := x0 + 0.75
	var wall_x1 := x1 - 0.75
	var colours := [Color("ef596f"), Color("42c9bc"), Color("f0b94a"), Color("9463b5"), Color("e7dfcf"), Color("2f6fb5")]
	match kind:
		"diner", "ice", "bar":
			# A counter down the west side with stools, the kitchen or bottles behind it.
			s.box(x0 + 3.2, x0 + 4.0, zc - 6, zc + 6, 0, 1.1, D.brick(s, tint))
			s.trim(x0 + 3.0, x0 + 4.2, zc - 6.2, zc + 6.2, 1.1, 1.18, trim)
			for k in 10:
				var z := zc - 5.4 + k * 1.2
				var item: String = ["kitchenStove", "kitchenCabinet", "kitchenFridge", "kitchenSink"][k % 4]
				kit.prop(item if kind != "bar" else "bookcaseOpen", Vector3(wall_x0, 0, z), PI / 2)
				kit.food("soda-bottle" if kind == "bar" else (["apple", "orange", "loaf", "cup-coffee"][k % 4]), Vector3(x0 + 3.6, 1.18, z), 0.0, 0.5)
				if k % 2 == 0:
					kit.prop("stoolBar", Vector3(x0 + 5.0, 0, z), 0.0, 0.75)
			kit.solid(Vector3(wall_x0, 0.6, zc), Vector3(0.8, 1.2, 11.0))
			for k in 3:
				var at := Vector3(x1 - 4.0, 0, zc - 5.0 + k * 5.0)
				kit.prop("table", at, PI / 2)
				for e in [-1.0, 1.0]:
					kit.prop("chair", at + Vector3(e * 1.2, 0, 0), e * -PI / 2)
				kit.food("bowl-broth", at + Vector3.UP * 0.78, 0.0, 0.45)
				kit.solid(at + Vector3.UP * 0.4, Vector3(0.9, 0.8, 1.4))
			person(s, crowd, rng, "work", Vector3(x0 + 2.0, 0, zc), PI / 2)
		"surf", "clothes":
			for k in 12:
				var z := zc - 7.0 + k * 1.25
				if kind == "surf":
					B.add_detail(s.root, "Surfboard", Vector3(wall_x1 + 0.25, 1.7, z), Vector3(0.12, 2.8, 0.6), s.m(colours[k % 6], 0.2, 0.4, 0.2))
					B.add_detail(s.root, "Fin", Vector3(wall_x1 + 0.17, 0.75, z), Vector3(0.06, 0.4, 0.3), s.m(Color("20202c")))
				else:
					B.add_detail(s.root, "Swimwear", Vector3(x1 - 3.0, 1.45, z), Vector3(0.5, 0.7, 0.1), s.m(colours[k % 6], 0.0, 0.95, 0.1))
			if kind == "clothes":
				s.box(x1 - 3.05, x1 - 2.95, zc - 7.5, zc + 7.5, 1.85, 1.95, D.iron(s))
			for k in 4:
				kit.prop("table", Vector3(x0 + 2.5, 0, zc - 5.0 + k * 3.2), 0.0)
				for j in 4:
					B.add_detail(s.root, "Folded", Vector3(x0 + 2.5 - 0.5 + j * 0.33, 0.85, zc - 5.0 + k * 3.2), Vector3(0.26, 0.16, 0.5), s.m(colours[(j + k) % 6], 0.0, 0.95, 0.1))
			person(s, crowd, rng, "idle", Vector3(mid, 0, zc + 3), PI / 2)
		"arcade":
			for k in 7:
				var z := zc - 7.0 + k * 2.2
				for side: Array in [[wall_x0, 1.0], [wall_x1, -1.0]]:
					var x: float = side[0]
					s.box(x - 0.45, x + 0.45, z - 0.6, z + 0.6, 0, 2.0, s.m(colours[k % 6].darkened(0.3), 0.3, 0.5))
					B.add_detail(s.root, "Screen", Vector3(x + side[1] * 0.47, 1.45, z), Vector3(0.05, 0.7, 0.85), n.glow(s, colours[(k + 2) % 6], 1.8))
			person(s, crowd, rng, "idle", Vector3(wall_x0 + 1.4, 0, zc), -PI / 2)
			person(s, crowd, rng, "idle", Vector3(wall_x1 - 1.4, 0, zc - 4.4), PI / 2)
		_:
			for k in 12:
				var z := zc - 7.0 + k * 1.2
				for side: Array in [[wall_x0, PI / 2], [wall_x1, -PI / 2]]:
					kit.prop("bookcaseOpen", Vector3(side[0], 0, z), side[1])
					for r in 3:
						kit.food(["soda-can", "loaf", "apple"][(k + r) % 3], Vector3(side[0], 0.45 + r * 0.45, z), 0.0, 0.5)
			kit.solid(Vector3(wall_x0, 1.0, zc), Vector3(0.7, 2.0, 14.0))
			kit.solid(Vector3(wall_x1, 1.0, zc), Vector3(0.7, 2.0, 14.0))
			person(s, crowd, rng, "work", Vector3(mid + 3.0, 0, zc), -PI / 2)
	N().board(s, i % 6, Vector3(wall_x0 - 0.38 if i % 2 else wall_x1 + 0.38, 3.4, zc), PI / 2 if i % 2 else -PI / 2, 4.0)
	n.path(s, [Vector3(mid, 0.2, 47), Vector3(mid, 0.2, front + into * 2.0), Vector3(mid, 0.2, back - into * 2.0), Vector3(mid, 0.2, back + into * 4.0)])

# ---------------------------------------------------------------- the aquarium
static func aquarium(s, kit, crowd) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1993
	var n := N()
	var wall: StandardMaterial3D = n.stucco(s, Color("2f6f9a"))
	var frame: StandardMaterial3D = n.stucco(s, Color("e8ecf6"))
	var steel: StandardMaterial3D = D.iron(s, Color("8b95a1"))
	var cyan: StandardMaterial3D = n.glow(s, Color("4ff0dd"), 2.2)
	var sand: StandardMaterial3D = s.m(Color("c9b184"), 0.0, 0.95, 0.15)
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.1, 0.6, 0.85, 0.2)
	glass.roughness = 0.05
	glass.metallic = 0.3
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	s.trim(14, 113, 14, 88, 0.01, 0.035, s.m(Color("15304a"), 0.5, 0.25))
	B.add_wall(s.root, "AquaW", "x", 14.0, 14.8, 14.0, 88.0, 0.0, 12.0, [{"lo": 44.0, "hi": 58.0, "top": 4.6}], wall)
	B.add_wall(s.root, "AquaE", "x", 112.2, 113.0, 14.0, 88.0, 0.0, 12.0, [{"lo": 74.0, "hi": 82.0, "top": 4.0}], wall)
	B.add_wall(s.root, "AquaN", "z", 14.0, 14.8, 14.8, 112.2, 0.0, 12.0, [], wall)
	B.add_wall(s.root, "AquaS", "z", 87.2, 88.0, 14.8, 112.2, 0.0, 12.0, [{"lo": 52.0, "hi": 76.0, "top": 5.4}], wall)
	D.Skate.slab(s, [14.0, 113.0, 14.0, 88.0], [], 12.0, 12.6, frame)
	# The front: a wave of white fins and the name.
	for k in 25:
		var x := 16.0 + k * 4.0
		if x > 50 and x < 78:
			continue
		s.trim(x, x + 0.5, 88.0, 88.9, 0, 9.0 + sin(k * 0.7) * 2.6, frame)
		s.trim(x, x + 0.5, 88.9, 89.0, 9.0 + sin(k * 0.7) * 2.6 - 0.4, 9.0 + sin(k * 0.7) * 2.6, cyan)
	s.box(50, 78, 88, 93, 5.8, 6.5, frame)
	s.trim(50, 78, 93, 93.1, 5.8, 6.5, cyan)
	say(s, "MANTA AQUARIUM", Vector3(64, 9.4, 88.2), 0.0, 2.8, Color("8affea"))
	n.board(s, 1, Vector3(32, 4.0, 89.1), 0.0, 10.0)
	n.board(s, 1, Vector3(96, 4.0, 89.1), 0.0, 10.0)
	# Reception.
	s.box(56, 72, 74, 75.6, 0, 1.15, n.stucco(s, Color("7fd6cc")))
	s.trim(55.8, 72.2, 73.8, 75.8, 1.15, 1.22, frame)
	say(s, "TICKETS", Vector3(64, 0.65, 75.7), 0.0, 0.6, Color("15304a"))
	person(s, crowd, rng, "work", Vector3(60, 0, 72.4), 0.0)
	person(s, crowd, rng, "idle", Vector3(60, 0, 78), PI)
	for x in [24.0, 34.0, 94.0]:
		Places.bench(s, kit, Vector3(x, 0, 80), PI)
		kit.prop("pottedPlant", Vector3(x + 3.0, 0, 84), 0.0, 2.0)
	# The great tank along the north wall, and the two tanks that make the tunnel.
	for tank: Array in [[18.0, 108.0, 16.0, 30.0], [30.0, 86.0, 40.0, 47.0], [30.0, 86.0, 57.0, 64.0]]:
		var x0: float = tank[0]
		var x1: float = tank[1]
		var z0: float = tank[2]
		var z1: float = tank[3]
		s.trim(x0, x1, z0, z1, 0.035, 0.3, sand)
		for edge: Array in [[x0, x1, z0, z0 + 0.15], [x0, x1, z1 - 0.15, z1], [x0, x0 + 0.15, z0, z1], [x1 - 0.15, x1, z0, z1]]:
			B.add_box(s.root, "Glass", Vector3((edge[0] + edge[1]) * 0.5, 3.0, (edge[2] + edge[3]) * 0.5), Vector3(edge[1] - edge[0], 6.0, edge[3] - edge[2]), glass)
		for y in [0.0, 6.0]:
			for z in [z0, z1]:
				s.trim(x0 - 0.2, x1 + 0.2, z - 0.2, z + 0.2, y, y + 0.4, frame)
		var x := x0
		while x <= x1:
			for z in [z0, z1]:
				s.trim(x - 0.12, x + 0.12, z - 0.14, z + 0.14, 0, 6.0, frame)
			x += 7.0
		for k in int((x1 - x0) / 4.0):
			var at := Vector3(x0 + 2.0 + k * 4.0, 0.3, rng.randf_range(z0 + 1.4, z1 - 1.4))
			kit._place("res://art/neon/nature/%s.glb" % ["rock_largeA", "rock_largeB", "grass_large", "plant_bushLarge"][k % 4], at, rng.randf() * TAU, rng.randf_range(1.4, 3.4))
			if k % 3 == 1:
				for j in 4:
					B.add_detail_cylinder(s.root, "Coral", at + Vector3(rng.randf_range(-1, 1), 0.7, rng.randf_range(-0.8, 0.8)), 0.04, 0.2, rng.randf_range(0.8, 1.8), n.glow(s, [Color("ff6f91"), Color("ffb648"), Color("b98cff")][j % 3], 1.1))
		s.trim(x0 + 1, x1 - 1, z0 + 0.3, z0 + 0.6, 5.7, 5.9, cyan)
	# The tunnel: an arched glass roof between the two tanks.
	for k in range(30, 87, 4):
		var x := float(k)
		for j in 9:
			var a := PI * j / 8.0
			B.add_detail(s.root, "Rib", Vector3(x, 3.4 + sin(a) * 2.6, 52.0 - cos(a) * 5.0), Vector3(0.22, 0.22, 2.1), frame, Vector3(0, 0, 0))
		s.trim(x - 0.15, x + 0.15, 47.0, 47.2, 0, 3.4, frame)
		s.trim(x - 0.15, x + 0.15, 56.8, 57.0, 0, 3.4, frame)
	for j in 8:
		var a := PI * (j + 0.5) / 8.0
		B.add_detail(s.root, "Vault", Vector3(58, 3.4 + sin(a) * 2.55, 52.0 - cos(a) * 4.95), Vector3(56, 0.06, 1.95), glass, Vector3(a - PI / 2, 0, 0))
	for x in range(34, 86, 8):
		s.trim(x - 1.5, x + 1.5, 51.85, 52.15, 0.04, 0.06, cyan)
	say(s, "THE DEEP PASSAGE", Vector3(29.6, 6.6, 52), -PI / 2, 0.8, Color("8affea"))
	# East hall: column tanks and boards to read.
	for k in 4:
		var at := Vector3(94.0 + (k % 2) * 11.0, 0, 38.0 + (k / 2) * 17.0)
		round_solid(s, at.x, at.z, 2.0, 0, 0.8, frame)
		B.add_detail_cylinder(s.root, "Column", at + Vector3.UP * 3.0, 1.8, 1.8, 4.4, glass)
		B.add_detail_cylinder(s.root, "Lid", at + Vector3.UP * 5.4, 2.0, 2.0, 0.4, frame)
		B.add_detail_cylinder(s.root, "Glow", at + Vector3.UP * 0.86, 1.6, 1.6, 0.1, cyan)
		kit.solid(at + Vector3.UP * 3.0, Vector3(2.6, 4.4, 2.6))
		say(s, ["MOON JELLIES", "SEAHORSES", "LANTERN FISH", "EELS"][k], at + Vector3(0, 6.1, 0), -PI / 2, 0.5, Color("8affea"))
	person(s, crowd, rng, "idle", Vector3(99, 0, 46), PI / 2)
	person(s, crowd, rng, "walk", Vector3(20, 0, 68), 0.0, {"b": Vector3(100, 0, 68), "speed": 0.7})
	person(s, crowd, rng, "walk", Vector3(84, 0, 52), 0.0, {"b": Vector3(32, 0, 52), "speed": 0.6})
	person(s, crowd, rng, "walk", Vector3(20, 0, 35), 0.0, {"b": Vector3(86, 0, 35), "speed": 0.7})
	# Plant room behind the glass, north east.
	for k in 5:
		B.add_detail_cylinder(s.root, "Pipe", Vector3(111.4, 1.0 + k * 1.1, 24), 0.22, 0.22, 18.0, D.corrugated(s, Color("a0604a")), Vector3(PI / 2, 0, 0))
	say(s, "STAFF ONLY", Vector3(112.1, 7.4, 24), -PI / 2, 0.6, Color("ffc45a"))
	# Blue pools of light indoors.
	for spot: Vector3 in [Vector3(34, 8, 24), Vector3(62, 8, 24), Vector3(92, 8, 24), Vector3(58, 4, 52), Vector3(100, 8, 48), Vector3(64, 8, 76), Vector3(28, 8, 72)]:
		B.add_arena_fill(s.root, spot, Color(0.3, 0.7, 1.0), 17.0)
	# Overhead: rippling light bands and a great manta hung over the hall.
	for k in 9:
		var z := 19.0 + k * 8.0
		for i in 12:
			var x := 20.0 + i * 8.0
			B.add_detail(s.root, "Ripple", Vector3(x, 11.9, z + sin(i * 1.3 + k) * 1.6), Vector3(7.0, 0.08, 0.3), cyan, Vector3(0, cos(i * 1.3 + k) * 0.35, 0))
	var skin: StandardMaterial3D = s.m(Color("2b4f86"), 0.1, 0.6, 0.25)
	for d in [-1.0, 1.0]:
		for k in 6:
			B.add_detail(s.root, "Wing", Vector3(64 + d * (1.6 + k * 1.9), 9.3 + k * k * 0.05, 70.5 + k * 0.45), Vector3(2.1, 0.45 - k * 0.05, 7.0 - k * 1.05), skin, Vector3(0, 0, d * k * 0.05))
		B.add_detail(s.root, "Horn", Vector3(64 + d * 1.0, 9.2, 75.0), Vector3(0.5, 0.35, 1.8), skin, Vector3(0, d * 0.2, 0))
		B.add_detail(s.root, "Eye", Vector3(64 + d * 1.8, 9.5, 73.6), Vector3(0.3, 0.3, 0.3), n.glow(s, Color("8affea"), 3.0))
	B.add_detail(s.root, "Back", Vector3(64, 9.4, 70.5), Vector3(2.6, 0.9, 6.5), skin)
	B.add_detail(s.root, "Tail", Vector3(64, 9.4, 63.5), Vector3(0.22, 0.22, 8.0), skin)
	for x in [56.0, 72.0]:
		B.add_detail(s.root, "Cable", Vector3(x, 10.8, 70.5), Vector3(0.05, 2.4, 0.05), steel)
	# A wave laid into the floor, and lit cases on the walls.
	for i in 48:
		var x := 17.0 + i * 2.0
		for z in [34.0, 70.0]:
			s.trim(x, x + 1.6, z + sin(i * 0.55) * 1.2, z + sin(i * 0.55) * 1.2 + 0.25, 0.04, 0.052, cyan)
	for k in 5:
		var z := 20.0 + k * 6.0
		s.box(14.8, 16.0, z, z + 4.0, 0, 1.0, frame)
		s.trim(14.9, 15.9, z + 0.2, z + 3.8, 1.0, 3.0, glass)
		s.trim(14.8, 15.0, z, z + 4.0, 3.0, 3.3, cyan)
		kit._place("res://art/neon/nature/%s.glb" % ["rock_smallA", "rock_largeB", "grass_large"][k % 3], Vector3(15.4, 1.0, z + 2.0), k, 1.2)
	for x in [40.0, 90.0]:
		Places.bench(s, kit, Vector3(x, 0, 68), 0.0)
		Places.bench(s, kit, Vector3(x, 0, 36), PI)

	# Up to the roof deck by the east wall.
	s.flight("Aquarium roof stairs", Vector3(115.4, 0, 82), Vector3(115.4, 12.6, 52), 2.6, D.concrete(s, Color("b7a9a2")))
	s.box(111, 117, 46, 52, 12.2, 12.6, frame)
	for edge: Array in [[14.0, 113.0, 87.6, 88.0], [14.0, 113.0, 14.0, 14.4], [14.0, 14.4, 14.4, 87.6]]:
		s.box(edge[0], edge[1], edge[2], edge[3], 12.6, 13.6, frame)
	s.box(112.6, 113.0, 14.4, 45.0, 12.6, 13.6, frame)
	s.box(112.6, 113.0, 53.0, 87.6, 12.6, 13.6, frame)
	round_solid(s, 63, 40, 9.0, 12.6, 15.0, n.stucco(s, Color("7fd6cc")))
	B.add_detail_cylinder(s.root, "Dome", Vector3(63, 16.0, 40), 2.0, 9.0, 2.0, cyan)
	for x in [24.0, 40.0, 88.0, 100.0]:
		Places.bench(s, kit, Vector3(x, 12.6, 82), 0.0)
		n.palm(s, kit, Vector3(x + 5, 12.6, 76), int(x), 0.55)
	n.path(s, [Vector3(0, 0.2, 51), Vector3(20, 0.2, 51), Vector3(30, 0.2, 52), Vector3(58, 0.2, 52), Vector3(88, 0.2, 52), Vector3(90, 0.2, 68), Vector3(76, 0.2, 68), Vector3(76, 0.2, 84), Vector3(64, 0.2, 84), Vector3(64, 0.2, 104)])
	n.path(s, [Vector3(20, 0.2, 51), Vector3(22, 0.2, 35), Vector3(88, 0.2, 35), Vector3(90, 0.2, 68)])
	n.path(s, [Vector3(125, 0.2, 86), Vector3(115.4, 0.2, 85), Vector3(115.4, 12.8, 50), Vector3(100, 12.8, 49), Vector3(80, 12.8, 70), Vector3(40, 12.8, 70)])
	s.pickups.append({"kind": "rail", "pos": Vector3(58, 0.8, 52), "fixed": true})
	s.pickups.append({"kind": "sniper", "pos": Vector3(63, 13.4, 68), "fixed": true})
	s.spots.append_array([Vector3(24, 0.8, 35), Vector3(100, 0.8, 60), Vector3(40, 0.8, 72), Vector3(20, 13.4, 20), Vector3(104, 0.8, 80)])

# ---------------------------------------------------------------- the pool park
static func park(s, kit, crowd) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 818
	var n := N()
	var white: StandardMaterial3D = n.stucco(s, Color("fff1e4"))
	var lawn: StandardMaterial3D = s.m(Color("4f9a5c"), 0.0, 0.95)
	for part: Array in [[135.0, 213.0, 14.0, 28.0], [135.0, 146.0, 28.0, 68.0], [200.0, 213.0, 28.0, 68.0]]:
		s.trim(part[0], part[1], part[2], part[3], 0.01, 0.03, lawn)
	for part: Array in [[146.0, 200.0, 28.0, 32.0], [146.0, 200.0, 64.0, 68.0], [146.0, 150.0, 32.0, 64.0], [196.0, 200.0, 32.0, 64.0]]:
		s.trim(part[0], part[1], part[2], part[3], 0.008, 0.02, n.planks(s, Color("f2cfae")))
	var water := StandardMaterial3D.new()
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.albedo_color = Color(0.15, 0.8, 0.9, 0.4)
	water.roughness = 0.04
	water.metallic = 0.35
	B.add_detail(s.root, "Pool water", Vector3(173, -0.35, 48), Vector3(43.6, 0.02, 29.6), water)
	# Cabanas with curtains, loungers round the water.
	for k in 4:
		var z := 32.0 + k * 9.5
		for x in [138.0, 208.0]:
			for dx in [-2.6, 2.6]:
				for dz in [-2.6, 2.6]:
					s.box(x + dx - 0.1, x + dx + 0.1, z + dz - 0.1, z + dz + 0.1, 0, 3.0, white)
			s.box(x - 3, x + 3, z - 3, z + 3, 3.0, 3.25, n.stucco(s, Color(["f4a6b0", "7fd6cc", "ffc27a", "c3a6e8"][k])))
			s.trim(x - 2.6, x + 2.6, z - 2.62, z - 2.56, 0, 3.0, white)
			kit.prop("loungeSofa", Vector3(x, 0, z - 1.6), 0.0, 1.1)
			kit.solid(Vector3(x, 0.4, z - 1.6), Vector3(2.6, 0.8, 0.9))
		for x in [147.5, 198.5]:
			s.trim(x - 0.6, x + 0.6, z - 1.2, z + 1.2, 0.3, 0.5, white)
			s.trim(x - 0.6, x + 0.6, z - 1.7, z - 1.2, 0.3, 1.1, white)
		person(s, crowd, rng, "idle", Vector3(143.5, 0, z + 2.0), PI / 2)
	# The pool bar.
	round_solid(s, 173, 21, 4.0, 0, 1.15, n.stucco(s, Color("7fd6cc")))
	B.add_detail_cylinder(s.root, "Roof", Vector3(173, 4.0, 21), 0.6, 6.4, 1.6, n.planks(s, Color("a8785a")))
	B.add_detail_cylinder(s.root, "Pole", Vector3(173, 2.0, 21), 0.3, 0.3, 4.0, white)
	for k in 10:
		var a := TAU * k / 10.0
		kit.prop("stoolBar", Vector3(173 + sin(a) * 5.4, 0, 21 + cos(a) * 5.4), a, 0.75)
		kit.food(["soda-bottle", "orange", "cup-coffee"][k % 3], Vector3(173 + sin(a) * 3.4, 1.15, 21 + cos(a) * 3.4), 0.0, 0.5)
	say(s, "THE SUNKEN BAR", Vector3(173, 3.0, 26.6), 0.0, 0.8, Color("fff6d8"))
	person(s, crowd, rng, "work", Vector3(173, 0, 24), 0.0)
	# A volley court and a palm lawn down to the boulevard.
	s.trim(146, 200, 70, 86, 0.02, 0.04, D.tex(s, "res://art/neon/sand.jpg", Color("f0dcc0"), 6.0))
	for z in [70.0, 86.0]:
		s.box(172.8, 173.2, z - 0.2, z + 0.2, 0, 2.6, D.iron(s))
	for y in [1.4, 1.8, 2.2]:
		s.trim(172.95, 173.05, 70, 86, y, y + 0.08, white)
	for x in [160.0, 168.0, 178.0, 188.0]:
		person(s, crowd, rng, "dance", Vector3(x, 0, 78), PI / 2 if x < 173 else -PI / 2)
	for k in 18:
		var x := 137.0 + (k % 9) * 9.0
		var z := 89.0 if k < 9 else 16.0
		if not (k >= 9 and absf(x - 173.0) < 12):
			n.palm(s, kit, Vector3(x, 0, z), k, rng.randf_range(0.8, 1.15))
		n.plant(s, kit, Vector3(x + 3.0, 0, z), k)
	for x in [150.0, 196.0]:
		B.add_arena_fill(s.root, Vector3(x, 4.0, 48), Color(0.4, 0.9, 1.0), 20.0)
	n.path(s, [Vector3(125, 0.2, 66), Vector3(146, 0.2, 68), Vector3(173, 0.2, 68), Vector3(204, 0.2, 68), Vector3(230, 0.2, 68)])
	n.path(s, [Vector3(146, 0.2, 68), Vector3(146, 0.2, 48), Vector3(173, -1.2, 48), Vector3(204, 0.2, 48)])
	n.path(s, [Vector3(146, 0.2, 48), Vector3(148, 0.2, 28), Vector3(160, 0.2, 14), Vector3(160, 0.2, 0)])
	s.pickups.append({"kind": "launcher", "pos": Vector3(173, -0.6, 48), "fixed": true})
	s.spots.append_array([Vector3(140, 0.8, 22), Vector3(206, 0.8, 78), Vector3(196, 0.8, 22), Vector3(160, -0.4, 50)])

# ---------------------------------------------------------------- beyond the north of the ring road
static func frontage(s, kit, crowd) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5005
	var n := N()
	var tints := ["f4a6b0", "7fd6cc", "ffc27a", "c3a6e8", "8fc0f0", "e8ecf6"]
	var names := ["SURF MOTEL", "PEARL & SON", "24H TACOS", "SEA VIEW ROOMS", "MARINE SUPPLY", "DIVE SCHOOL", "PINK PALACE", "LAUNDROMAT"]
	var i := 0
	var at := -240.0
	while at < 226.0:
		var w := float(rng.randi_range(9, 14) * 2)
		w = minf(w, 240.0 - at)
		var floors := rng.randi_range(2, 4)
		var h := 4.6 + floors * 3.2
		var wall: StandardMaterial3D = n.stucco(s, Color(tints[i % tints.size()]))
		var trim: StandardMaterial3D = n.stucco(s, Color("fff1e4"))
		s.box(at, at + w - 1.0, -140, -122, 0, h, wall)
		face(s, rng, Vector3(at, 4.6, -122), Vector3(at + w - 1.0, 4.6, -122), floors, trim)
		var mid := at + (w - 1.0) * 0.5
		var neon: StandardMaterial3D = n.glow(s, [Color("ff5fa8"), Color("4ff0dd"), Color("ffb648")][i % 3], 2.0)
		s.trim(at, at + w - 1.0, -122.1, -121.9, h, h + 0.3, neon)
		s.trim(mid - 1.5, mid + 1.5, -123, -121.9, h, h + 1.6, wall)
		s.trim(at + 1.0, at + w - 2.0, -122.0, -121.9, 0.5, 3.0, s.m(Color("ffd9a0"), 0.0, 0.3, 0.8) if i % 3 else s.m(Color("1c2a44"), 0.7, 0.15))
		var awning := B.add_detail(s.root, "Awning", Vector3(mid, 3.3, -121.1), Vector3(w - 2.0, 0.08, 1.9), n.stucco(s, Color(tints[(i + 2) % tints.size()]).darkened(0.2)))
		awning.rotation.x = 0.2
		say(s, names[i % names.size()], Vector3(mid, 4.0, -121.75), 0.0, 0.8, Color("fff6d8"))
		if i % 3 == 0:
			n.board(s, i % 6, Vector3(mid, h + 3.4, -130), 0.0, 10.0)
			for x in [mid - 4.0, mid + 4.0]:
				s.box(x - 0.15, x + 0.15, -130.4, -130.1, h, h + 1.0, D.iron(s))
		at += w
		i += 1
	for x in range(-232, 236, 18):
		n.palm(s, kit, Vector3(x, 0, -118.5), x, 0.9)
	for x in [-200.0, -90.0, 60.0, 180.0]:
		person(s, crowd, rng, "walk", Vector3(x, 0, -119.5), 0.0, {"b": Vector3(x + 26, 0, -119.5), "speed": 1.0})
