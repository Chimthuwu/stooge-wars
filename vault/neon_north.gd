extends RefCounted
# The resort's outer half: Coral Drive, a second loop round the back of the ring road (x +-268, z -198),
# and what it serves. North of the hotel row, under the monorail: Coral Gardens with its mini golf
# (x -240..-136), the Coral Interchange (x -118..-28), Palm Court (x 10..116) and the Starlite Drive-in
# (x 136..240). Down the west side the sports courts, down the east the filling station and bungalows.
# The road, the three streets through the hotel row and the lanes between places stay open for cars.

const Props := preload("res://destruction/props.gd")
const B := preload("res://arena_builder.gd")
const D := preload("res://vault/kickflip_district.gd")
const Places := preload("res://vault/kickflip_places.gd")
const Club := preload("res://vault/neon_club.gd")
const Graffiti := preload("res://graffiti.gd")
const X := 268.0
const Z := -198.0
const HALF := 6.0

static func N() -> GDScript:
	return load("res://vault/neon_shores.gd")

static func rngs(number: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	return rng

static func person(s, crowd, rng, role: String, at: Vector3, yaw := 0.0, extra := {}) -> void:
	Places.person(s, crowd, rng, role, at, yaw, extra)

static func stroll(s, crowd, rng, a: Vector3, b: Vector3) -> void:
	Places.person(s, crowd, rng, "walk", a, 0.0, {"b": b, "speed": rng.randf_range(0.75, 1.2)})

static func grass(s, tint := Color("6fa06a")) -> StandardMaterial3D:
	return D.tex(s, "res://art/tex/concrete.jpg", tint, 1.7)

# A garden table with a parasol; `guests` sit at it.
static func parasol(s, kit, crowd, rng, at: Vector3, mat: StandardMaterial3D, guests: int) -> void:
	kit.prop("tableRound", at, 0.0)
	kit.solid(at + Vector3.UP * 0.4, Vector3(1.0, 0.8, 1.0))
	B.add_detail_cylinder(s.root, "Stem", at + Vector3.UP * 1.5, 0.04, 0.04, 2.6, D.iron(s))
	B.add_detail_cylinder(s.root, "Shade", at + Vector3.UP * 2.75, 0.05, 1.7, 0.5, mat)
	for i in 2:
		var d := 1.0 if i else -1.0
		kit.prop("chair", at + Vector3(d * 1.15, 0, 0), d * -PI / 2)
		if i < guests:
			crowd.sit(Places.face(rng, rng.randf() < 0.5, false), at + Vector3(d * 1.15, 0.53, 0), d * PI / 2, true, 0.53)
	if guests:
		kit.food(["cup-coffee", "soda-bottle", "bowl-broth"][rng.randi() % 3], at + Vector3(0.2, 0.75, 0.1), 0.0, 0.42)

static func seated_bench(s, kit, crowd, rng, at: Vector3, yaw: float, people := 1) -> void:
	var mark := Props.begin(s) if people == 0 else {}
	# A slatted seat of our own, so its height is known.
	var f := Transform3D(Basis(Vector3.UP, yaw), at)
	var wood: StandardMaterial3D = N().planks(s)
	for k in 3:
		Club.put(s, f, Vector3(0, 0.44, -0.16 + k * 0.17), Vector3(2.0, 0.06, 0.14), wood)
	for k in 2:
		Club.put(s, f, Vector3(0, 0.66 + k * 0.2, -0.3), Vector3(2.0, 0.14, 0.05), wood)
	for d in [-0.8, 0.8]:
		Club.put(s, f, Vector3(d, 0.21, 0), Vector3(0.08, 0.42, 0.44), D.iron(s))
		Club.put(s, f, Vector3(d, 0.66, -0.34), Vector3(0.08, 0.5, 0.05), D.iron(s))
	var turned := Vector3(2.0, 0.46, 0.5) if absf(cos(yaw)) > 0.5 else Vector3(0.5, 0.46, 2.0)
	kit.solid(at + Vector3.UP * 0.23, turned)
	for i in people:
		Club.sitter(crowd, rng, f, Vector3(-0.5 + i * 1.0, 0, 0.26), Vector3.BACK, 0.47, i == 1)
	if people == 0:
		Props.end(mark, "bench")

# A flowering bed in a low kerb.
static func bed(s, kit, x0: float, x1: float, z0: float, z1: float, n: int) -> void:
	var kerb: StandardMaterial3D = N().stucco(s, Color("fff1e4"))
	s.box(x0, x1, z0, z1, 0, 0.35, kerb)
	s.trim(x0 + 0.2, x1 - 0.2, z0 + 0.2, z1 - 0.2, 0.35, 0.4, s.m(Color("4a3a2c"), 0, 1))
	var count := maxi(2, int(maxf(x1 - x0, z1 - z0) / 1.5))
	for i in count:
		var t := (i + 0.5) / count
		N().plant(s, kit, Vector3(lerpf(x0 + 0.5, x1 - 0.5, t if x1 - x0 > z1 - z0 else 0.5), 0.38, lerpf(z0 + 0.5, z1 - 0.5, t if z1 - z0 >= x1 - x0 else 0.5)), n + i, 0.45)

static func lamp_post(s, at: Vector3, colour := Color("ff5fa8")) -> void:
	var mark := Props.begin(s)
	var pole: StandardMaterial3D = s.m(Color("2b2f45"), 0.6, 0.45)
	s.box(at.x - 0.1, at.x + 0.1, at.z - 0.1, at.z + 0.1, at.y, at.y + 4.2, pole)
	B.add_detail_cylinder(s.root, "Globe", at + Vector3.UP * 4.4, 0.3, 0.3, 0.5, N().glow(s, Color("ffd9a8"), 2.0))
	s.trim(at.x - 0.16, at.x + 0.16, at.z - 0.16, at.z + 0.16, at.y + 3.2, at.y + 3.36, N().glow(s, colour, 2.0))
	Props.end(mark, "lamp")

# ---------------------------------------------------------------- Coral Drive
static func drive(s, kit, crowd) -> void:
	var rng := rngs(8801)
	var n := N()
	var tar: StandardMaterial3D = D.tarmac(s)
	var kerb: StandardMaterial3D = n.stucco(s, Color("e6d6cf"))
	var line: StandardMaterial3D = n.glow(s, Color("ffd36b"), 0.35)
	var wave: StandardMaterial3D = D.tex(s, "res://art/neon/promenade.png", Color("e9ddd6"), 3.4)
	s.trim(-X - HALF, X + HALF, Z - HALF, Z + HALF, 0.02, 0.05, tar)
	for d in [-1.0, 1.0]:
		s.trim(d * X - HALF, d * X + HALF, Z + HALF, 110, 0.02, 0.05, tar)
		# Into the ring road at the seaward corner, and out of Flamingo Way.
		for z: Array in [[98.0, 110.0], [-6.0, 6.0]]:
			s.trim(minf(d * 241.0, d * (X - HALF)), maxf(d * 241.0, d * (X - HALF)), z[0], z[1], 0.02, 0.05, tar)
		for z in range(-188, 92, 12):
			if absf(z + 3.0) > 12.0:
				s.trim(d * X - 0.12, d * X + 0.12, z, z + 6, 0.055, 0.07, line)
		# The outer walk: waves underfoot, a hedge, palms, benches facing the road.
		s.trim(minf(d * 275.0, d * 283.0), maxf(d * 275.0, d * 283.0), -205, 126, 0.006, 0.02, wave)
		s.trim(d * 274.0 - 0.25 + d * 0.25, d * 274.0 + 0.25 + d * 0.25, -190, 108, 0, 0.16, kerb)
		for z in range(-196, 124, 14):
			if absf(z + 156.0) < 16.0:
				continue      # the monorail's tower
			n.palm(s, kit, Vector3(d * 281.5, 0, z), absi(z), 0.95)
			s.box(minf(d * 284.0, d * 286.4), maxf(d * 284.0, d * 286.4), z + 2.0, z + 11.6, 0, 1.0, grass(s, Color("4f8a55")))
			s.trim(minf(d * 283.9, d * 286.5), maxf(d * 283.9, d * 286.5), z + 1.9, z + 11.7, 0, 0.2, kerb)
			if posmod(z, 28) == 0:
				seated_bench(s, kit, crowd, rng, Vector3(d * 279.6, 0, z + 6), -d * PI / 2, 1 + posmod(z, 3) % 2)
				lamp_post(s, Vector3(d * 275.6, 0, z + 9), Color("4ff0dd"))
		stroll(s, crowd, rng, Vector3(d * 277.6, 0, -130), Vector3(d * 277.6, 0, -40))
		stroll(s, crowd, rng, Vector3(d * 278.2, 0, 100), Vector3(d * 278.2, 0, 14))
		# A point on the drive wherever a footpath leaves it.
		var stops := [Vector3(d * 230.0, 0.2, 104)]
		for z: float in ([104.0, 18.0, 0.0, -114.0, -166.0] if d < 0.0 else [104.0, 39.0, 0.0, -44.0, -65.5, -89.5, -113.5, -160.0]):
			stops.append(Vector3(d * X, 0.2, z))
		stops.append(Vector3(d * X, 0.2, Z))
		for x: float in ([-206.0, -168.0, -125.0, -78.0, 0.0] if d < 0.0 else [125.0, 0.0]):
			stops.append(Vector3(x, 0.2, Z))
		n.path(s, stops, true)
		n.path(s, [Vector3(d * 230.0, 0.2, 0), Vector3(d * X, 0.2, 0)], true)
		# Names on the boundary wall, where a wall is bare.
		for k in 4:
			var name: String = [Graffiti.piece(k * 3 + (0 if d < 0 else 1)), Graffiti.tag(k * 2 + (0 if d < 0 else 5))][k % 2]
			D.art(s, name, Vector3(d * 287.96, 1.75, [-120.0, -64.0, 24.0, 66.0][k]), -d * PI / 2, 6.0, 1.9)
	for x in range(-256, 256, 12):
		if absf(x) > 8 and absf(absf(x + 3) - 125.0) > 9:
			s.trim(x, x + 6, Z - 0.12, Z + 0.12, 0.055, 0.07, line)
	s.trim(-260, 260, Z + HALF, Z + HALF + 0.5, 0, 0.16, kerb)
	# The three streets carry on through the hotel row.
	for cx: float in n.STREETS:
		s.trim(cx - 6, cx + 6, Z + HALF, -115, 0.02, 0.052, tar)
		for z in range(-186, -118, 11):
			s.trim(cx - 0.12, cx + 0.12, z, z + 5, 0.057, 0.072, line)
		for z in [-184.0, -120.0]:
			for i in 6:
				s.trim(cx - 5.4 + i * 2.0, cx - 4.4 + i * 2.0, z - 1.4, z + 1.4, 0.075, 0.09, s.m(Color("eee8da"), 0.0, 0.7, 0.15))
		for d in [-1.0, 1.0]:
			lamp_post(s, Vector3(cx + d * 7.4, 0, -146), Color("ff5fa8"))
			lamp_post(s, Vector3(cx + d * 7.4, 0, -176), Color("4ff0dd"))
		n.path(s, [Vector3(cx, 0.2, -104), Vector3(cx, 0.2, -166), Vector3(cx, 0.2, Z)], true)
	# The north verge: hedge and palms against the wall.
	for x in range(-250, 250, 16):
		n.palm(s, kit, Vector3(x, 0, -205.8), x, 0.9)
		s.box(x + 2.0, x + 14.0, -207.6, -205.6, 0, 1.0, grass(s, Color("4f8a55")))
	for x in [-196.0, -60.0, 62.0, 190.0]:
		stroll(s, crowd, rng, Vector3(x - 20, 0, -190.6), Vector3(x + 20, 0, -190.6))
	s.pickups.append({"kind": "health", "pos": Vector3(-279, 0.8, -100), "fixed": true})
	s.pickups.append({"kind": "health", "pos": Vector3(279, 0.8, -100), "fixed": true})
	for spec: Array in [[Vector3(-268, 0, -110), "bike", 0.0], [Vector3(268, 0, -70), "car", 0.0], [Vector3(60, 0, -198), "bike", PI / 2]]:
		s.vspawns.append({"pos": spec[0], "kind": spec[1], "yaw": spec[2]})

# ---------------------------------------------------------------- Coral Interchange
# The bus the district runs: a coach in two colours, parked at its bay.
static func bus(s, kit, at: Vector3, number: String, paint: StandardMaterial3D) -> void:
	var n := N()
	var cream: StandardMaterial3D = n.stucco(s, Color("fff1e4"))
	var glass: StandardMaterial3D = s.m(Color("1c2a44"), 0.7, 0.12)
	var x := at.x
	var z := at.z
	s.box(x - 5.4, x + 5.4, z - 1.25, z + 1.25, 0.35, 1.45, paint)
	s.box(x - 5.4, x + 5.4, z - 1.22, z + 1.22, 1.45, 2.55, glass)
	s.box(x - 5.4, x + 5.4, z - 1.25, z + 1.25, 2.55, 3.05, cream)
	for i in 8:
		for d in [-1.0, 1.0]:
			s.trim(x - 5.3 + i * 1.5, x - 5.16 + i * 1.5, z + d * 1.2, z + d * 1.27, 1.45, 2.55, cream)
	for dx in [-3.6, 3.4]:
		for d in [-1.0, 1.0]:
			B.add_detail_cylinder(s.root, "Wheel", Vector3(x + dx, 0.48, z + d * 1.12), 0.48, 0.48, 0.3, s.m(Color("17171b")), Vector3(PI / 2, 0, 0))
			B.add_detail_cylinder(s.root, "Hub", Vector3(x + dx, 0.48, z + d * 1.28), 0.22, 0.22, 0.03, s.m(Color("b4bac6"), 0.8, 0.3), Vector3(PI / 2, 0, 0))
	s.trim(x + 3.6, x + 4.9, z + 1.25, z + 1.29, 0.45, 2.5, glass)
	Places.say(s, number, Vector3(x - 1.0, 2.8, z + 1.27), 0.0, 0.36, Color("ffc46a"))
	for d in [-0.8, 0.8]:
		s.trim(x + 5.4, x + 5.44, z + d - 0.2, z + d + 0.2, 0.6, 0.85, n.glow(s, Color("fff0cf"), 1.2))
		s.trim(x - 5.44, x - 5.4, z + d - 0.15, z + d + 0.15, 0.6, 0.9, n.glow(s, Color("ff3a2c"), 1.0))

# The stair tower up to a monorail platform: four flights folded in a lattice, open to the street at
# the foot. `left` is its west side; it stands behind the platform, z -188 to -168.
static func _tower(s, kit, n, left: float) -> void:
	var cream: StandardMaterial3D = n.stucco(s, Color("f2e2c8"))
	var iron: StandardMaterial3D = s.m(Color("2b2f3a"), 0.55, 0.45)
	var teal: StandardMaterial3D = n.stucco(s, Color("2fbfae"))
	var cyan: StandardMaterial3D = n.glow(s, Color("5fe8ff"), 1.6)
	var glass: StandardMaterial3D = s.m(Color(0.6, 0.85, 0.95, 0.28), 0.1, 0.1)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in 4:
		var x := left + (2.2 if i % 2 == 0 else 5.4)
		var z0 := -171.0 if i % 2 == 0 else -185.0
		var z1 := -185.0 if i % 2 == 0 else -171.0
		s.flight("Platform stairs", Vector3(x, i * 6.25, z0), Vector3(x, (i + 1) * 6.25, z1), 2.8, cream)
		var end := z1 - 3.0 if i % 2 == 0 else z1
		s.box(left + 0.6, left + 7.0, end, end + 3.0, (i + 1) * 6.25 - 0.3, (i + 1) * 6.25, cream)
	for x in [left + 0.3, left + 7.2]:
		for z in [-188.0, -178.0, -168.0]:
			s.box(x - 0.15, x + 0.15, z - 0.15, z + 0.15, 0, 27.6, iron)
		for i in 5:
			s.trim(x - 0.1, x + 0.1, -188, -168, i * 6.25 + 1.0, i * 6.25 + 1.15, iron)
			s.trim(x - 0.04, x + 0.04, -188, -168, i * 6.25 + 5.9, i * 6.25 + 6.0, cyan)
		kit.solid(Vector3(x, 14.0, -178.0), Vector3(0.1, 27.0, 20.0))
	kit.solid(Vector3(left + 3.8, 16.5, -188.1), Vector3(7.0, 21.0, 0.1))
	s.trim(left + 0.3, left + 7.2, -188.2, -188.0, 6.5, 26.0, glass)
	s.box(left, left + 7.5, -188.3, -167.7, 27.6, 27.9, teal)

# The stair climb as the walking graph sees it, from the street at its foot to the platform.
static func _climb(left: float) -> Array:
	var a := left + 2.2
	var b := left + 5.4
	return [Vector3(a, 0.2, -169.2), Vector3(a, 6.45, -186.4), Vector3(b, 6.45, -186.4), Vector3(b, 12.7, -169.6), Vector3(a, 12.7, -169.6), Vector3(a, 18.95, -186.4), Vector3(b, 18.95, -186.4), Vector3(b, 25.2, -169.6), Vector3(b, 25.2, -164.4)]

# Another monorail station, on its own legs from x0 to x0 + 73, with the stair tower behind its east end.
# `street` is a point of the walking graph to join it to.
static func halt(s, kit, crowd, x0: float, name: String, colour: Color, street: Vector3) -> void:
	var rng := rngs(int(x0) + 977)
	var n := N()
	var x1 := x0 + 73.4
	var left := x1 - 9.0
	var cream: StandardMaterial3D = n.stucco(s, Color("f2e2c8"))
	var iron: StandardMaterial3D = s.m(Color("2b2f3a"), 0.55, 0.45)
	var roof: StandardMaterial3D = n.stucco(s, colour)
	var glass: StandardMaterial3D = s.m(Color(0.6, 0.85, 0.95, 0.28), 0.1, 0.1)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s.box(x0, x1, -167.6, -161.2, 24.4, 25.0, cream)
	s.trim(x0, x1, -161.7, -161.4, 25.0, 25.02, n.glow(s, Color("ffd36b"), 0.8))
	for x in [x0 + 4.0, x0 + 24.0, x0 + 44.0, x0 + 58.0]:
		s.box(x - 0.8, x + 0.8, -165.6, -164.0, 0, 24.4, cream)
		s.box(x - 0.15, x + 0.15, -166.6, -166.3, 25, 28.4, iron)
		s.trim(x - 0.15, x + 0.15, -167.6, -162.0, 28.2, 28.4, iron)
		B.add_arena_fill(s.root, Vector3(x, 27.6, -164.4), Color(1.0, 0.86, 0.68), 11.0)
	s.box(x0 + 1.0, left - 1.4, -168, -161.8, 28.4, 28.7, roof)
	s.trim(x0 + 1.0, left - 1.4, -161.85, -161.75, 28.4, 28.7, n.glow(s, colour.lightened(0.2), 1.8))
	s.box(x0, left - 1.4, -167.6, -167.4, 25.0, 26.1, glass)
	for x in [x0, x1 - 0.2]:
		s.box(x, x + 0.2, -167.6, -161.2, 25.0, 26.1, glass)
	for i in 3:
		var x := x0 + 9.0 + i * 20.0
		seated_bench(s, kit, crowd, rng, Vector3(x, 25, -166.2), 0.0, 1 + i % 2)
		Places.say(s, name, Vector3(x + 6, 27.8, -166.2), 0.0, 0.5, Color("fff6d8"))
		person(s, crowd, rng, "phone" if i == 1 else "idle", Vector3(x + 9.0, 25, -163.4), PI)
	_tower(s, kit, n, left)
	Places.say(s, name, Vector3(left + 3.8, 3.6, -167.6), 0.0, 0.75, colour.lightened(0.45))
	Places.say(s, "MONORAIL", Vector3(left + 3.8, 2.7, -167.6), 0.0, 0.5, Color("8affea"))
	var climb := _climb(left)
	climb.append(Vector3(x0 + 14.0, 25.2, -164.4))
	n.path(s, [street, Vector3(left + 2.2, 0.2, -166.0), climb[0]])
	n.path(s, climb)
	s.pickups.append({"kind": "health", "pos": Vector3(x0 + 6.0, 25.8, -164.4)})
	s.spots.append_array([Vector3(x0 + 30.0, 25.8, -164.0)])

# The two stations at the far ends of the monorail (rail/lines.gd has the trains' side of them).
static func halts(s, kit, crowd) -> void:
	halt(s, kit, crowd, -213.4, "CORAL GARDENS", Color("35b85a"), Vector3(-168, 0.2, -166))
	halt(s, kit, crowd, 167.6, "STARLITE", Color("ff5fa8"), Vector3(232, 0.2, -160))

static func interchange(s, kit, crowd) -> void:
	var rng := rngs(8802)
	var n := N()
	var cream: StandardMaterial3D = n.stucco(s, Color("fff1e4"))
	var teal: StandardMaterial3D = n.stucco(s, Color("7fd6cc"))
	var iron: StandardMaterial3D = D.iron(s, Color("5b6578"))
	var cyan: StandardMaterial3D = n.glow(s, Color("4ff0dd"), 2.0)
	var pink: StandardMaterial3D = n.glow(s, Color("ff5fa8"), 2.0)
	var glass: StandardMaterial3D = s.m(Color("8fe0ea"), 0.5, 0.1, 0.25)
	# The bays, under the track: two islands with shelters, a bus at each.
	s.trim(-118, -12, -153.5, -141, 0.02, 0.045, D.tarmac(s))
	for k in 3:
		var x := -101.0 + k * 34.0
		s.box(x - 12, x + 12, -146.0, -143.2, 0, 0.16, cream)
		s.box(x - 7, x + 7, -145.9, -145.7, 0.16, 2.6, glass)
		s.box(x - 7.6, x + 7.6, -146.2, -142.8, 2.6, 2.8, teal)
		s.trim(x - 7.6, x + 7.6, -142.85, -142.75, 2.6, 2.8, pink)
		for dx in [-7.2, 7.2]:
			s.box(x + dx - 0.1, x + dx + 0.1, -143.3, -143.1, 0.16, 2.6, iron)
		Places.say(s, "BAY %d" % (k + 1), Vector3(x, 3.1, -142.8), 0.0, 0.5, Color("ffe3b0"))
		for dx in [-4.0, 1.0]:
			seated_bench(s, kit, crowd, rng, Vector3(x + dx, 0.16, -145.1), 0.0, 1 + (k + int(dx)) % 2)
		person(s, crowd, rng, "phone", Vector3(x + 4.6, 0.16, -144.2), 0.3)
		person(s, crowd, rng, "idle", Vector3(x + 9.6, 0.16, -144.4), 0.9)
		bus(s, kit, Vector3(x - 2.0, 0, -149.6), ["12  FERRY", "7  AQUARIUM", "N3  UNDERTOW"][k], [n.stucco(s, Color("ff8fa8")), teal, n.stucco(s, Color("ffc27a"))][k])
	# The hall, z -190..-168: glazed front to the bays, a café, tickets, benches, a board.
	s.trim(-112, -44, -190, -168, 0.02, 0.04, D.tex(s, "res://art/neon/terrazzo.png", Color("f0e2d8"), 3.0))
	B.add_wall(s.root, "HallS", "z", -168.4, -168.0, -112.0, -44.0, 0.0, 6.0, [{"lo": -100.0, "hi": -92.0, "top": 3.4}, {"lo": -64.0, "hi": -56.0, "top": 3.4}], teal)
	B.add_wall(s.root, "HallN", "z", -190.0, -189.6, -112.0, -44.0, 0.0, 6.0, [{"lo": -82.0, "hi": -74.0, "top": 3.4}], teal)
	s.box(-112, -111.6, -189.6, -168.4, 0, 6.0, teal)
	B.add_wall(s.root, "HallE", "x", -44.4, -44.0, -189.6, -168.4, 0.0, 6.0, [{"lo": -182.0, "hi": -176.0, "top": 3.4}], teal)
	s.box(-113.5, -42.5, -191.5, -166.5, 6.0, 6.5, cream)
	s.trim(-113.5, -42.5, -166.55, -166.4, 6.1, 6.4, cyan)
	s.trim(-113.5, -42.5, -191.6, -191.45, 6.1, 6.4, cyan)
	for i in 9:
		var x := -110.0 + i * 8.0
		if not (x > -102 and x < -90) and not (x > -66 and x < -54):
			s.trim(x - 2.6, x + 2.6, -168.02, -167.94, 0.9, 4.6, glass)
			s.trim(x - 2.8, x + 2.8, -168.04, -167.9, 0.7, 0.9, cream)
		s.trim(x - 0.15, x + 0.15, -189.4, -168.6, 5.4, 6.0, cream)
	Places.say(s, "CORAL INTERCHANGE", Vector3(-78, 5.2, -167.9), 0.0, 1.5, Color("fff6d8"))
	Places.say(s, "CORAL INTERCHANGE", Vector3(-78, 5.2, -190.1), PI, 1.5, Color("fff6d8"))
	# Departures over the middle, both faces.
	s.trim(-83, -73, -179.2, -178.8, 3.5, 5.3, s.m(Color("12151f")))
	for side in [0.0, PI]:
		var z := -178.77 if side == 0.0 else -179.23
		for row in 4:
			Places.say(s, ["MONORAIL  BAYSIDE     3 MIN", "BUS 12  FERRY PIER     NOW", "BUS 7  AQUARIUM     6 MIN", "BUS N3  UNDERTOW     LATE"][row], Vector3(-78, 4.98 - row * 0.4, z), side, 0.27, Color("ffc46a"))
	# Tickets, west; the café, east.
	s.box(-111.2, -109.6, -187, -173, 0, 1.1, n.planks(s))
	s.trim(-111.4, -109.4, -187.2, -172.8, 1.1, 1.18, cream)
	for z in [-184.0, -180.0, -176.0]:
		s.trim(-109.7, -109.62, z - 1.2, z + 1.2, 1.2, 2.5, glass)
	Places.say(s, "TICKETS", Vector3(-111.5, 3.8, -180), PI / 2, 0.8, Color("8affea"))
	# Staff stand in the gap behind the counter's open end.
	person(s, crowd, rng, "work", Vector3(-108.6, 0, -171.6), PI * 0.9)
	for i in 3:
		s.box(-104.5 + i * 1.5, -103.5 + i * 1.5, -189.5, -188.7, 0, 1.9, n.stucco(s, Color("ff8fa8")))
		s.trim(-104.3 + i * 1.5, -103.7 + i * 1.5, -188.7, -188.66, 1.1, 1.6, cyan)
	for i in 4:
		person(s, crowd, rng, ["idle", "phone", "idle", "idle"][i], Vector3(-108.2 + i * 1.1, 0, -180.2 + 0.2 * (i % 2)), PI / 2)
	Club.bar(s, kit, crowd, rng, Club.frame(-52.0, 0.0, -186.6), 11.0, Club.skins(s), n.glow(s, Color("ffc46a"), 1.9), 3)
	Places.say(s, "LAST STOP COFFEE", Vector3(-52.0, 4.5, -189.4), 0.0, 0.6, Color("ffe3b0"))
	for i in 3:
		parasol(s, kit, crowd, rng, Vector3(-61.0 + i * 5.0, 0, -173.0), pink, i % 3)
	for x in [-96.0, -90.0, -70.0]:
		for d in [-1.0, 1.0]:
			seated_bench(s, kit, crowd, rng, Vector3(x, 0, -179.0 + d * 0.7), 0.0 if d > 0.0 else PI, 1 if x < -80.0 else 2)
	stroll(s, crowd, rng, Vector3(-96, 0, -171), Vector3(-66, 0, -171))
	stroll(s, crowd, rng, Vector3(-78, 0, -188), Vector3(-78, 0, -182.4))
	for x in [-98.0, -78.0, -58.0]:
		B.add_arena_fill(s.root, Vector3(x, 4.8, -179), Color(1.0, 0.86, 0.68), 14.0)
		s.trim(x - 3, x + 3, -179.8, -179.6, 5.9, 6.0, n.glow(s, Color("ffe3b0"), 2.0))
	# The platform, beside the track, on its own legs and roofed.
	s.box(-104, -30.6, -167.6, -161.2, 24.4, 25.0, cream)
	s.trim(-104, -30.6, -161.7, -161.4, 25.0, 25.02, n.glow(s, Color("ffd36b"), 0.8))
	for x in [-100.0, -80.0, -60.0, -46.0]:
		s.box(x - 0.8, x + 0.8, -165.6, -164.0, 0 if x > -44 else 6.5, 24.4, cream)
		s.box(x - 0.15, x + 0.15, -166.6, -166.3, 25, 28.4, iron)
		s.trim(x - 0.15, x + 0.15, -167.6, -162.0, 28.2, 28.4, iron)
	s.box(-103, -41, -168, -161.8, 28.4, 28.7, teal)
	s.trim(-103, -41, -161.85, -161.75, 28.4, 28.7, pink)
	s.box(-104, -41, -167.6, -167.4, 25.0, 26.1, glass)
	s.box(-104, -103.8, -167.6, -161.2, 25.0, 26.1, glass)
	for x in [-96.0, -76.0, -56.0]:
		seated_bench(s, kit, crowd, rng, Vector3(x, 25, -166.2), 0.0, 2)
		Places.say(s, "BAYSIDE", Vector3(x + 6, 27.8, -166.2), 0.0, 0.5, Color("fff6d8"))
	for x in [-90.0, -70.0, -50.0]:
		person(s, crowd, rng, "phone" if x == -70.0 else "idle", Vector3(x, 25, -163.4), PI)
	_tower(s, kit, n, -39.6)
	Places.say(s, "MONORAIL", Vector3(-35.8, 3.6, -167.6), 0.0, 0.8, Color("8affea"))
	n.path(s, [Vector3(-125, 0.2, -166), Vector3(-96, 0.2, -165), Vector3(-96, 0.2, -171), Vector3(-78, 0.2, -174), Vector3(-60, 0.2, -171), Vector3(-60, 0.2, -165), Vector3(-41.5, 0.2, -165), Vector3(-37.4, 0.2, -169.2)])
	n.path(s, [Vector3(-78, 0.2, -174), Vector3(-78, 0.2, -198)])
	n.path(s, [Vector3(-41.5, 0.2, -165), Vector3(-18, 0.2, -165), Vector3(0, 0.2, -166)])
	n.path(s, [Vector3(-37.4, 0.2, -169.2), Vector3(-37.4, 6.45, -186.4), Vector3(-34.2, 6.45, -186.4), Vector3(-34.2, 12.7, -169.6), Vector3(-37.4, 12.7, -169.6), Vector3(-37.4, 18.95, -186.4), Vector3(-34.2, 18.95, -186.4), Vector3(-34.2, 25.2, -169.6), Vector3(-34.2, 25.2, -164.4), Vector3(-90, 25.2, -164.4)])
	s.pickups.append({"kind": "sniper", "pos": Vector3(-98, 25.8, -164.4), "fixed": true})
	s.spots.append_array([Vector3(-84, 0.8, -172), Vector3(-66, 25.8, -164.0), Vector3(-20, 0.8, -160)])
	D.art(s, Graffiti.tag(8), Vector3(-44.0 + 0.0, 2.4, -186.6), PI / 2, 3.2, 2.0)

# ---------------------------------------------------------------- Palm Court
const COURT := [["TIDE & TWINE", "ff8fa8", "surf"], ["GELATERIA SOL", "ffe0a8", "gelato"], ["BSIDE RECORDS", "b9a3e8", "records"], ["PALM BAKERY", "ffc27a", "bakery"], ["LUCKY PIER", "7fd6cc", "games"]]

static func court(s, kit, crowd) -> void:
	var rng := rngs(8803)
	var n := N()
	var cream: StandardMaterial3D = n.stucco(s, Color("fff1e4"))
	var iron: StandardMaterial3D = D.iron(s, Color("5b6578"))
	var wood: StandardMaterial3D = n.planks(s)
	s.trim(10, 116, -190, -142, 0.004, 0.018, D.tex(s, "res://art/neon/terrazzo.png", Color("e8d6c8"), 5.0))
	# Five open-fronted shops in an arcade along the north, a terrace on their roof.
	for i in 5:
		var x0 := 12.0 + i * 18.0
		var x1 := x0 + 18.0
		var tint := Color(COURT[i][1])
		var wall: StandardMaterial3D = n.stucco(s, tint)
		s.box(x0, x0 + 0.4, -190, -179, 0, 4.4, wall)
		s.box(x0 + 0.4, x1, -190, -189.6, 0, 4.4, wall)
		s.box(x0 + 0.4, x0 + 2.4, -179.4, -179, 0, 4.4, wall)
		s.box(x1 - 2.0, x1, -179.4, -179, 0, 4.4, wall)
		s.box(x0 + 2.4, x1 - 2.0, -179.4, -179, 3.5, 4.4, wall)
		s.trim(x0 + 2.4, x1 - 2.0, -178.98, -178.9, 3.42, 3.52, n.glow(s, [Color("ff5fa8"), Color("4ff0dd"), Color("ffb648")][i % 3], 2.2))
		Places.say(s, COURT[i][0], Vector3(x0 + 9.0, 3.95, -178.9), 0.0, 0.75, Color("fff6d8"))
		s.trim(x0 + 0.4, x1, -189.6, -179.4, 0.02, 0.035, wood if i % 2 else D.tex(s, "res://art/neon/mosaic.png", Color("ffffff"), 3.0))
		B.add_arena_fill(s.root, Vector3(x0 + 9.0, 3.5, -184), Color(1.0, 0.86, 0.68), 9.0)
		for z in [-187.0, -182.0]:
			s.trim(x0 + 3, x1 - 3, z - 0.08, z + 0.08, 4.28, 4.36, n.glow(s, Color("ffe3b0"), 2.0))
		_court_shop(s, kit, crowd, rng, COURT[i][2], x0 + 0.4, x1)
	s.box(102, 102.4, -190, -179, 0, 4.4, cream)
	s.box(11.6, 102.8, -190.4, -174.6, 4.4, 4.9, cream)
	for i in 11:
		var x := 12.4 + i * 9.0
		s.box(x - 0.25, x + 0.25, -175.4, -174.9, 0, 4.4, cream)
	s.trim(11.6, 102.8, -174.65, -174.5, 4.5, 4.75, n.glow(s, Color("ff5fa8"), 2.0))
	D.rail(s, Vector3(11.8, 6.0, -174.8), Vector3(102.6, 6.0, -174.8), iron, 24, 4.9, 4.9)
	s.box(11.7, 102.7, -174.9, -174.7, 4.9, 5.7, s.m(Color("8fe0ea"), 0.5, 0.1, 0.25))
	s.flight("Palm Court stairs", Vector3(105.4, 0, -176), Vector3(105.4, 4.9, -188), 3.2, cream)
	s.box(102.8, 107.0, -190.4, -188, 4.4, 4.9, cream)
	for i in 5:
		parasol(s, kit, crowd, rng, Vector3(22.0 + i * 17.0, 4.9, -178.5), n.glow(s, [Color("ff8fa8"), Color("7fd6cc")][i % 2], 0.25), [2, 0, 1, 2, 1][i])
		n.plant(s, kit, Vector3(16.0 + i * 17.0, 4.9, -187.6), i, 0.6)
	# The fountain: three basins and jets, benches all round, beds at the corners.
	var c := Vector3(58, 0, -160)
	var water: StandardMaterial3D = s.m(Color("2fc4d6"), 0.2, 0.06, 0.45)
	for ring: Array in [[6.4, 0.0, 0.55], [3.0, 0.55, 1.5], [1.4, 1.5, 2.5]]:
		load("res://vault/neon_blocks.gd").round_solid(s, c.x, c.z, ring[0], ring[1], ring[2], cream)
		B.add_detail_cylinder(s.root, "Water", c + Vector3.UP * (ring[2] + 0.01), ring[0] - 0.35, ring[0] - 0.35, 0.03, water)
	for i in 10:
		var a := TAU * i / 10.0
		B.add_detail_cylinder(s.root, "Jet", c + Vector3(sin(a) * 4.6, 1.35, cos(a) * 4.6), 0.02, 0.07, 1.6, s.m(Color("d8f6ff"), 0, 0.1, 0.5))
	B.add_detail_cylinder(s.root, "Plume", c + Vector3.UP * 3.6, 0.05, 0.22, 2.2, s.m(Color("d8f6ff"), 0, 0.1, 0.5))
	for d: Array in [[0.0, 9.0, 0.0], [0.0, -9.0, PI], [9.0, 0.0, PI / 2], [-9.0, 0.0, -PI / 2]]:
		seated_bench(s, kit, crowd, rng, c + Vector3(d[0], 0, d[1]), d[2] + PI, 2 if d[0] == 0.0 else 1)
	for d: Array in [[-15.0, -7.0], [11.0, -7.0], [-15.0, 5.6], [11.0, 5.6]]:
		bed(s, kit, c.x + d[0], c.x + d[0] + 4.0, c.z + d[1], c.z + d[1] + 1.6, int(d[0]))
		n.palm(s, kit, Vector3(c.x + d[0] + 2.0, 0.35, c.z + d[1] + 0.8), int(d[0] + 20), 0.75)
	# Market stalls under the track, each selling something else.
	for i in 6:
		var x := [18.0, 26.0, 42.0, 74.0, 90.0, 104.0][i] as float
		var tint: StandardMaterial3D = n.stucco(s, [Color("ff8fa8"), Color("ffe0a8"), Color("7fd6cc"), Color("b9a3e8"), Color("ffc27a"), Color("8fc0f0")][i])
		s.box(x - 1.8, x + 1.8, -147.2, -146.2, 0, 0.95, wood)
		for dx in [-1.75, 1.75]:
			for z in [-148.6, -146.2]:
				s.box(x + dx - 0.06, x + dx + 0.06, z - 0.06, z + 0.06, 0, 2.5, iron)
		for k in 6:
			B.add_detail(s.root, "Stripe", Vector3(x - 1.67 + k * 0.67, 2.62, -147.4), Vector3(0.67, 0.07, 3.2), tint if k % 2 else cream, Vector3(0.16, 0, 0))
		for k in 9:
			kit.food(["orange", "apple", "loaf", "soda-bottle", "bottle-ketchup", "soda-can"][(i + k / 3) % 6], Vector3(x - 1.4 + (k % 9) * 0.35, 0.96, -146.7 + 0.2 * (k % 2)), k, 0.6)
		Places.say(s, ["FRUIT", "BREAD", "HOT SAUCE", "SHAVED ICE", "MANGO", "TACOS"][i], Vector3(x, 2.25, -145.78), 0.0, 0.32, Color("ffe3b0"))
		person(s, crowd, rng, "work", Vector3(x, 0, -148.0), PI)
		person(s, crowd, rng, "idle", Vector3(x + 0.6, 0, -145.2), 0.0)
		B.add_detail(s.root, "Bulb", Vector3(x, 2.35, -147.0), Vector3(0.14, 0.14, 0.14), n.glow(s, Color("ffd9a0"), 3.0))
	for i in 5:
		parasol(s, kit, crowd, rng, Vector3(24.0 + i * 5.6, 0, -168.5), n.glow(s, Color("ff8fa8"), 0.25), [2, 1, 0, 2, 1][i])
		parasol(s, kit, crowd, rng, Vector3(74.0 + i * 5.6, 0, -168.5), n.glow(s, Color("7fd6cc"), 0.25), [1, 2, 2, 0, 1][i])
	stroll(s, crowd, rng, Vector3(16, 0, -173), Vector3(98, 0, -173))
	stroll(s, crowd, rng, Vector3(98, 0, -177), Vector3(18, 0, -177))
	stroll(s, crowd, rng, Vector3(14, 0, -152), Vector3(46, 0, -152))
	stroll(s, crowd, rng, Vector3(72, 0, -151), Vector3(112, 0, -151))
	# The gate on the street.
	for z in [-170.0, -156.0]:
		s.box(10.4, 11.4, z - 0.5, z + 0.5, 0, 5.2, cream)
	s.trim(10.5, 11.3, -170, -156, 4.4, 5.6, n.stucco(s, Color("ff8fa8")))
	Places.say(s, "PALM COURT", Vector3(10.4, 5.0, -163), -PI / 2, 1.0, Color("fff6d8"))
	n.path(s, [Vector3(0, 0.2, -166), Vector3(14, 0.2, -165), Vector3(21, 0.2, -172), Vector3(39, 0.2, -172), Vector3(57, 0.2, -172), Vector3(75, 0.2, -172), Vector3(93, 0.2, -172), Vector3(110, 0.2, -165), Vector3(125, 0.2, -166)])
	n.path(s, [Vector3(93, 0.2, -172), Vector3(104, 0.2, -173.5), Vector3(105.4, 0.2, -174.6), Vector3(105.4, 5.1, -189.2), Vector3(98, 5.1, -184), Vector3(20, 5.1, -183)])
	for i in 5:
		n.path(s, [Vector3(21.0 + i * 18.0, 0.2, -172), Vector3(21.0 + i * 18.0, 0.2, -181.4)])
	s.pickups.append({"kind": "shotgun", "pos": Vector3(57, 0.8, -182), "fixed": true})
	s.pickups.append({"kind": "health", "pos": Vector3(40, 5.7, -183), "fixed": true})
	s.spots.append_array([Vector3(80, 5.7, -183), Vector3(28, 0.8, -152), Vector3(110, 0.8, -158)])

static func _court_shop(s, kit, crowd, rng, kind: String, x0: float, x1: float) -> void:
	var n := N()
	var cream: StandardMaterial3D = n.stucco(s, Color("fff1e4"))
	var iron: StandardMaterial3D = D.iron(s, Color("5b6578"))
	var wood: StandardMaterial3D = n.planks(s)
	var mid := (x0 + x1) * 0.5
	var bright := [Color("ff6f91"), Color("4fc3d9"), Color("ffc34d"), Color("8fd17a"), Color("b98cff"), Color("f2efe6")]
	match kind:
		"surf":
			for i in 7:      # boards racked up the back wall
				var at := Vector3(x0 + 2.0 + i * 1.1, 1.35, -189.1)
				B.add_detail_cylinder(s.root, "Surfboard", at, 0.05, 0.3, 2.5, s.m(bright[i % 6], 0.1, 0.3), Vector3(-0.1, 0, 0))
				B.add_detail(s.root, "Stringer", at + Vector3(0, 0, 0.2), Vector3(0.05, 2.0, 0.1), cream)
			for x in [mid - 1.0, mid + 3.0]:
				s.trim(x - 1.5, x + 1.5, -183.03, -182.97, 1.55, 1.6, iron)
				for d in [-1.5, 1.5]:
					s.trim(x + d - 0.03, x + d + 0.03, -183.03, -182.97, 0, 1.6, iron)
				for i in 10:
					B.add_detail(s.root, "Shirt", Vector3(x - 1.3 + i * 0.29, 1.2, -183), Vector3(0.09, 0.7, 0.5), s.m(bright[(i * 5) % 6], 0, 0.95))
				kit.solid(Vector3(x, 0.8, -183), Vector3(3.0, 1.6, 0.5))
			s.box(x1 - 4.4, x1 - 1.0, -187.2, -186.4, 0, 1.05, wood)
			person(s, crowd, rng, "work", Vector3(x1 - 2.6, 0, -188.1), PI)
			person(s, crowd, rng, "idle", Vector3(mid - 1.0, 0, -181.8), 0.0)
		"gelato":
			s.box(x0 + 3.0, x1 - 3.0, -185.6, -184.4, 0, 0.9, cream)
			s.box(x0 + 3.0, x1 - 3.0, -184.55, -184.4, 0.9, 1.4, s.m(Color("8fe0ea"), 0.4, 0.1, 0.3))
			for i in 12:
				B.add_detail_cylinder(s.root, "Tub", Vector3(x0 + 3.8 + i * 0.93, 0.96, -184.95), 0.34, 0.34, 0.12, s.m(bright[i % 6].lightened(0.25), 0, 0.6))
			for i in 5:
				B.add_detail_cylinder(s.root, "Cones", Vector3(x0 + 4.0 + i * 2.4, 1.15, -185.4), 0.12, 0.05, 0.45, s.m(Color("d9a868"), 0, 0.9))
			Places.say(s, "COCONUT  MANGO  BLUE  REGRET", Vector3(mid, 2.9, -189.5), 0.0, 0.42, Color("ff7ab0"))
			for i in 2:
				person(s, crowd, rng, "work", Vector3(mid - 2.5 + i * 5.0, 0, -186.8), PI)
			for i in 3:
				person(s, crowd, rng, "idle", Vector3(mid - 3.0 + i * 2.6, 0, -183.4), 0.0)
		"records":
			for row in 3:
				var z := -187.6 + row * 2.8
				s.box(x0 + 2.0, x1 - 5.0, z - 0.45, z + 0.45, 0, 0.8, wood)
				for i in 26:
					B.add_detail(s.root, "Sleeve", Vector3(x0 + 2.3 + i * 0.39, 0.95, z), Vector3(0.05, 0.42, 0.62), s.m(bright[(i * 7 + row) % 6], 0, 0.8), Vector3(0, 0, 0.12))
			for i in 8:
				B.add_detail(s.root, "Cover", Vector3(x0 + 2.0 + i * 1.5, 2.6, -189.55), Vector3(0.9, 0.9, 0.05), s.m(bright[(i * 5 + 2) % 6], 0, 0.7, 0.15))
				B.add_detail_cylinder(s.root, "Disc", Vector3(x0 + 2.0 + i * 1.5, 2.6, -189.5), 0.32, 0.32, 0.03, s.m(Color("15151a"), 0.2, 0.3), Vector3(PI / 2, 0, 0))
			s.box(x1 - 3.4, x1 - 2.4, -187.0, -182.6, 0, 1.05, cream)
			kit.prop("speaker", Vector3(x1 - 1.0, 0, -188.6), -0.5, 1.6)
			person(s, crowd, rng, "work", Vector3(x1 - 1.6, 0, -184.6), PI / 2)
			person(s, crowd, rng, "idle", Vector3(mid - 3.0, 0, -186.2), PI)
			person(s, crowd, rng, "dance", Vector3(mid + 1.5, 0, -183.4), 0.0)
		"bakery":
			s.box(x0 + 2.4, x1 - 5.0, -186.2, -185.2, 0, 1.0, wood)
			for i in 14:
				kit.food("loaf", Vector3(x0 + 2.9 + i * 0.72, 1.0, -185.7), i * 0.8, 0.75)
			for shelf in 3:
				s.trim(x0 + 2.4, x1 - 5.0, -189.5, -189.0, 1.3 + shelf * 0.65, 1.35 + shelf * 0.65, wood)
				for i in 12:
					kit.food("loaf", Vector3(x0 + 2.9 + i * 0.85, 1.35 + shelf * 0.65, -189.25), i * 1.3 + shelf, 0.7)
			kit.prop("kitchenStove", Vector3(x1 - 3.4, 0, -189.0), 0.0, 1.2)
			kit.prop("kitchenSink", Vector3(x1 - 2.2, 0, -189.0), 0.0, 1.2)
			person(s, crowd, rng, "work", Vector3(mid - 2.0, 0, -187.6), PI)
			person(s, crowd, rng, "idle", Vector3(mid - 3.4, 0, -184.2), 0.0)
			person(s, crowd, rng, "idle", Vector3(mid - 1.8, 0, -183.6), 0.3)
		_:
			for i in 6:      # cabinets back to back, screens lit
				for d in [-1.0, 1.0]:
					var x := x0 + 3.0 + i * 2.1
					var z: float = -185.6 + d * 0.55
					s.box(x - 0.45, x + 0.45, z - 0.5, z + 0.5, 0, 1.9, s.m(bright[(i + (1 if d > 0 else 3)) % 6].darkened(0.45), 0.2, 0.5))
					s.trim(x - 0.34, x + 0.34, z + d * 0.5 - 0.02, z + d * 0.5 + 0.02, 1.1, 1.65, n.glow(s, bright[(i * 5 + int(d)) % 6], 1.6))
					s.trim(x - 0.42, x + 0.42, minf(z + d * 0.5, z + d * 0.75), maxf(z + d * 0.5, z + d * 0.75), 0.85, 0.95, iron)
			for i in 3:
				person(s, crowd, rng, "work", Vector3(x0 + 5.1 + i * 4.2, 0, -183.9), 0.0)
			person(s, crowd, rng, "phone", Vector3(x1 - 1.6, 0, -187.8), -2.0)

# ---------------------------------------------------------------- Coral Gardens
static func gardens(s, kit, crowd) -> void:
	var rng := rngs(8804)
	var n := N()
	var cream: StandardMaterial3D = n.stucco(s, Color("fff1e4"))
	var wood: StandardMaterial3D = n.planks(s)
	var walk: StandardMaterial3D = D.tex(s, "res://art/neon/promenade.png", Color("e9ddd6"), 3.4)
	s.trim(-242, -134, -190, -142, 0.004, 0.02, grass(s))
	# Paths: a cross-walk each way and a ring round the pond.
	s.trim(-242, -134, -168, -164, 0.02, 0.03, walk)
	for x in [-206.0, -168.0]:
		s.trim(x - 1.6, x + 1.6, -190, -142, 0.02, 0.032, walk)
	var pond := Vector3(-187, 0, -154.6)
	B.add_detail_cylinder(s.root, "Pond", pond + Vector3.UP * 0.03, 8.0, 8.0, 0.05, s.m(Color("2b8f9e"), 0.3, 0.06, 0.2))
	for i in 26:
		var a := TAU * i / 26.0
		kit._place("res://art/neon/nature/%s.glb" % ["rock_smallA", "plant_bush", "grass_large"][i % 3], pond + Vector3(sin(a) * 8.2, 0, cos(a) * 8.2), a, 1.5)
	# A humpbacked bridge over it, gentle enough to walk.
	s.box(-189, -185, -155.6, -153.6, 0, 1.3, cream)
	s.ramp_x("Garden bridge", Vector3(-197.5, 0, -154.6), Vector3(-189, 1.3, -154.6), 2.0, wood)
	s.ramp_x("Garden bridge", Vector3(-176.5, 0, -154.6), Vector3(-185, 1.3, -154.6), 2.0, wood)
	for z in [-155.7, -153.5]:
		D.rail(s, Vector3(-197, 1.0, z), Vector3(-189, 2.3, z), wood, 5, 0.0, 1.3)
		D.rail(s, Vector3(-189, 2.3, z), Vector3(-185, 2.3, z), wood, 3, 1.3, 1.3)
		D.rail(s, Vector3(-185, 2.3, z), Vector3(-177, 1.0, z), wood, 5, 1.3, 0.0)
	# The bandstand, north west, with a trio on it.
	var stand := Vector3(-222, 0, -179)
	load("res://vault/neon_blocks.gd").round_solid(s, stand.x, stand.z, 4.6, 0, 0.45, cream)
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		B.add_detail_cylinder(s.root, "Post", stand + Vector3(sin(a) * 4.1, 2.0, cos(a) * 4.1), 0.1, 0.1, 3.2, cream)
		if i != 0 and i != 7:
			B.add_detail(s.root, "Rail", stand + Vector3(sin(a + PI / 8) * 3.8, 1.35, cos(a + PI / 8) * 3.8), Vector3(3.0, 0.1, 0.1), cream, Vector3(0, a + PI / 8, 0))
	B.add_detail_cylinder(s.root, "Roof", stand + Vector3.UP * 4.4, 0.3, 5.2, 1.7, n.stucco(s, Color("ff8fa8")))
	B.add_detail_cylinder(s.root, "Rim", stand + Vector3.UP * 3.56, 5.25, 5.25, 0.08, n.glow(s, Color("ffd9a0"), 1.6))
	kit.solid(stand + Vector3.UP * 4.0, Vector3(7.6, 0.6, 7.6))
	for i in 3:
		person(s, crowd, rng, "dance", stand + Vector3(-1.6 + i * 1.6, 0.45, -0.6 + 0.5 * (i % 2)), PI)
	kit.prop("speaker", stand + Vector3(2.9, 0.45, 1.4), 0.3, 1.4)
	for row in 2:
		for i in 3:
			seated_bench(s, kit, crowd, rng, Vector3(-226.0 + i * 4.0, 0, -171.6 + row * 1.9), PI, 1 + (i + row) % 2)
	# Mini golf, x -204..-170 z -189..-170: six holes with an obstacle each.
	var green: StandardMaterial3D = grass(s, Color("3f9a5a"))
	var brick: StandardMaterial3D = D.brick(s, Color("e0a090"))
	for i in 6:
		var x := -203.0 + (i % 3) * 11.4
		var z := -188.6 + (i / 3) * 9.6
		s.trim(x, x + 9.6, z, z + 3.0, 0.03, 0.06, green)
		for edge: Array in [[x - 0.2, x + 9.8, z - 0.2, z], [x - 0.2, x + 9.8, z + 3.0, z + 3.2], [x - 0.2, x, z, z + 3.0], [x + 9.6, x + 9.8, z, z + 3.0]]:
			s.box(edge[0], edge[1], edge[2], edge[3], 0, 0.22, brick)
		B.add_detail_cylinder(s.root, "Cup", Vector3(x + 8.6, 0.064, z + 1.5), 0.16, 0.16, 0.01, s.m(Color("08090b")))
		B.add_detail_cylinder(s.root, "Pin", Vector3(x + 8.6, 0.8, z + 1.5), 0.02, 0.02, 1.5, cream)
		B.add_detail(s.root, "Flag", Vector3(x + 8.85, 1.4, z + 1.5), Vector3(0.45, 0.28, 0.02), n.glow(s, [Color("ff5fa8"), Color("4ff0dd"), Color("ffb648")][i % 3], 1.0))
		var m := Vector3(x + 4.8, 0, z + 1.5)
		match i:
			0:      # a windmill
				s.box(m.x - 0.7, m.x + 0.7, m.z - 1.4, m.z - 0.4, 0, 2.6, cream)
				s.box(m.x - 0.7, m.x + 0.7, m.z + 0.4, m.z + 1.4, 0, 2.6, cream)
				s.box(m.x - 0.7, m.x + 0.7, m.z - 1.4, m.z + 1.4, 1.2, 2.6, cream)
				B.add_detail_cylinder(s.root, "Cap", m + Vector3.UP * 3.0, 0.1, 1.2, 0.9, n.stucco(s, Color("ff8fa8")))
				for k in 4:
					B.add_detail(s.root, "Sail", m + Vector3(-0.8, 2.2, 0) + Basis(Vector3.RIGHT, k * PI / 2 + 0.4) * Vector3(0, 0.9, 0), Vector3(0.05, 1.7, 0.4), wood, Vector3(k * PI / 2 + 0.4, 0, 0))
			1:      # a loop of pipe
				for k in 9:
					var a := PI * k / 8.0
					B.add_detail(s.root, "Hoop", m + Vector3(0, sin(a) * 1.3, cos(a) * 1.3), Vector3(0.9, 0.12, 0.5), n.glow(s, Color("4ff0dd"), 0.8), Vector3(PI / 2 - a, 0, 0))
			2, 4:   # rocks to go round
				for k in 3:
					kit._place("res://art/neon/nature/rock_large%s.glb" % ("A" if k % 2 else "B"), m + Vector3(-1.6 + k * 1.6, 0.05, -0.8 + 1.1 * (k % 2)), k, 1.0)
			3:      # a shark's jaws
				s.box(m.x - 0.5, m.x + 0.5, m.z - 1.4, m.z - 0.7, 0, 1.6, n.stucco(s, Color("8fc0f0")))
				s.box(m.x - 0.5, m.x + 0.5, m.z + 0.7, m.z + 1.4, 0, 1.6, n.stucco(s, Color("8fc0f0")))
				s.box(m.x - 0.5, m.x + 0.5, m.z - 1.4, m.z + 1.4, 1.1, 2.1, n.stucco(s, Color("8fc0f0")))
				for k in 7:
					B.add_detail(s.root, "Tooth", m + Vector3(-0.5, 1.02, -0.6 + k * 0.2), Vector3(0.08, 0.2, 0.12), cream)
			5:
				s.box(m.x - 1.4, m.x + 1.4, m.z - 1.4, m.z - 0.3, 0, 0.5, brick)
				s.box(m.x + 0.4, m.x + 3.0, m.z + 0.3, m.z + 1.4, 0, 0.5, brick)
		if i % 2 == 0:
			person(s, crowd, rng, "idle", Vector3(x + 1.2, 0.06, z + 1.5), -PI / 2)
			person(s, crowd, rng, "idle", Vector3(x + 2.4, 0.0, z + 4.0), 0.3)
	Places.say(s, "LOST LAGOON GOLF", Vector3(-187, 3.6, -168.8), 0.0, 0.9, Color("8affea"))
	for x in [-192.6, -181.4]:
		s.box(x - 0.12, x + 0.12, -169.0, -168.8, 0, 4.2, D.iron(s))
	s.trim(-192.6, -181.4, -168.98, -168.9, 3.0, 4.2, s.m(Color("2b1f4a")))
	# A pergola walk along the east side (it stops short of the station stair), and a playground south west.
	for i in 4:
		var x := -164.0 + i * 3.4
		for z in [-181.0, -177.0]:
			s.box(x - 0.12, x + 0.12, z - 0.12, z + 0.12, 0, 2.9, wood)
		s.trim(x - 0.1, x + 0.1, -181.8, -176.2, 2.9, 3.1, wood)
		if i % 2 == 0:
			n.plant(s, kit, Vector3(x, 2.95, -179), i, 0.5)
			n.plant(s, kit, Vector3(x + 1.7, 0, -181.6), i + 1, 0.4)
	for i in 2:
		seated_bench(s, kit, crowd, rng, Vector3(-160.4 + i * 7.0, 0, -180.2), 0.0, 1 + i % 2)
	stroll(s, crowd, rng, Vector3(-164, 0, -178.4), Vector3(-152, 0, -178.4))
	stroll(s, crowd, rng, Vector3(-238, 0, -166), Vector3(-138, 0, -166))
	var play := Vector3(-224, 0, -153)
	s.trim(play.x - 10, play.x + 10, play.z - 7, play.z + 7, 0.02, 0.035, s.m(Color("d98a6a"), 0, 1))
	var red: StandardMaterial3D = s.m(Color("e2566a"), 0.1, 0.5)
	s.box(play.x - 7, play.x - 4.6, play.z - 1.2, play.z + 1.2, 1.7, 1.9, wood)
	for dx in [-7.0, -4.6]:
		for dz in [-1.2, 1.2]:
			s.box(play.x + dx - 0.08, play.x + dx + 0.08, play.z + dz - 0.08, play.z + dz + 0.08, 0, 3.2, red)
	B.add_detail_cylinder(s.root, "Roof", play + Vector3(-5.8, 3.7, 0), 0.1, 2.0, 1.1, n.stucco(s, Color("7fd6cc")))
	s.ramp_x("Slide", Vector3(play.x - 0.2, 0, play.z), Vector3(play.x - 4.6, 1.9, play.z), 1.0, red)
	for dx in [2.6, 7.8]:
		for dz in [-1.1, 1.1]:
			n.truss(s, play + Vector3(dx, 0, dz), play + Vector3(dx, 2.8, 0), 0.1, red)
	s.trim(play.x + 2.6, play.x + 7.8, play.z - 0.06, play.z + 0.06, 2.74, 2.86, red)
	for dx in [4.2, 6.2]:
		for d in [-0.28, 0.28]:
			s.trim(play.x + dx + d - 0.012, play.x + dx + d + 0.012, play.z - 0.012, play.z + 0.012, 0.55, 2.75, D.iron(s))
		s.trim(play.x + dx - 0.34, play.x + dx + 0.34, play.z - 0.14, play.z + 0.14, 0.5, 0.56, wood)
	person(s, crowd, rng, "idle", play + Vector3(5.2, 0, 3.0), 0.0)
	person(s, crowd, rng, "phone", play + Vector3(-2.0, 0, 4.8), 0.4)
	# Picnics on the lawn, trees round everything.
	for spot: Vector3 in [Vector3(-152, 0, -152), Vector3(-143, 0, -159), Vector3(-160, 0, -146)]:
		s.trim(spot.x - 1.3, spot.x + 1.3, spot.z - 1.0, spot.z + 1.0, 0.02, 0.05, s.m(Color("e2566a"), 0, 1) if int(spot.x) % 2 else s.m(Color("4fc3d9"), 0, 1))
		kit.food("loaf", spot + Vector3(0.4, 0.05, 0.2), 0.4, 0.7)
		kit.food("soda-bottle", spot + Vector3(-0.3, 0.05, 0.4), 0.0, 0.5)
		person(s, crowd, rng, "idle", spot + Vector3(1.9, 0, 0.3), PI / 2)
		person(s, crowd, rng, "idle", spot + Vector3(-1.9, 0, -0.2), -PI / 2)
	for spot: Vector3 in [Vector3(-239, 0, -187), Vector3(-212, 0, -187), Vector3(-238, 0, -171), Vector3(-212, 0, -146), Vector3(-238, 0, -145), Vector3(-164, 0, -160), Vector3(-136.5, 0, -145), Vector3(-137, 0, -187), Vector3(-166, 0, -187), Vector3(-156, 0, -173), Vector3(-200.6, 0, -145.4)]:
		n.palm(s, kit, spot, int(spot.x), 1.0)
	for x in [-232.0, -206.0 + 3.0, -171.0, -146.0]:
		lamp_post(s, Vector3(x, 0, -163), Color("ff5fa8"))
	Places.say(s, "CORAL GARDENS", Vector3(-134.0, 4.6, -166), PI / 2, 0.9, Color("fff6d8"))
	for z in [-170.4, -161.6]:
		s.box(-134.9, -134.1, z - 0.4, z + 0.4, 0, 5.2, cream)
	s.trim(-134.8, -134.05, -170.4, -161.6, 4.0, 5.2, n.stucco(s, Color("7fd6cc")))
	n.path(s, [Vector3(-125, 0.2, -166), Vector3(-168, 0.2, -166), Vector3(-206, 0.2, -166), Vector3(-240, 0.2, -166), Vector3(-268, 0.2, -166)])
	n.path(s, [Vector3(-168, 0.2, -166), Vector3(-168, 0.2, -198)])
	n.path(s, [Vector3(-206, 0.2, -166), Vector3(-206, 0.2, -154.6), Vector3(-199, 0.2, -154.6), Vector3(-187, 1.5, -154.6), Vector3(-175, 0.2, -154.6), Vector3(-168, 0.2, -154.6), Vector3(-168, 0.2, -166)])
	s.pickups.append({"kind": "health", "pos": Vector3(-187, 2.1, -154.6), "fixed": true})
	s.pickups.append({"kind": "launcher", "pos": Vector3(-222, 1.25, -177.6), "fixed": true})
	s.spots.append_array([Vector3(-150, 0.8, -176.0), Vector3(-210, 0.8, -172)])

# ---------------------------------------------------------------- the Starlite Drive-in
static func parked(s, model: String, picture: String, at: Vector3, yaw: float) -> void:
	var mesh: Mesh = load("res://art/traffic/%s.obj" % model)
	var key := ["civil", picture]
	if not s.mats.has(key):
		var skin := StandardMaterial3D.new()
		skin.albedo_texture = load("res://art/traffic/%s.png" % picture)
		skin.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		skin.roughness = 0.55
		skin.cull_mode = BaseMaterial3D.CULL_DISABLED
		s.mats[key] = skin
	var bounds := mesh.get_aabb()
	var node := MeshInstance3D.new()
	node.name = "Parked"
	node.mesh = mesh
	node.material_override = s.mats[key]
	node.basis = Basis(Vector3.UP, yaw).scaled(Vector3.ONE * 0.74)
	node.position = at - node.basis * Vector3(bounds.get_center().x, 0, bounds.get_center().z)
	s.root.add_child(node)
	var body := B.add_box(s.root, "ParkedSolid", at + Vector3.UP * bounds.size.y * 0.35, Vector3(bounds.size.x, bounds.size.y * 0.9, bounds.size.z) * 0.74, s.m(Color.BLACK))
	body.rotation.y = yaw
	for child in body.find_children("*", "MeshInstance3D", true, false):
		child.free()

static func drivein(s, kit, crowd) -> void:
	var rng := rngs(8805)
	var n := N()
	var cream: StandardMaterial3D = n.stucco(s, Color("fff1e4"))
	var iron: StandardMaterial3D = D.iron(s, Color("5b6578"))
	s.trim(134, 242, -190, -142, 0.004, 0.02, D.tex(s, "res://art/tex/road.jpg", Color("8d8894"), 6.0))
	# The screen, north, on a lattice; the picture is painted light.
	s.box(172, 208, -189.6, -188.6, 3.4, 17.0, cream)
	s.trim(171.4, 208.6, -188.6, -188.5, 3.0, 3.4, n.glow(s, Color("ff5fa8"), 2.0))
	s.trim(171.4, 208.6, -188.6, -188.5, 17.0, 17.4, n.glow(s, Color("ff5fa8"), 2.0))
	for x in [174.0, 182.0, 198.0, 206.0]:
		s.box(x - 0.4, x + 0.4, -189.5, -188.7, 0, 3.4, iron)
		n.truss(s, Vector3(x, 0, -191.6), Vector3(x, 12, -189.6), 0.3, iron)
	Places.say(s, "STARLITE", Vector3(190, 18.6, -188.6), 0.0, 2.2, Color("8affea"))
	# Three rows of bays with a speaker post each.
	for row in 3:
		var z := -174.0 + row * 9.4
		for i in 9:
			var x := 158.0 + i * 8.0
			s.trim(x - 4.05, x - 3.95, z - 2.6, z + 2.6, 0.02, 0.032, s.m(Color("eee8da"), 0.0, 0.7, 0.15))
			B.add_detail_cylinder(s.root, "SpeakerPost", Vector3(x - 4.0, 0.65, z + 1.6), 0.04, 0.05, 1.3, iron)
			B.add_detail(s.root, "Speaker", Vector3(x - 4.0, 1.25, z + 1.6), Vector3(0.45, 0.24, 0.16), cream)
			if (i * 3 + row * 5) % 7 < 4:
				var pick: Array = [["sedan", "car5"], ["hatchback", "car_blue"], ["coupe", "car2_red"], ["minivan", "car7_green"], ["compact", "car3_yellow"], ["utility", "car4_grey"], ["hatchback", "car_red"], ["sedan", "car5_green"]][(i * 5 + row * 3) % 8]
				parked(s, pick[0], pick[1], Vector3(x, 0.02, z), PI)
				if i % 3 == 0:
					person(s, crowd, rng, "idle", Vector3(x + 2.6, 0, z + 0.8), 0.0)
	# Folding chairs down the front.
	for i in 6:
		var x := 177.0 + i * 5.0
		kit.prop("chair", Vector3(x, 0, -181.4), PI)
		crowd.sit(Places.face(rng, i % 2 == 0, false), Vector3(x, 0.53, -181.4), 0.0, i % 2 == 0, 0.53)
	# The snack bar, west, with the projection box on its roof.
	s.box(137, 137.4, -183, -165, 0, 3.8, cream)
	s.box(137.4, 146, -183, -182.6, 0, 3.8, cream)
	s.box(137.4, 146, -165.4, -165, 0, 3.8, cream)
	B.add_wall(s.root, "SnackE", "x", 145.6, 146.0, -182.6, -165.4, 0.0, 3.8, [{"lo": -178.0, "hi": -170.0, "top": 3.0}], cream)
	s.box(136.6, 148.0, -183.4, -164.6, 3.8, 4.2, n.stucco(s, Color("ff8fa8")))
	s.trim(147.95, 148.1, -183.4, -164.6, 3.85, 4.15, n.glow(s, Color("4ff0dd"), 2.0))
	Places.say(s, "SNACKS", Vector3(146.1, 3.4, -174), PI / 2, 0.7, Color("ffd36b"))
	s.box(139.6, 140.5, -180, -168, 0, 1.05, n.planks(s))
	s.trim(139.4, 140.7, -180.1, -167.9, 1.05, 1.12, cream)
	for i in 3:
		s.box(139.7, 140.4, -179.4 + i * 1.4, -178.6 + i * 1.4, 1.12, 1.9, s.m(Color("e2566a"), 0.1, 0.5))
		s.trim(140.4, 140.43, -179.3 + i * 1.4, -178.7 + i * 1.4, 1.3, 1.8, n.glow(s, Color("ffd98a"), 1.4))
	for i in 8:
		kit.food(["soda-can", "soda-bottle", "cup-coffee"][i % 3], Vector3(140.1, 1.12, -174.6 + i * 0.75), i, 0.55)
	kit.prop("kitchenFridge", Vector3(138.0, 0, -167.2), PI / 2, 1.3)
	kit.prop("kitchenStove", Vector3(137.9, 0, -176.0), PI / 2, 1.2)
	N().board(s, 3, Vector3(137.45, 2.4, -172), PI / 2, 4.0)
	person(s, crowd, rng, "work", Vector3(138.7, 0, -173.0), -PI / 2)
	for i in 3:
		person(s, crowd, rng, "idle", Vector3(141.4 + i * 1.1, 0, -173.2 + 0.2 * i), PI / 2)
	B.add_arena_fill(s.root, Vector3(142, 3.0, -174), Color(1.0, 0.86, 0.68), 9.0)
	s.flight("Projection stairs", Vector3(150.0, 0, -164), Vector3(150.0, 4.2, -174), 2.4, cream)
	s.box(147.9, 151.3, -177, -174, 3.8, 4.2, cream)
	s.box(138.5, 143.0, -177, -171, 4.2, 6.6, cream)
	s.trim(143.0, 143.06, -174.6, -173.4, 5.2, 5.9, n.glow(s, Color("fff6d8"), 3.0))
	# String lights over the stalls on tall poles, and the sign at the gate.
	for x in [156.0, 190.0, 224.0]:
		s.box(x - 0.12, x + 0.12, -145.4, -145.2, 0, 6.0, iron)
	for i in 34:
		var x := 156.0 + i * 2.06
		B.add_detail(s.root, "Bulb", Vector3(x, 5.9 - 0.9 * sin(PI * fposmod(i / 16.5, 1.0)), -145.3), Vector3(0.13, 0.13, 0.13), n.glow(s, Color("ffd9a0"), 2.6))
	n.board(s, 4, Vector3(135.0, 4.6, -152), -PI / 2, 8.0)
	s.trim(135.05, 135.2, -156, -148, 2.5, 6.7, iron)
	for z in [-155.0, -149.0]:
		s.box(135.1, 135.4, z - 0.15, z + 0.15, 0, 6.7, iron)
	stroll(s, crowd, rng, Vector3(152.6, 0, -168), Vector3(152.6, 0, -148))
	for spot: Vector3 in [Vector3(236, 0, -186), Vector3(238, 0, -170), Vector3(236, 0, -147), Vector3(162, 0, -187), Vector3(218, 0, -187)]:
		n.palm(s, kit, spot, int(spot.x), 1.0)
		n.plant(s, kit, spot + Vector3(1.4, 0, 1.0), int(spot.x))
	n.path(s, [Vector3(125, 0.2, -166), Vector3(133, 0.2, -161), Vector3(154, 0.2, -160), Vector3(170, 0.2, -149.5), Vector3(190, 0.2, -147.6), Vector3(230, 0.2, -147.6), Vector3(232, 0.2, -160), Vector3(268, 0.2, -160)])
	n.path(s, [Vector3(154, 0.2, -160), Vector3(154, 0.2, -178), Vector3(190, 0.2, -183.6), Vector3(230, 0.2, -181), Vector3(232, 0.2, -160)])
	n.path(s, [Vector3(154, 0.2, -178), Vector3(147, 0.2, -178.8 + 4.0), Vector3(143, 0.2, -174)])
	n.path(s, [Vector3(154, 0.2, -160), Vector3(150, 0.2, -162.4), Vector3(150, 4.4, -175.4), Vector3(145.4, 4.4, -175.4)])
	s.pickups.append({"kind": "grenade", "pos": Vector3(143.4, 0.8, -168), "fixed": true})
	s.pickups.append({"kind": "health", "pos": Vector3(190, 0.8, -185.4), "fixed": true})
	s.spots.append_array([Vector3(145.4, 5.0, -180), Vector3(228, 0.8, -165), Vector3(168, 0.8, -147)])

# ---------------------------------------------------------------- the west side: courts
static func courts(s, kit, crowd) -> void:
	var rng := rngs(8806)
	var n := N()
	var white: StandardMaterial3D = s.m(Color("f4efe6"), 0.0, 0.7, 0.15)
	var iron: StandardMaterial3D = D.iron(s, Color("5b6578"))
	var cream: StandardMaterial3D = n.stucco(s, Color("fff1e4"))
	s.trim(-261, -243, -140, 96, 0.004, 0.014, grass(s))
	# Two tennis courts and a basketball court, all lying north to south between the roads.
	for spec: Array in [[24.0, 48.0, Color("3f7fae")], [60.0, 84.0, Color("c06a55")], [-48.0, -22.0, Color("8a5fb0")]]:
		var z0: float = spec[0]
		var z1: float = spec[1]
		var paint: StandardMaterial3D = D.tex(s, "res://art/tex/concrete.jpg", spec[2], 6.0)
		s.trim(-259.6, -244.4, z0 - 3, z1 + 3, 0.014, 0.03, paint)
		for x in [-256.6, -247.4]:
			s.trim(x - 0.05, x + 0.05, z0, z1, 0.03, 0.036, white)
		for z in [z0, z1]:
			s.trim(-256.6, -247.4, z - 0.05, z + 0.05, 0.03, 0.036, white)
		# Mesh fence on the long sides, open at both ends.
		for x in [-259.8, -244.2]:
			for k in 6:
				var z := lerpf(z0 - 2.0, z1 + 2.0, k / 5.0)
				s.box(x - 0.06, x + 0.06, z - 0.06, z + 0.06, 0, 3.0, iron)
			for y in [0.6, 1.2, 1.8, 2.4, 2.95]:
				s.trim(x - 0.02, x + 0.02, z0 - 2.0, z1 + 2.0, y, y + 0.03, iron)
			kit.solid(Vector3(x, 1.5, (z0 + z1) * 0.5), Vector3(0.08, 3.0, z1 - z0 + 4.0))
		var mid := (z0 + z1) * 0.5
		if z0 > 0.0:
			s.box(-257.4, -246.6, mid - 0.03, mid + 0.03, 0.1, 0.92, s.m(Color("20242c"), 0, 0.9))
			s.trim(-257.4, -246.6, mid - 0.04, mid + 0.04, 0.92, 1.0, white)
			for x in [-257.4, -246.6]:
				s.box(x - 0.06, x + 0.06, mid - 0.06, mid + 0.06, 0, 1.1, iron)
			for z in [mid - 6.4, mid + 6.4]:
				s.trim(-256.6, -247.4, z - 0.04, z + 0.04, 0.03, 0.036, white)
			s.trim(-252.04, -251.96, mid - 6.4, mid + 6.4, 0.03, 0.036, white)
			person(s, crowd, rng, "idle", Vector3(-250.6, 0.03, z0 + 1.2), PI)
			person(s, crowd, rng, "idle", Vector3(-253.4, 0.03, z1 - 1.2), 0.0)
			seated_bench(s, kit, crowd, rng, Vector3(-245.2, 0, mid + 2.4), -PI / 2, 1)
		else:
			for d in [-1.0, 1.0]:
				var z := z0 if d < 0.0 else z1
				s.box(-252.12, -251.88, z + d * 1.4 - 0.12, z + d * 1.4 + 0.12, 0, 3.4, iron)
				s.trim(-252.06, -251.94, minf(z, z + d * 1.4), maxf(z, z + d * 1.4), 3.2, 3.35, iron)
				s.box(-252.95, -251.05, z - 0.04, z + 0.04, 2.9, 4.1, cream)
				s.trim(-252.3, -251.7, z - d * 0.05 - 0.01, z - d * 0.05 + 0.01, 3.1, 3.5, n.glow(s, Color("ff5fa8"), 0.8))
				for k in 10:
					var a := TAU * k / 10.0
					B.add_detail(s.root, "Hoop", Vector3(-252.0 + sin(a) * 0.23, 3.05, z - d * 0.32 + cos(a) * 0.23), Vector3(0.16, 0.03, 0.03), s.m(Color("ff7a3a"), 0.3, 0.4), Vector3(0, a, 0))
			for k in 20:
				var a := TAU * k / 20.0
				B.add_detail(s.root, "Circle", Vector3(-252.0 + sin(a) * 1.8, 0.033, mid + cos(a) * 1.8), Vector3(0.6, 0.006, 0.07), white, Vector3(0, a, 0))
			D.floor_art(s, Graffiti.piece(7), Vector3(-252, 0.034, mid + 6.4), 6.0)
			for spot: Array in [[-252.6, -26.4, PI], [-250.0, -28.0, 2.2], [-254.4, -29.0, -2.4], [-251.4, -31.0, 0.2]]:
				person(s, crowd, rng, "idle" if spot[0] < -252.0 else "dance", Vector3(spot[0], 0.03, spot[1]), spot[2])
	# The outdoor gym and the kiosk that hires out rackets.
	s.trim(-259, -245, -78, -58, 0.014, 0.03, s.m(Color("d98a6a"), 0, 1))
	for i in 3:
		var z := -74.0 + i * 5.0
		for x in [-257.0, -254.0]:
			s.box(x - 0.07, x + 0.07, z - 0.07, z + 0.07, 0, 2.5, iron)
		s.trim(-257, -254, z - 0.04, z + 0.04, 2.4, 2.48, s.m(Color("b4bac6"), 0.8, 0.3))
		s.box(-249.6, -248.4, z - 0.9, z + 0.9, 0.4, 0.5, n.planks(s))
		for d in [-0.7, 0.7]:
			s.box(-249.1, -248.9, z + d - 0.05, z + d + 0.05, 0, 0.4, iron)
			B.add_detail_cylinder(s.root, "Plate", Vector3(-249.0 + d * 1.1, 1.05, z - 0.6), 0.3, 0.3, 0.1, s.m(Color("20242c"), 0.4, 0.5), Vector3(0, 0, PI / 2))
		s.trim(-249.9, -248.1, z - 0.62, z - 0.58, 1.03, 1.07, s.m(Color("b4bac6"), 0.8, 0.3))
		for d in [-0.45, 0.45]:
			s.trim(-249.0 + d - 0.03, -249.0 + d + 0.03, z - 0.63, z - 0.57, 0, 1.03, iron)
		person(s, crowd, rng, ["dance", "idle", "dance"][i], Vector3(-251.8, 0.03, z + 1.4), PI / 2)
	s.box(-257, -247, -100, -92, 0, 3.2, n.stucco(s, Color("7fd6cc")))
	s.box(-257.8, -246.2, -100.8, -90.0, 3.2, 3.5, cream)
	s.trim(-257.8, -246.2, -90.05, -89.9, 3.2, 3.5, n.glow(s, Color("ffb648"), 2.0))
	s.trim(-255.6, -248.4, -92.0, -91.9, 1.1, 2.6, s.m(Color("ffd9a0"), 0.0, 0.3, 0.8))
	s.box(-255.8, -248.2, -92.0, -91.2, 0, 1.1, n.planks(s))
	for i in 7:
		B.add_detail_cylinder(s.root, "Racket", Vector3(-255.0 + i * 0.95, 1.95, -91.86), 0.17, 0.17, 0.03, s.m([Color("ff6f91"), Color("4fc3d9"), Color("ffc34d")][i % 3], 0.1, 0.5), Vector3(PI / 2, 0, 0))
		B.add_detail(s.root, "Grip", Vector3(-255.0 + i * 0.95, 1.62, -91.86), Vector3(0.04, 0.35, 0.04), iron)
	Places.say(s, "BAYSIDE COURTS  HIRE", Vector3(-252, 2.88, -91.85), 0.0, 0.42, Color("fff6d8"))
	person(s, crowd, rng, "idle", Vector3(-252.8, 0, -89.6), 0.0)
	D.art(s, Graffiti.piece(12), Vector3(-257.0, 1.6, -96), -PI / 2, 6.0, 2.6)
	# A grove at the north end.
	for i in 8:
		n.palm(s, kit, Vector3(-258.0 + (i % 2) * 11.0, 0, -138.0 + i * 4.4), i, 1.0)
	for i in 2:
		seated_bench(s, kit, crowd, rng, Vector3(-252, 0, -130.0 + i * 12.0), PI, 2 - i)
	for z in [14.0, 54.0, 94.0, -16.0, -54.0, -84.0]:
		lamp_post(s, Vector3(-244.0, 0, z), Color("4ff0dd"))
	n.path(s, [Vector3(-252, 0.2, 0), Vector3(-252, 0.2, -18), Vector3(-255, 0.2, -30), Vector3(-255, 0.2, -52), Vector3(-252, 0.2, -80), Vector3(-259, 0.2, -88), Vector3(-259.4, 0.2, -104), Vector3(-252, 0.2, -114), Vector3(-268, 0.2, -114)])
	n.path(s, [Vector3(-252, 0.2, 0), Vector3(-252, 0.2, 16), Vector3(-268, 0.2, 18)])
	s.pickups.append({"kind": "nailer", "pos": Vector3(-252, 0.8, -35), "fixed": true})
	s.spots.append_array([Vector3(-252, 0.8, 54), Vector3(-252, 0.8, -84)])

# ---------------------------------------------------------------- the east side: filling station, bungalows
static func roadside(s, kit, crowd) -> void:
	var rng := rngs(8807)
	var n := N()
	var cream: StandardMaterial3D = n.stucco(s, Color("fff1e4"))
	var iron: StandardMaterial3D = D.iron(s, Color("5b6578"))
	var wood: StandardMaterial3D = n.planks(s)
	var glass: StandardMaterial3D = s.m(Color("8fe0ea"), 0.5, 0.1, 0.25)
	# Filling station, z 14..62: canopy and pumps you drive through, the shop behind.
	s.trim(242, 262, 12, 64, 0.01, 0.024, D.tarmac(s))
	s.box(243, 261, 18, 36, 5.0, 5.7, cream)
	s.trim(242.9, 261.1, 17.9, 36.1, 5.15, 5.4, n.glow(s, Color("ff5fa8"), 2.0))
	Places.say(s, "FLAMINGO FUEL", Vector3(242.8, 5.3, 27), -PI / 2, 1.0, Color("fff6d8"))
	Places.say(s, "FLAMINGO FUEL", Vector3(261.2, 5.3, 27), PI / 2, 1.0, Color("fff6d8"))
	for z in [21.5, 32.5]:
		s.box(248.6, 255.4, z - 0.6, z + 0.6, 0, 0.18, cream)
		for x in [249.6, 254.4]:
			s.box(x - 0.2, x + 0.2, z - 0.2, z + 0.2, 0.18, 5.0, iron)
		for x in [251.0, 253.0]:
			s.box(x - 0.4, x + 0.4, z - 0.32, z + 0.32, 0.18, 1.9, n.stucco(s, Color("ff8fa8")))
			for d in [-1.0, 1.0]:
				s.trim(x - 0.28, x + 0.28, z + d * 0.33 - 0.01, z + d * 0.33 + 0.01, 1.25, 1.7, n.glow(s, Color("8affea"), 1.2))
				s.trim(x + 0.3, x + 0.38, z + d * 0.38 - 0.05, z + d * 0.38 + 0.05, 0.8, 1.2, iron)
		s.trim(248, 256, z - 0.12, z + 0.12, 4.94, 5.0, n.glow(s, Color("ffe3b0"), 2.4))
	parked(s, "utility", "car4_lightorange", Vector3(246.6, 0.02, 21.5), 0.0)
	parked(s, "hatchback", "car_gray", Vector3(257.8, 0.02, 32.5), PI)
	person(s, crowd, rng, "phone", Vector3(248.9, 0, 23.6), 1.2)
	person(s, crowd, rng, "work", Vector3(256.0, 0, 30.6), -0.6)
	# The shop.
	B.add_wall(s.root, "ShopN", "z", 44.0, 44.4, 244.0, 260.0, 0.0, 4.0, [{"lo": 250.0, "hi": 254.0, "top": 2.8}], cream)
	s.box(244, 260, 59.6, 60, 0, 4.0, cream)
	for x in [244.0, 259.6]:
		s.box(x, x + 0.4, 44.4, 59.6, 0, 4.0, cream)
	s.box(243, 261, 42.4, 60.6, 4.0, 4.4, n.stucco(s, Color("7fd6cc")))
	s.trim(243, 261, 42.3, 42.45, 4.05, 4.35, n.glow(s, Color("4ff0dd"), 2.0))
	for x: Array in [[244.8, 249.6], [254.4, 259.2]]:
		s.trim(x[0], x[1], 43.94, 44.02, 0.8, 3.0, glass)
	Places.say(s, "OPEN ALL NIGHT", Vector3(252, 3.4, 43.9), PI, 0.55, Color("ffd36b"))
	s.trim(244.4, 259.6, 44.4, 59.6, 0.02, 0.034, D.tex(s, "res://art/neon/terrazzo.png", Color("f0e2d8"), 2.5))
	for i in 2:
		var x := 248.2 + i * 4.4
		s.box(x - 0.45, x + 0.45, 49.6, 56.4, 0, 1.7, cream)
		for shelf in 3:
			for k in 9:
				for d in [-1.0, 1.0]:
					kit.food(["soda-can", "bottle-ketchup", "loaf", "soda-bottle"][(shelf + k + i) % 4], Vector3(x + d * 0.52, 0.3 + shelf * 0.5, 50.0 + k * 0.74), k, 0.5)
			s.trim(x - 0.62, x + 0.62, 49.6, 56.4, 0.26 + shelf * 0.5, 0.3 + shelf * 0.5, iron)
	for k in 4:
		kit.prop("kitchenFridge", Vector3(246.0 + k * 1.5, 0, 59.0), PI, 1.3)
	s.box(256.6, 257.5, 46.6, 51.6, 0, 1.08, wood)
	s.trim(256.4, 257.7, 46.4, 51.8, 1.08, 1.15, cream)
	person(s, crowd, rng, "work", Vector3(258.4, 0, 48.8), PI / 2)
	person(s, crowd, rng, "idle", Vector3(255.6, 0, 48.6), -PI / 2)
	person(s, crowd, rng, "idle", Vector3(250.4, 0, 54.0), 1.0)
	B.add_arena_fill(s.root, Vector3(252, 3.4, 52), Color(1.0, 0.9, 0.74), 11.0)
	# The wash: a tunnel wide enough to drive.
	for x in [246.0, 257.6]:
		s.box(x, x + 0.4, -36, -14, 0, 4.6, n.stucco(s, Color("8fc0f0")))
	s.box(245.6, 258.4, -36.4, -13.6, 4.6, 5.0, cream)
	for z in [-32.0, -25.0, -18.0]:
		s.trim(246.4, 257.6, z - 0.15, z + 0.15, 4.2, 4.5, n.glow(s, Color("4ff0dd"), 1.6))
		for x in [246.8, 257.2]:
			B.add_detail_cylinder(s.root, "Brush", Vector3(x, 1.9, z), 0.45, 0.45, 3.4, s.m(Color("4f6fd0"), 0, 1.0))
	for d in [-1.0, 1.0]:
		Places.say(s, "HAND OF GOD CAR WASH", Vector3(252, 5.5, -25.0 + d * 11.4), 0.0 if d > 0.0 else PI, 0.7, Color("8affea"))
	D.art(s, Graffiti.piece(9), Vector3(258.0, 2.2, -25), PI / 2, 8.0, 3.4)
	D.art(s, Graffiti.piece(4), Vector3(246.0, 2.2, -25), -PI / 2, 8.0, 3.4)
	s.trim(243, 261, -140, -44, 0.004, 0.018, grass(s))
	# Three bungalows to walk into, each lived in differently, with porches to the promenade road.
	for i in 3:
		var z0 := -72.0 - i * 24.0
		var tint: StandardMaterial3D = n.stucco(s, [Color("ffc27a"), Color("ff8fa8"), Color("b9a3e8")][i])
		s.box(245, 245.3, z0, z0 + 13, 0, 3.4, tint)
		s.box(245.3, 256, z0, z0 + 0.3, 0, 3.4, tint)
		s.box(245.3, 256, z0 + 12.7, z0 + 13, 0, 3.4, tint)
		B.add_wall(s.root, "FrontWall", "x", 255.7, 256.0, z0 + 0.3, z0 + 12.7, 0.0, 3.4, [{"lo": z0 + 5.4, "hi": z0 + 7.6, "top": 2.6}], tint)
		s.box(244.4, 260.6, z0 - 0.6, z0 + 13.6, 3.4, 3.7, cream)
		s.trim(260.55, 260.7, z0 - 0.6, z0 + 13.6, 3.42, 3.68, n.glow(s, [Color("4ff0dd"), Color("ffb648"), Color("ff5fa8")][i], 1.8))
		s.trim(256, 260.4, z0, z0 + 13, 0, 0.05, wood)     # flush: a solid lip here stops people on foot
		for z in [z0 + 0.4, z0 + 12.6]:
			s.box(260.0, 260.3, z - 0.15, z + 0.15, 0.0, 3.4, cream)
		for z in [z0 + 2.8, z0 + 10.2]:
			s.trim(256.0, 256.05, z - 1.3, z + 1.3, 1.0, 2.5, s.m(Color("ffd9a0"), 0.0, 0.3, 0.8))
			s.trim(255.98, 256.1, z - 1.45, z + 1.45, 0.9, 1.0, cream)
		Places.say(s, "SANDPIPER %d" % (i + 1), Vector3(256.1, 2.95, z0 + 6.5), PI / 2, 0.36, Color("fff6d8"))
		s.trim(245.3, 255.7, z0 + 0.3, z0 + 12.7, 0.02, 0.034, wood)
		kit.prop("bedSingle", Vector3(247.0, 0, z0 + 2.4), PI / 2, 1.5)
		kit.solid(Vector3(247.0, 0.3, z0 + 2.4), Vector3(3.0, 0.6, 1.8))
		kit.prop("cabinetTelevision", Vector3(254.6, 0, z0 + 1.0), 0.0, 1.2)
		kit.prop("televisionVintage", Vector3(254.6, 0.6, z0 + 1.0), 0.0, 1.0)
		kit.prop("loungeSofa", Vector3(247.2, 0, z0 + 8.6), PI / 2, 1.2)
		kit.solid(Vector3(247.0, 0.4, z0 + 8.6), Vector3(1.0, 0.8, 2.6))
		kit.prop("rugRectangle", Vector3(250.6, 0.03, z0 + 6.6), PI / 2, 1.8)
		kit.prop(["kitchenSink", "bookcaseOpen", "kitchenStove"][i], Vector3(252.0, 0, z0 + 12.2), PI, 1.2)
		kit.prop("kitchenCabinet", Vector3(253.4, 0, z0 + 12.2), PI, 1.2)
		kit.prop(["pottedPlant", "speaker", "lampRoundFloor"][i], Vector3(246.2, 0, z0 + 11.8), 0.6, 1.5)
		n.board(s, (i + 1) % 6, Vector3(245.34, 2.2, z0 + 8.4), PI / 2, 2.2)
		B.add_arena_fill(s.root, Vector3(250.6, 2.9, z0 + 6.5), Color(1.0, 0.82, 0.62), 8.0)
		person(s, crowd, rng, ["phone", "dance", "idle"][i], Vector3(250.8, 0.034, z0 + 7.0), -PI / 2 + i)
		seated_bench(s, kit, crowd, rng, Vector3(257.0, 0.12, z0 + 10.4), PI / 2, 1 + i % 2)
		n.palm(s, kit, Vector3(250.0, 0, z0 - 5.0), i + 3, 0.9)
		n.plant(s, kit, Vector3(258.4, 0, z0 - 3.0), i)
		n.path(s, [Vector3(268, 0.2, z0 + 6.5), Vector3(258, 0.3, z0 + 6.5), Vector3(251.6, 0.2, z0 + 6.5)])
	# A little lookout garden at the seaward end.
	s.trim(243, 261, 68, 97, 0.004, 0.018, grass(s))
	for i in 5:
		n.palm(s, kit, Vector3(245.0 + (i % 2) * 14.0, 0, 70.0 + i * 5.6), i + 9, 1.0)
	bed(s, kit, 248, 256, 80, 82, 4)
	for d in [-1.0, 1.0]:
		seated_bench(s, kit, crowd, rng, Vector3(252, 0, 81.0 + d * 2.6), 0.0 if d > 0.0 else PI, 2)
	for z in [10.0, 40.0, 66.0, -10.0, -44.0, -80.0, -104.0, -130.0]:
		lamp_post(s, Vector3(243.6, 0, z), Color("ff5fa8"))
	n.path(s, [Vector3(252, 0.2, 0), Vector3(252, 0.2, 12), Vector3(246.8, 0.2, 27), Vector3(252, 0.2, 39), Vector3(252, 0.2, 47.6)])
	n.path(s, [Vector3(252, 0.2, 39), Vector3(268, 0.2, 39)])
	n.path(s, [Vector3(252, 0.2, 0), Vector3(252, 0.2, -10), Vector3(252, 0.2, -40), Vector3(268, 0.2, -44)])
	s.pickups.append({"kind": "health", "pos": Vector3(248.6, 0.8, 47.4), "fixed": true})
	s.pickups.append({"kind": "arc", "pos": Vector3(252, 0.8, -25), "fixed": true})
	s.spots.append_array([Vector3(252, 0.8, 27), Vector3(250.6, 0.8, -90)])
