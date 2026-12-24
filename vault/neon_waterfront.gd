extends RefCounted
# Neon Shores' shore: the boardwalk z 116..128, the beach to the water, the marina east of the middle
# and the ferry pier west of it.

const B := preload("res://arena_builder.gd")
const D := preload("res://vault/kickflip_district.gd")
const Places := preload("res://vault/kickflip_places.gd")
const Blocks := preload("res://vault/neon_blocks.gd")

static func N() -> GDScript:
	return load("res://vault/neon_shores.gd")

static func say(s, text: String, at: Vector3, yaw: float, size: float, color: Color) -> void:
	Places.say(s, text, at, yaw, size, color)

static func person(s, crowd, rng: RandomNumberGenerator, role: String, at: Vector3, yaw: float, extra := {}) -> void:
	Places.person(s, crowd, rng, role, at, yaw, extra)

# A wooden deck over the water at road level, on pilings.
static func deck(s, x0: float, x1: float, z0: float, z1: float) -> void:
	var n := N()
	s.box(x0, x1, z0, z1, -0.5, 0.05, n.planks(s, Color("b98460")))
	var post: StandardMaterial3D = n.planks(s, Color("6b4a35"))
	var x := x0 + 0.4
	while x <= x1:
		var z := maxf(z0 + 0.4, 140.0)
		while z <= z1:
			B.add_detail_cylinder(s.root, "Pile", Vector3(x, -3.0, z), 0.28, 0.32, 5.0, post)
			z += 9.0
		x += maxf(4.0, x1 - x0 - 0.8)

static func boardwalk(s, kit, crowd) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 128
	var n := N()
	var wood: StandardMaterial3D = n.planks(s, Color("ebc7a2"))
	var iron: StandardMaterial3D = D.iron(s, Color("3c4560"))
	s.trim(-286, 286, 116.5, 128.0, 0.0, 0.04, wood)
	for x in range(-280, 281, 14):
		if absf(x + 31.0) < 4.0:
			continue
		s.box(x - 0.12, x + 0.12, 117.3, 117.55, 0, 4.6, iron)
		B.add_detail(s.root, "Globe", Vector3(x, 4.8, 117.42), Vector3(0.55, 0.55, 0.55), n.glow(s, Color("ffd9a8"), 2.4))
		n.palm(s, kit, Vector3(x + 7.0, 0, 118.2), x, 0.8 + (absi(x) % 3) * 0.12)
		if absi(x) % 3 == 0:
			Places.bench(s, kit, Vector3(x + 3.0, 0, 120.0), PI)
		else:
			n.plant(s, kit, Vector3(x + 3.0, 0, 118.4), x)
	for k in 12:
		var from := -270.0 + k * 46.0
		person(s, crowd, rng, "walk", Vector3(from, 0, 124.0), 0.0, {"b": Vector3(from + 24.0, 0, 124.0), "speed": rng.randf_range(0.7, 1.3)})
	n.path(s, [-240.0, -222.0, -174.0, -160.0, -125.0, -102.0, 0.0, 14.0, 64.0, 75.0, 125.0, 240.0, 252.0].map(func(x): return Vector3(x, 0.2, 122)))
	for x in [-125.0, 0.0, 125.0]:
		n.path(s, [Vector3(x, 0.2, 104), Vector3(x, 0.2, 122)])
	for x in [-174.0, 64.0]:
		n.path(s, [Vector3(x, 0.2, 104), Vector3(x, 0.2, 122)])

static func beach(s, kit, crowd) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9090
	var n := N()
	var white: StandardMaterial3D = n.stucco(s, Color("fff1e4"))
	var tints := ["f4a6b0", "7fd6cc", "ffc27a", "c3a6e8", "f28f7c", "8fc0f0"]
	# Umbrellas and towels, in clusters.
	var spots := [-268.0, -240.0, -210.0, -182.0, -150.0, -24.0, -2.0, 20.0, 42.0, 240.0, 262.0]
	for i in spots.size():
		for k in 4:
			var x: float = spots[i] + (k % 2) * 9.0 + rng.randf_range(-2, 2)
			var z := 131.0 + (k / 2) * 7.0 + rng.randf_range(-1, 1)
			var y: float = n.beach_height(x, z)
			var mat: StandardMaterial3D = n.stucco(s, Color(tints[(i + k) % 6]))
			B.add_detail_cylinder(s.root, "Stem", Vector3(x, y + 1.2, z), 0.05, 0.05, 2.4, D.iron(s))
			B.add_detail_cylinder(s.root, "Shade", Vector3(x, y + 2.5, z), 0.05, 2.0, 0.6, mat)
			B.add_detail(s.root, "Towel", Vector3(x + 2.0, y + 0.04, z), Vector3(1.0, 0.03, 2.2), n.stucco(s, Color(tints[(i + k + 3) % 6])), Vector3(rng.randf_range(-0.02, 0.02), rng.randf_range(-0.5, 0.5), 0))
			if k == 1 and i % 2 == 0:
				person(s, crowd, rng, "idle", Vector3(x - 1.6, y, z), rng.randf() * TAU)
	# Lifeguard towers on stilts, ramped up from the boardwalk side.
	for i in 4:
		var x: float = [-222.0, -160.0, 14.0, 252.0][i]
		var paint: StandardMaterial3D = n.stucco(s, Color(tints[i]))
		for dx in [-1.6, 1.6]:
			for dz in [-1.6, 1.6]:
				s.box(x + dx - 0.12, x + dx + 0.12, 141 + dz - 0.12, 141 + dz + 0.12, -1.0, 2.6, white)
		s.box(x - 2.2, x + 2.2, 138.8, 143.2, 2.6, 2.9, paint)
		s.box(x - 1.6, x + 1.6, 141.0, 142.8, 2.9, 4.9, paint)
		s.trim(x - 2.2, x + 2.2, 140.4, 143.4, 4.88, 5.1, white)
		s.trim(x - 1.2, x + 1.2, 142.8, 142.9, 3.3, 4.5, s.m(Color("1c2a44"), 0.7, 0.15))
		say(s, "GUARD %d" % (i + 1), Vector3(x, 4.75, 140.95), PI, 0.5, Color("fff6d8"))
		s.flight("Lifeguard steps", Vector3(x, 0, 132.4), Vector3(x, 2.9, 138.8), 1.6, white)
		n.path(s, [Vector3(x, 0.2, 122), Vector3(x, 0.2, 131), Vector3(x, 3.1, 140)])
		s.spots.append(Vector3(x, 3.7, 139.8))
	# Showers, changing huts and two beach bars.
	for x in [-130.0, 30.0]:
		for k in 4:
			s.box(x + k * 2.2, x + k * 2.2 + 0.14, 129.4, 129.54, 0, 2.6, D.iron(s))
			s.trim(x + k * 2.2, x + k * 2.2 + 0.6, 129.4, 129.6, 2.45, 2.6, D.iron(s))
	for k in 6:
		var x := 232.0 + k * 3.4
		var mat: StandardMaterial3D = n.stucco(s, Color(tints[k]))
		s.box(x, x + 0.2, 128.6, 131.4, 0, 2.6, mat)
		s.box(x, x + 2.6, 128.6, 128.8, 0, 2.6, mat)
		s.box(x - 0.1, x + 2.8, 128.4, 131.7, 2.6, 2.8, white)
	say(s, "CHANGING ROOMS", Vector3(242, 3.2, 131.75), 0.0, 0.55, Color("fff6d8"))
	for spec: Array in [[-196.0, "COCONUT HUT"], [-10.0, "THE WET MARTINI"]]:
		var x: float = spec[0]
		s.box(x - 4, x + 4, 129.5, 130.7, 0, 1.1, n.planks(s))
		for dx in [-4.0, 3.75]:
			s.box(x + dx, x + dx + 0.25, 128.6, 128.85, 0, 3.4, white)
		s.box(x - 4.6, x + 4.6, 127.8, 131.6, 3.4, 3.7, n.planks(s, Color("a8785a")))
		say(s, spec[1], Vector3(x, 4.2, 131.65), 0.0, 0.7, Color("fff6d8"))
		s.trim(x - 4.6, x + 4.6, 131.6, 131.7, 3.4, 3.7, n.glow(s, Color("ff5fa8"), 2.0))
		for k in 6:
			kit.prop("stoolBar", Vector3(x - 3.2 + k * 1.28, 0, 131.6), 0.0, 0.75)
			kit.food(["soda-bottle", "orange", "cup-coffee"][k % 3], Vector3(x - 3.2 + k * 1.28, 1.1, 130.1), 0.0, 0.5)
		person(s, crowd, rng, "work", Vector3(x, 0, 128.7), 0.0)
	# Rocks and scrub where the sand ends.
	for k in 46:
		var x := -284.0 + k * 12.6
		if (x > -140 and x < -30) or (x > 62 and x < 226):
			continue
		if absf(x + 196.0) > 6.0 and absf(x + 10.0) > 6.0:
			n.plant(s, kit, Vector3(x, 0, 128.8), k, 1.4)
		kit._place("res://art/neon/nature/rock_largeA.glb", Vector3(x + 5, n.beach_height(x, 146.0) - 0.2, 146.0 + (k % 3) * 2.0), k, 2.6)
	for k in 30:
		var x := -240.0 + k * 16.5
		n.boat(s, kit, "buoy" if k % 4 else "buoy-flag", Vector3(x, -1.0, 238.0 + sin(k) * 5.0), k, 1.6)
	n.boat(s, kit, "ship-ocean-liner-small", Vector3(-40, -1.6, 300), PI / 2, 5.0)
	for spec: Array in [[-220.0, 190.0, 0], [-176.0, 214.0, 1], [8.0, 196.0, 2], [44.0, 226.0, 0], [260.0, 206.0, 1]]:
		n.boat(s, kit, ["boat-sail-a", "boat-sail-b", "boat-speed-f"][spec[2]], Vector3(spec[0], -1.1, spec[1]), spec[0], 2.4)
	s.pickups.append({"kind": "shotgun", "pos": Vector3(-160, 0.8, 134), "fixed": true})
	s.spots.append_array([Vector3(-240, 0.8, 134), Vector3(20, 0.8, 134), Vector3(252, 0.8, 134)])

static func marina(s, kit, crowd) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 555
	var n := N()
	var white: StandardMaterial3D = n.stucco(s, Color("fff1e4"))
	var iron: StandardMaterial3D = D.iron(s)
	var cyan: StandardMaterial3D = n.glow(s, Color("4ff0dd"), 2.0)
	# A promenade deck, three docks running out, and a cross walk at the end.
	deck(s, 66, 222, 128, 144)
	for x in [80.0, 145.0, 208.0]:
		deck(s, x, x + 9.0, 144, 216)
		for z in range(150, 216, 11):
			s.box(x - 0.2, x + 0.2, z - 0.2, z + 0.2, 0, 1.1, iron)
			B.add_detail(s.root, "Beacon", Vector3(x, 1.2, z), Vector3(0.3, 0.2, 0.3), cyan)
	deck(s, 89, 145, 206, 216)
	# Yachts and launches moored along the docks.
	var fleet := ["boat-speed-a", "boat-sail-a", "boat-speed-d", "boat-house-a", "boat-speed-h", "boat-sail-b", "boat-fishing-small", "boat-speed-f"]
	var i := 0
	for x in [74.0, 95.0, 139.0, 160.0, 202.0, 223.0]:
		for z in [156.0, 170.0, 185.0, 199.0]:
			if (x == 160.0 and z < 180.0) or (x == 139.0 and z > 198.0) or (x == 95.0 and z > 198.0):
				continue
			n.boat(s, kit, fleet[i % fleet.size()], Vector3(x, -1.1, z), PI / 2 + rng.randf_range(-0.08, 0.08), 2.4, Vector3(7.0, 2.6, 3.8))
			i += 1
	# The harbour restaurant on its own deck, glass on the sea side.
	deck(s, 154, 196, 150, 178)
	var wall: StandardMaterial3D = n.stucco(s, Color("8fc0f0"))
	s.box(162, 196, 150, 150.5, 0, 4.4, wall)
	for x in [162.0, 195.5]:
		s.box(x, x + 0.5, 150.5, 156, 0, 4.4, wall)
		s.box(x, x + 0.5, 162, 170, 0, 4.4, wall)
		s.box(x, x + 0.5, 156, 162, 3.2, 4.4, wall)
	for x in range(162, 197, 5):
		s.box(x, x + 0.25, 169.75, 170, 0, 4.4, white)
	for part: Array in [[162.0, 175.0], [183.0, 196.0]]:
		s.box(part[0], part[1], 169.75, 170, 0, 0.8, white)
	s.box(161, 197, 149, 171, 4.4, 5.0, white)
	s.trim(161, 197, 171.0, 171.1, 4.5, 4.8, cyan)
	say(s, "THE HARBOUR ROOM", Vector3(179, 5.7, 149.0), PI, 1.3, Color("8affea"))
	say(s, "THE HARBOUR ROOM", Vector3(179, 5.7, 171.1), 0.0, 1.3, Color("8affea"))
	for x in [167.0, 174.0, 184.0, 191.0]:
		for z in [155.0, 164.0]:
			kit.prop("tableRound", Vector3(x, 0.05, z), 0.0)
			for d in [-1.0, 1.0]:
				kit.prop("chair", Vector3(x + d * 1.15, 0.05, z), d * -PI / 2)
			kit.food("bowl-broth", Vector3(x, 0.8, z), 0.0, 0.45)
			kit.solid(Vector3(x, 0.45, z), Vector3(1.1, 0.8, 1.1))
		crowd.sit(Places.face(rng, int(x) % 2 == 0, false), Vector3(x + 1.15, 0.58, 155), PI / 2, true, 0.53)
	person(s, crowd, rng, "work", Vector3(179, 0.05, 152), 0.0)
	B.add_arena_fill(s.root, Vector3(179, 3.6, 160), Color(1.0, 0.8, 0.6), 18.0)
	# The harbour office and its lookout: stairs up to a roof by the boardwalk.
	s.box(100, 118, 131, 141, 0, 5.0, n.stucco(s, Color("f28f7c")))
	s.trim(99.6, 118.4, 130.6, 141.4, 5.0, 5.2, white)
	for x in range(103, 116, 4):
		s.trim(x, x + 2.4, 130.9, 131.0, 1.2, 3.4, s.m(Color("ffcf8a"), 0.0, 0.3, 0.9))
	say(s, "HARBOUR MASTER", Vector3(109, 4.2, 130.85), PI, 0.8, Color("fff6d8"))
	s.flight("Lookout stairs", Vector3(132, 0, 136), Vector3(119, 5.2, 136), 2.6, white)
	s.box(118, 119, 134.7, 137.3, 4.8, 5.2, white)
	D.rail(s, Vector3(100, 6.2, 141.2), Vector3(118, 6.2, 141.2), iron, 5, 5.2, 5.2)
	for x in range(72, 220, 30):
		person(s, crowd, rng, "walk", Vector3(x, 0.05, 142), 0.0, {"b": Vector3(x + 18, 0.05, 142), "speed": 0.8})
	n.path(s, [Vector3(75, 0.3, 122), Vector3(75, 0.3, 142), Vector3(84, 0.3, 142), Vector3(120, 0.3, 142), Vector3(149, 0.3, 142), Vector3(179, 0.3, 146), Vector3(212, 0.3, 142)])
	n.path(s, [Vector3(84, 0.3, 142), Vector3(84, 0.3, 211), Vector3(120, 0.3, 211), Vector3(149, 0.3, 211), Vector3(149, 0.3, 180), Vector3(149, 0.3, 160), Vector3(149, 0.3, 142)])
	n.path(s, [Vector3(212, 0.3, 142), Vector3(212, 0.3, 213)])
	n.path(s, [Vector3(149, 0.3, 160), Vector3(160, 0.3, 159), Vector3(179, 0.3, 160), Vector3(179, 0.3, 175)])
	n.path(s, [Vector3(125, 0.2, 122), Vector3(134, 0.2, 136), Vector3(132, 0.2, 136), Vector3(118.5, 5.4, 136), Vector3(109, 5.4, 136)])
	s.pickups.append({"kind": "launcher", "pos": Vector3(120, 0.8, 211), "fixed": true})
	s.pickups.append({"kind": "sniper", "pos": Vector3(108, 6.0, 136), "fixed": true})
	s.spots.append_array([Vector3(84, 0.8, 190), Vector3(212, 0.8, 180), Vector3(186, 0.8, 175)])

static func ferry(s, kit, crowd) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 303
	var n := N()
	var white: StandardMaterial3D = n.stucco(s, Color("fff1e4"))
	var hull: StandardMaterial3D = n.stucco(s, Color("20345c"))
	var amber: StandardMaterial3D = n.glow(s, Color("ffb648"), 2.0)
	var iron: StandardMaterial3D = D.iron(s)
	# The pier and the terminal beside it.
	deck(s, -110, -94, 128, 196)
	deck(s, -140, -110, 138, 176)
	var wall: StandardMaterial3D = n.stucco(s, Color("ffc27a"))
	s.box(-138, -137.5, 140, 172, 0, 4.4, wall)
	s.box(-138, -114, 140, 140.5, 0, 4.4, wall)
	s.box(-138, -114, 171.5, 172, 0, 4.4, wall)
	for z in range(140, 173, 8):
		if z == 156:
			continue
		s.box(-114.5, -114, z, z + 0.5 if z < 172 else z + 0.0, 0, 4.4, white)
	s.box(-139, -112, 139, 173, 4.4, 5.0, white)
	# Windows toward the sea, the beach and the west, and a clock sign on the roof.
	var trim_bar: StandardMaterial3D = n.stucco(s, Color("20345c"))
	Blocks.face(s, rng, Vector3(-137, 0.4, 172), Vector3(-115, 0.4, 172), 1, trim_bar, 3.2, "ffc27a", 9)
	Blocks.face(s, rng, Vector3(-115, 0.4, 140), Vector3(-137, 0.4, 140), 1, trim_bar, 3.2, "ffc27a", 9)
	Blocks.face(s, rng, Vector3(-138, 0.4, 141), Vector3(-138, 0.4, 171), 1, trim_bar, 3.2, "ffc27a", 9)
	s.trim(-134, -118, 171.6, 172.4, 5.0, 8.2, trim_bar)
	say(s, "PIER 3", Vector3(-126, 6.6, 172.45), 0.0, 2.2, Color("ffd36b"))
	for x in [-134.0, -118.0]:
		B.add_detail_cylinder(s.root, "Mast", Vector3(x, 8.0, 156), 0.12, 0.18, 6.0, iron)
		B.add_detail(s.root, "Pennant", Vector3(x + 1.0, 10.4, 156), Vector3(1.9, 0.8, 0.06), amber)
	s.trim(-112.0, -111.9, 139, 173, 4.5, 4.8, amber)
	say(s, "PIER 3  FERRY TERMINAL", Vector3(-111.8, 5.7, 156), PI / 2, 1.2, Color("ffd36b"))
	say(s, "PIER 3  FERRY TERMINAL", Vector3(-126, 5.7, 139), PI, 1.2, Color("ffd36b"))
	for k in 4:
		Places.bench(s, kit, Vector3(-130, 0.05, 146.0 + k * 6.0), PI / 2)
		Places.bench(s, kit, Vector3(-122, 0.05, 146.0 + k * 6.0), -PI / 2)
	s.box(-136, -133, 166, 169, 0, 1.2, n.stucco(s, Color("7fd6cc")))
	n.board(s, 4, Vector3(-137.4, 2.6, 156), PI / 2, 8.0)
	person(s, crowd, rng, "work", Vector3(-134, 0.05, 164), PI)
	for k in 4:
		person(s, crowd, rng, "idle", Vector3(-118.0, 0.05, 148.0 + k * 5.0), PI / 2)
	B.add_arena_fill(s.root, Vector3(-126, 3.6, 156), Color(1.0, 0.82, 0.6), 17.0)
	# The ferry, tied up across the end of the pier, with a ramp to drive aboard.
	s.box(-72, -36, 178, 196, -3, 2.0, hull)
	s.box(-72, -36, 178, 178.4, 2.0, 3.0, white)
	s.box(-72, -36, 195.6, 196, 2.0, 3.0, white)
	s.ramp_x("Ferry ramp", Vector3(-94, 0, 187), Vector3(-72, 2.0, 187), 12.0, iron)
	s.box(-50, -38, 180, 194, 2.0, 5.6, white)
	s.box(-48, -40, 182, 192, 5.6, 8.0, white)
	for z in [179.9, 194.1]:
		s.trim(-49, -39, z - 0.05, z + 0.05, 3.2, 4.6, s.m(Color("ffcf8a"), 0.0, 0.3, 0.9))
	s.trim(-72.2, -35.8, 177.8, 196.2, 1.5, 1.8, amber)
	B.add_detail_cylinder(s.root, "Funnel", Vector3(-44, 9.6, 187), 1.2, 1.5, 3.2, n.stucco(s, Color("f28f7c")))
	say(s, "THE LAST LIGHT", Vector3(-54, 0.6, 177.85), PI, 1.4, Color("fff6d8"))
	for k in 3:
		Places.crate(s, kit, Vector3(-68.0 + k * 2.0, 2.0, 180.5), 1.3)
	person(s, crowd, rng, "idle", Vector3(-55, 2.0, 193), 0.2)
	for z in range(132, 196, 12):
		for x in [-109.6, -94.4]:
			if x < -100.0 and z > 134 and z < 178:
				continue
			s.box(x - 0.12, x + 0.12, z - 0.12, z + 0.12, 0, 1.0, iron)
	n.path(s, [Vector3(-102, 0.3, 122), Vector3(-102, 0.3, 156), Vector3(-102, 0.3, 187), Vector3(-94, 0.3, 187), Vector3(-72, 2.2, 187), Vector3(-56, 2.2, 187)])
	n.path(s, [Vector3(-102, 0.3, 156), Vector3(-116, 0.3, 156), Vector3(-126, 0.3, 156)])
	s.pickups.append({"kind": "health", "pos": Vector3(-126, 0.8, 156), "fixed": true})
	s.spots.append_array([Vector3(-58, 2.8, 184), Vector3(-102, 0.8, 176), Vector3(-126, 0.8, 144)])
