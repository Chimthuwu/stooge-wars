extends RefCounted
# Neon Shores, one layer deeper: guest floors in two of the hotels (off the terraces, y 5), what an
# aquarium has besides tanks, and the business of the beach, the marina and the ferry.

const B := preload("res://arena_builder.gd")
const D := preload("res://vault/kickflip_district.gd")
const Places := preload("res://vault/kickflip_places.gd")
const Club := preload("res://vault/neon_club.gd")
const North := preload("res://vault/neon_north.gd")

static func N() -> GDScript:
	return load("res://vault/neon_shores.gd")

static func person(s, crowd, rng, role: String, at: Vector3, yaw := 0.0, extra := {}) -> void:
	Places.person(s, crowd, rng, role, at, yaw, extra)

# ---------------------------------------------------------------- hotels
# Mirage: a corridor behind the terrace doors and five rooms, z -82..-60. Azure: a spa in the west
# blade and a breakfast room in the east one, z -82..-62.
static func upstairs(s, kit, crowd) -> void:
	var rng := North.rngs(7301)
	var n := N()
	var cream: StandardMaterial3D = n.stucco(s, Color("fff1e4"))
	var pink: StandardMaterial3D = n.stucco(s, Color("f4a6b0"))
	var carpet: StandardMaterial3D = s.m(Color("7a2f52"), 0, 0.95)
	var brass: StandardMaterial3D = s.m(Color("c89a4e"), 0.75, 0.32)
	var lit: StandardMaterial3D = n.glow(s, Color("ffe3b0"), 2.0)
	var glass: StandardMaterial3D = s.m(Color("8fe0ea"), 0.5, 0.1, 0.25)
	var y := 5.0
	var top := 8.2
	B.add_wall(s.root, "MirageFront", "z", -60.4, -60.0, -113.0, -69.0, y, top, [{"lo": -106.0, "hi": -102.0, "top": y + 2.7}, {"lo": -80.0, "hi": -76.0, "top": y + 2.7}], pink)
	s.box(-113, -69, -82, -81.6, y, top, pink)
	for x in [-113.0, -69.4]:
		s.box(x, x + 0.4, -81.6, -60.4, y, top, pink)
	for span: Array in [[-101.0, -93.4], [-88.6, -81.0]]:
		s.trim(span[0], span[1], -60.02, -59.92, y + 0.8, y + 2.7, glass)
	# The corridor: carpet, wall lamps, a door to every room, one ajar trolley.
	s.trim(-112.6, -69.4, -66, -60.4, y, y + 0.02, carpet)
	for z in [-65.7, -60.8]:
		s.trim(-112.6, -69.4, z - 0.06, z + 0.06, y + 0.02, y + 0.03, brass)
	s.trim(-112.6, -69.4, -66.0, -65.94, y + 0.9, y + 0.98, brass)
	var doors: Array = []
	for i in 5:
		var x := -112.6 + i * 8.64
		doors.append({"lo": x + 5.6, "hi": x + 7.2, "top": y + 2.3})
	B.add_wall(s.root, "Corridor", "z", -66.3, -66.0, -112.6, -69.4, y, top, doors, cream)
	for i in 5:
		var x0 := -112.6 + i * 8.64
		var x1 := x0 + 8.64
		if i:
			s.box(x0 - 0.12, x0 + 0.12, -81.6, -66.3, y, top, cream)
		Places.say(s, "10%d" % (i + 1), Vector3(x0 + 5.0, y + 1.7, -65.96), 0.0, 0.3, Color("ffe3b0"))
		s.trim(x0 + 2.0, x0 + 2.3, -65.98, -65.85, y + 1.7, y + 2.1, lit)
		var leaf := B.add_detail(s.root, "Door", Vector3(x0 + 7.3, y + 1.12, -67.1), Vector3(0.07, 2.2, 1.5), n.planks(s))
		leaf.rotation.y = 0.12
		var tint: Color = [Color("4f8a9e"), Color("a8577a"), Color("6f7fb8"), Color("b8834e"), Color("5f9a7a")][i]
		var cloth: StandardMaterial3D = s.m(tint, 0, 0.95)
		s.trim(x0 + 0.2, x1 - 0.2, -81.6, -66.3, y, y + 0.015, s.m(tint.darkened(0.5), 0, 1))
		# The bed against the west wall: base, mattress, pillows, a throw, a padded headboard.
		s.box(x0 + 0.3, x0 + 3.0, -76.4, -73.6, y, y + 0.35, n.planks(s))
		s.box(x0 + 0.35, x0 + 2.95, -76.3, -73.7, y + 0.35, y + 0.6, cream)
		s.trim(x0 + 1.7, x0 + 2.98, -76.33, -73.67, y + 0.4, y + 0.64, cloth)
		s.trim(x0 + 0.14, x0 + 0.3, -76.7, -73.3, y, y + 1.4, cloth)
		for z in [-75.6, -74.4]:
			s.trim(x0 + 0.45, x0 + 0.95, z - 0.4, z + 0.4, y + 0.6, y + 0.76, cream)
		for z in [-77.1, -72.9]:
			s.box(x0 + 0.2, x0 + 0.8, z - 0.3, z + 0.3, y, y + 0.55, n.planks(s))
			B.add_detail_cylinder(s.root, "Shade", Vector3(x0 + 0.5, y + 0.95, z), 0.12, 0.2, 0.26, lit)
			B.add_detail_cylinder(s.root, "Stand", Vector3(x0 + 0.5, y + 0.68, z), 0.03, 0.05, 0.26, brass)
		# A bathroom cubicle at the back, a desk, an armchair, the sea on the wall.
		s.box(x0 + 4.4, x0 + 4.55, -81.6, -79.0, y, top, cream)
		s.box(x0 + 5.8, x1 - 0.12, -79.0, -78.85, y, top, cream)
		s.trim(x0 + 4.55, x1 - 0.12, -81.6, -79.0, y + 0.015, y + 0.03, D.tex(s, "res://art/neon/mosaic.png", Color("ffffff"), 2.0))
		kit.prop("toilet", Vector3(x1 - 0.9, y, -80.9), 0.0, 1.0)
		kit.prop("kitchenSink", Vector3(x0 + 6.0, y, -81.1), 0.0, 0.9)
		kit.prop("desk", Vector3(x1 - 0.7, y, -74.6), -PI / 2, 1.1)
		kit.prop("televisionVintage", Vector3(x1 - 0.6, y + 0.8, -74.6), -PI / 2, 0.9)
		kit.prop("loungeChair", Vector3(x1 - 2.0, y, -70.4), -2.4, 1.2)
		kit.solid(Vector3(x1 - 0.6, y + 0.4, -74.6), Vector3(0.8, 0.8, 1.6))
		n.board(s, i, Vector3(x0 + 0.16, y + 2.2, -75.0), PI / 2, 2.0)
		kit.food(["soda-bottle", "cup-coffee", "plate-dinner"][i % 3], Vector3(x1 - 0.7, y + 0.8, -73.8), 0.0, 0.5)
		for k in 2:      # an open case on the floor
			B.add_detail(s.root, "Case", Vector3(x0 + 3.9, y + 0.1 + k * 0.28, -70.2 - k * 0.3), Vector3(0.9, 0.12, 0.6), cloth, Vector3(-k * 1.2, 0, 0))
		B.add_arena_fill(s.root, Vector3(x0 + 4.2, y + 2.7, -73.5), Color(1.0, 0.82, 0.62), 7.0)
		if i != 2:
			person(s, crowd, rng, ["phone", "idle", "idle", "dance", "idle"][i], Vector3(x0 + 4.4, y + 0.015, -73.0), [0.6, 2.0, 0.0, PI, -1.2][i])
	for x in [-104.0, -91.0, -78.0]:
		s.trim(x - 1.4, x + 1.4, -63.3, -63.1, top - 0.08, top, lit)
	# Housekeeping's trolley and an ice machine.
	s.box(-96.6, -95.2, -65.6, -64.8, y + 0.2, y + 1.1, D.iron(s, Color("8b95a1")))
	for k in 3:
		s.trim(-96.5 + k * 0.45, -96.1 + k * 0.45, -65.5, -64.9, y + 1.1, y + 1.3, cream)
	person(s, crowd, rng, "work", Vector3(-94.4, y + 0.02, -65.0), PI / 2)
	s.box(-70.6, -69.4, -65.4, -64.0, y, y + 1.9, n.stucco(s, Color("7fd6cc")))
	Places.say(s, "ICE", Vector3(-70.65, y + 1.5, -64.7), -PI / 2, 0.4, Color("ffffff"))
	person(s, crowd, rng, "walk", Vector3(-111, y + 0.02, -62.4), 0.0, {"b": Vector3(-72, y + 0.02, -62.4), "speed": 0.8})
	n.path(s, [Vector3(-91, 5.2, -42), Vector3(-104, 5.2, -50), Vector3(-104, 5.2, -63), Vector3(-91, 5.2, -63), Vector3(-78, 5.2, -63), Vector3(-78, 5.2, -50), Vector3(-91, 5.2, -42)])
	for i in 5:
		var x := -112.6 + i * 8.64 + 6.4
		n.path(s, [Vector3(-104 if i < 1 else (-91.0 if i < 3 else -78.0), 5.2, -63), Vector3(x, 5.2, -63.8), Vector3(x - 0.8, 5.2, -70.5)])
	s.pickups.append({"kind": "nailer", "pos": Vector3(-91.4, 5.8, -70.0), "fixed": true})
	# One within reach of each place the ring road drops people.
	for p: Array in [["laser", -242.7, 0], ["shotgun", 30.7, 122], ["lightning", -36, -66], ["grenade", 246.8, 27]]:
		s.pickups.append({"kind": p[0], "pos": Vector3(p[1], 1.0, p[2]), "fixed": true})
	s.pickups.append({"kind": "arc", "pos": Vector3(181, 6.0, -83), "fixed": true})
	# Azure's two blades.
	var white: StandardMaterial3D = n.stucco(s, Color("e8ecf6"))
	var tile: StandardMaterial3D = D.tex(s, "res://art/neon/mosaic.png", Color("ffffff"), 3.0)
	for b in 2:
		var x0: float = [14.0, 44.0][b]
		var x1 := x0 + 14.0
		B.add_wall(s.root, "BladeFront", "z", -62.4, -62.0, x0, x1, y, top, [{"lo": x0 + 5.0, "hi": x0 + 9.0, "top": y + 2.7}], white)
		s.box(x0, x1, -82, -81.6, y, top, white)
		for x in [x0, x1 - 0.4]:
			s.box(x, x + 0.4, -81.6, -62.4, y, top, white)
		s.trim(x0 + 0.4, x1 - 0.4, -81.6, -62.4, y, y + 0.02, tile if b == 0 else n.planks(s))
		B.add_arena_fill(s.root, Vector3(x0 + 7, y + 2.7, -68), Color(0.6, 0.9, 1.0) if b == 0 else Color(1.0, 0.84, 0.64), 9.0)
		B.add_arena_fill(s.root, Vector3(x0 + 7, y + 2.7, -77), Color(0.6, 0.9, 1.0) if b == 0 else Color(1.0, 0.84, 0.64), 9.0)
		Places.say(s, ["SPA", "BREAKFAST ROOM"][b], Vector3(x0 + 7, y + 2.95, -61.95), 0.0, 0.42, Color("fff6d8"))
		n.path(s, [Vector3(36, 5.2, -28), Vector3(23.4 if b == 0 else 48.8, 5.2, -36), Vector3(23.4 if b == 0 else 48.8, 5.2, -50), Vector3(x0 + 7, 5.2, -58), Vector3(x0 + 7, 5.2, -70)])
	# The spa: a plunge pool on the tiles, loungers, towels, a steam screen.
	s.trim(16, 26, -80, -73, y + 0.02, y + 0.08, s.m(Color("2fc4d6"), 0.2, 0.06, 0.45))
	for edge: Array in [[15.6, 26.4, -80.4, -80.0], [15.6, 26.4, -73.0, -72.6], [15.6, 16.0, -80.0, -73.0], [26.0, 26.4, -80.0, -73.0]]:
		s.box(edge[0], edge[1], edge[2], edge[3], y, y + 0.3, white)
	for k in 3:
		s.trim(15.0 , 16.0, -71.0 + k * 2.6, -69.2 + k * 2.6, y + 0.3, y + 0.42, white)
		s.trim(14.6, 15.0, -71.0 + k * 2.6, -69.2 + k * 2.6, y + 0.3, y + 1.1, white)
		s.box(14.5, 16.0, -70.9 + k * 2.6, -69.3 + k * 2.6, y, y + 0.3, n.planks(s))
		for j in 3:
			s.trim(26.9, 27.5, -71.0 + k * 1.2, -70.1 + k * 1.2, y + 0.9 + j * 0.16, y + 1.03 + j * 0.16, [cream, pink][(j + k) % 2])
	s.box(26.8, 27.6, -71.4, -67.2, y, y + 0.88, n.planks(s))
	person(s, crowd, rng, "idle", Vector3(20, y + 0.02, -70.8), 0.0)
	person(s, crowd, rng, "work", Vector3(25.8, y + 0.02, -69.4), -PI / 2)
	person(s, crowd, rng, "idle", Vector3(22.4, y + 0.08, -77.0), 1.2)
	# Breakfast: a buffet along the back, tables in the light.
	s.box(46, 56, -81.0, -80.0, y, y + 1.0, n.planks(s))
	s.trim(45.9, 56.1, -81.1, -79.9, y + 1.0, y + 1.06, cream)
	for k in 12:
		kit.food(["orange", "loaf", "pineapple", "plate-dinner", "watermelon", "cup-coffee"][k % 6], Vector3(46.6 + k * 0.8, y + 1.06, -80.5), k, 0.7)
	person(s, crowd, rng, "work", Vector3(50.0, y + 0.02, -78.8), PI)
	for k in 6:
		var at := Vector3(47.0 + (k % 2) * 7.6, y, -76.0 + (k / 2) * 4.6)
		kit.prop("tableRound", at, 0.0)
		kit.solid(at + Vector3.UP * 0.4, Vector3(1.0, 0.8, 1.0))
		kit.food("cup-coffee", at + Vector3(0.2, 0.75, 0), 0.0, 0.42)
		for d in [-1.0, 1.0]:
			kit.prop("chair", at + Vector3(d * 1.15, 0, 0), d * -PI / 2)
			if (k + int(d)) % 3 != 0:
				crowd.sit(Places.face(rng, rng.randf() < 0.5, false), at + Vector3(d * 1.15, 0.53, 0), d * PI / 2, true, 0.53)
	s.pickups.append({"kind": "health", "pos": Vector3(51, 5.8, -65.5), "fixed": true})

# ---------------------------------------------------------------- the aquarium
static func aquarium(s, kit, crowd) -> void:
	var rng := North.rngs(7302)
	var n := N()
	var frame: StandardMaterial3D = n.stucco(s, Color("e8ecf6"))
	var deep: StandardMaterial3D = n.stucco(s, Color("1f4a78"))
	var steel: StandardMaterial3D = D.iron(s, Color("8b95a1"))
	var cyan: StandardMaterial3D = n.glow(s, Color("4ff0dd"), 2.2)
	# Boards to read, on stands along the glass, each about what is behind it.
	var facts := [["REEF SHARK", "SLEEPS WITH ITS EYES OPEN"], ["SPOTTED RAY", "HAS NO BONES AT ALL"], ["YELLOW TANG", "KEEPS THE CORAL CLEAN"], ["OLD MOTHER", "IN THIS TANK SINCE 1961"], ["UNNAMED", "IT ARRIVED BY ITSELF"]]
	for i in 5:
		var x := 26.0 + i * 18.0
		s.box(x - 0.08, x + 0.08, 31.4, 31.56, 0, 1.0, steel)
		var face := B.add_detail(s.root, "Sign", Vector3(x, 1.15, 31.5), Vector3(1.9, 0.06, 0.8), deep, Vector3(0.6, 0, 0))
		face.name = "FactBoard"
		B.add_detail(s.root, "SignRim", Vector3(x, 1.12, 31.5), Vector3(2.0, 0.05, 0.9), frame, Vector3(0.6, 0, 0))
		# Lettering overhead on the frame, where it can be read from the bench.
		Places.say(s, facts[i][0], Vector3(x, 6.95, 30.25), 0.0, 0.62, Color("8affea"))
		Places.say(s, facts[i][1], Vector3(x, 6.3, 30.25), 0.0, 0.34, Color("fff6d8"))
		for k in 2 + i % 2:
			person(s, crowd, rng, ["idle", "phone", "idle"][(i + k) % 3], Vector3(x - 1.8 + k * 1.7, 0, 32.9 + 0.3 * (k % 2)), rng.randf_range(-0.3, 0.3))
	# Watchers in the tunnel and round the column tanks.
	for spot: Array in [[40.0, 48.3, 0.0], [47.0, 55.7, PI], [66.0, 48.3, 0.2], [74.0, 55.7, PI - 0.3], [97.0, 38.6, PI / 2], [101.6, 38.0, -PI / 2], [96.8, 55.4, PI / 2], [108.4, 57.6, 0.5]]:
		person(s, crowd, rng, "idle", Vector3(spot[0], 0, spot[1]), spot[2])
	# The touch pool, in the south west hall.
	load("res://vault/neon_blocks.gd").round_solid(s, 30, 76, 3.4, 0, 0.75, frame)
	B.add_detail_cylinder(s.root, "Water", Vector3(30, 0.76, 76), 3.0, 3.0, 0.03, s.m(Color("2fc4d6"), 0.2, 0.06, 0.4))
	for i in 9:
		var a := i * 2.1
		B.add_detail_cylinder(s.root, "Star", Vector3(30 + sin(a) * (0.8 + i * 0.22), 0.79, 76 + cos(a) * (0.8 + i * 0.22)), 0.22, 0.26, 0.05, s.m([Color("ff8a5c"), Color("b98cff"), Color("ffd94a")][i % 3], 0, 0.6, 0.2))
	Places.say(s, "TOUCH POOL  TWO FINGERS ONLY", Vector3(30, 3.0, 87.1), PI, 0.5, Color("8affea"))
	for i in 4:
		var a := i * 1.5 + 0.6
		person(s, crowd, rng, "idle", Vector3(30 + sin(a) * 4.1, 0, 76 + cos(a) * 4.1), atan2(sin(a), cos(a)))
	# Turnstiles, the queue, and the shop full of soft fish.
	for x in [58.0, 60.6, 67.4, 70.0]:
		s.box(x - 0.15, x + 0.15, 78.8, 80.2, 0, 1.05, steel)
		s.trim(x - 0.18, x + 0.18, 78.8, 80.2, 1.05, 1.1, cyan)
		for k in 3:
			var a := TAU * k / 3.0
			B.add_detail(s.root, "Arm", Vector3(x + 0.35, 0.85 + sin(a) * 0.22, 79.5 + cos(a) * 0.22), Vector3(0.7, 0.05, 0.05), steel)
	for i in 4:
		person(s, crowd, rng, ["idle", "phone", "idle", "idle"][i], Vector3(68.7 + 0.15 * (i % 2), 0, 81.4 + i * 1.15), 0.0)
	person(s, crowd, rng, "work", Vector3(68, 0, 72.4), PI)
	s.box(84, 84.3, 78, 87.2, 0, 3.4, deep)
	s.box(84.3, 100, 78, 78.3, 0, 3.4, deep)
	Places.say(s, "TAKE SOMETHING HOME", Vector3(92, 3.0, 77.95), PI, 0.5, Color("ffd36b"))
	Places.say(s, "GIFT SHOP", Vector3(92, 3.0, 78.35), 0.0, 0.6, Color("ffd36b"))
	for row in 2:
		s.box(86 + row * 5.0, 90 + row * 5.0, 81.4, 82.4, 0, 0.9, frame)
		for shelf in 2:
			s.trim(86 + row * 5.0, 90 + row * 5.0, 81.5, 82.3, 1.4 + shelf * 0.5, 1.45 + shelf * 0.5, frame)
		for k in 21:
			var at := Vector3(86.3 + row * 5.0 + (k % 7) * 0.56, [1.05, 1.58, 2.08][k / 7], 81.9)
			var toy := B.add_detail_cylinder(s.root, "SoftFish", at, 0.05, 0.17, 0.42, s.m([Color("ff8a5c"), Color("4fc3d9"), Color("ffd94a"), Color("ff6fb8")][(k * 3 + row) % 4], 0, 1), Vector3(0, 0, PI / 2))
			toy.name = "SoftFish"
	s.box(97.4, 98.4, 81, 85, 0, 1.05, frame)
	person(s, crowd, rng, "work", Vector3(99.2, 0, 83), PI / 2)
	person(s, crowd, rng, "idle", Vector3(88.0, 0, 83.6), 0.0)
	B.add_arena_fill(s.root, Vector3(92, 3.2, 83), Color(1.0, 0.86, 0.66), 9.0)
	# The pump room at the north east: filters, valves, a gantry over the great tank.
	for i in 3:
		B.add_detail_cylinder(s.root, "Filter", Vector3(110.4, 1.6, 34.5 + i * 2.5), 0.9, 0.9, 3.0, n.stucco(s, Color("7fb0c8")))
		B.add_detail_cylinder(s.root, "Dome", Vector3(110.4, 3.3, 34.5 + i * 2.5), 0.3, 0.9, 0.4, steel)
		B.add_detail_cylinder(s.root, "Gauge", Vector3(109.46, 1.9, 34.5 + i * 2.5), 0.2, 0.2, 0.05, frame, Vector3(0, 0, PI / 2))
		kit.solid(Vector3(110.4, 1.6, 34.5 + i * 2.5), Vector3(1.6, 3.2, 1.6))
	person(s, crowd, rng, "work", Vector3(108.4, 0, 36.6), -PI / 2)
	s.trim(18, 108, 22.6, 23.6, 6.9, 7.0, steel)
	for z in [22.6, 23.6]:
		s.trim(18, 108, z - 0.03, z + 0.03, 7.9, 7.96, steel)
		for i in 16:
			s.trim(18.0 + i * 6.0, 18.06 + i * 6.0, z - 0.03, z + 0.03, 7.0, 7.9, steel)
	for i in 7:
		s.trim(21.0 + i * 14.0, 21.1 + i * 14.0, 23.05, 23.15, 7.0, 12.0, steel)
	# Kelp swaying up the back of the great tank, and shafts of light down through it.
	for i in 40:
		var x := 19.5 + i * 2.2
		var tall := rng.randf_range(2.4, 5.0)
		B.add_detail(s.root, "Kelp", Vector3(x, 0.3 + tall * 0.5, 16.9 + 0.5 * sin(i * 1.9)), Vector3(0.22, tall, 0.05), s.m(Color("3f8a5a").lerp(Color("7aa84a"), rng.randf()), 0, 0.8, 0.25), Vector3(0, i * 0.7, 0.08 * sin(i)))
	for i in 3:
		B.add_arena_fill(s.root, Vector3(34.0 + i * 29.0, 4.4, 23), Color(0.25, 0.75, 1.0), 13.0)

# ---------------------------------------------------------------- the seafront
static func lounger(s, crowd, rng, at: Vector3, yaw: float, cloth: StandardMaterial3D, taken: bool) -> void:
	var f := Transform3D(Basis(Vector3.UP, yaw), at)
	var wood: StandardMaterial3D = N().planks(s)
	Club.put(s, f, Vector3(0, 0.3, 0), Vector3(0.75, 0.08, 1.9), wood, true)
	Club.put(s, f, Vector3(0, 0.36, 0), Vector3(0.68, 0.06, 1.85), cloth)
	for d in [-0.8, 0.8]:
		Club.put(s, f, Vector3(0, 0.13, d), Vector3(0.7, 0.26, 0.07), wood)
	var back := B.add_detail(s.root, "Back", f * Vector3(0, 0.62, -1.1), Vector3(0.72, 0.8, 0.08), cloth)
	back.basis = f.basis * Basis(Vector3.RIGHT, -0.6)
	if taken:
		Club.sitter(crowd, rng, f, Vector3(0.38, 0, 0.3), Vector3.RIGHT, 0.39, rng.randf() < 0.5)

static func seaside(s, kit, crowd) -> void:
	var rng := North.rngs(7303)
	var n := N()
	var cream: StandardMaterial3D = n.stucco(s, Color("fff1e4"))
	var wood: StandardMaterial3D = n.planks(s)
	var iron: StandardMaterial3D = D.iron(s, Color("5b6578"))
	var tints := [Color("ff8fa8"), Color("7fd6cc"), Color("ffc27a"), Color("b9a3e8"), Color("8fc0f0")]
	# Loungers in pairs under the umbrellas' line.
	var spots := [-262.0, -234.0, -204.0, -176.0, -146.0, 26.0, 48.0, 246.0, 268.0]
	for i in spots.size():
		for k in 3:
			var x: float = spots[i] - 3.0 + k * 1.6
			lounger(s, crowd, rng, Vector3(x, n.beach_height(x, 134.0), 134.0), 0.0, n.stucco(s, tints[(i + k) % 5]), (i + k) % 3 == 0)
		var y: float = n.beach_height(0, 142.0)
		if i % 2 == 0:
			for k in 3:
				person(s, crowd, rng, ["idle", "dance", "idle"][k], Vector3(spots[i] + k * 1.4, n.beach_height(0, 141.0 + k), 141.0 + k), rng.randf() * TAU)
	for k in 5:
		var x := -250.0 + k * 40.0 if k < 3 else 22.0 + (k - 3) * 14.0
		person(s, crowd, rng, "walk", Vector3(x, -0.6, 144.0), 0.0, {"b": Vector3(x + 22.0, -0.6, 144.0), "speed": 0.8})
	# Volleyball, with a game on.
	for z in [130.6, 139.4]:
		s.box(-22.06, -21.94, z - 0.06, z + 0.06, -0.4, 2.6, cream)
	for k in 8:
		s.trim(-22.02, -21.98, 130.6, 139.4, 1.5 + k * 0.14, 1.52 + k * 0.14, s.m(Color("20242c"), 0, 0.9))
	s.trim(-22.04, -21.96, 130.6, 139.4, 2.5, 2.62, n.glow(s, Color("ffd36b"), 0.6))
	for i in 6:
		var x := -22.0 + (3.0 + (i % 3) * 1.8) * (1.0 if i < 3 else -1.0)
		var z := 132.6 + (i % 3) * 2.3
		person(s, crowd, rng, "dance" if i % 3 == 0 else "idle", Vector3(x, n.beach_height(x, z), z), PI / 2 if x > -22.0 else -PI / 2)
	# Boards and paddles for hire, and a kiosk each for ices, noodles and hats, along the boardwalk.
	var kiosks := [[-250.0, "SHELL CONES"], [-142.0, "PADDLE HIRE"], [-62.0, "NOODLE WAVE"], [38.0, "SUN HATS"], [226.0, "CRAB SHACK"]]
	for i in kiosks.size():
		var x: float = kiosks[i][0]
		var tint: StandardMaterial3D = n.stucco(s, tints[i])
		s.box(x - 2.2, x + 2.2, 126.4, 126.6, 0.04, 2.7, tint)
		for d in [-2.2, 2.0]:
			s.box(x + d, x + d + 0.2, 124.6, 126.4, 0.04, 2.7, tint)
		s.box(x - 2.2, x + 2.2, 124.4, 124.9, 0.04, 1.08, wood)
		s.box(x - 2.6, x + 2.6, 123.9, 127.0, 2.7, 2.9, cream)
		for k in 7:
			B.add_detail(s.root, "Stripe", Vector3(x - 2.1 + k * 0.7, 2.55, 123.7), Vector3(0.7, 0.05, 1.1), tint if k % 2 else cream, Vector3(-0.3, 0, 0))
		Places.say(s, kiosks[i][1], Vector3(x, 3.25, 123.9), PI, 0.5, Color("fff6d8"))
		s.trim(x - 2.6, x + 2.6, 123.85, 123.92, 2.7, 2.9, n.glow(s, Color("ffb648"), 1.6))
		person(s, crowd, rng, "work", Vector3(x, 0.04, 125.7), 0.0)
		for k in 2 + i % 2:
			person(s, crowd, rng, ["idle", "phone"][k % 2], Vector3(x - 0.6 + 0.2 * k, 0.04, 123.0 - k * 1.1), PI)
		for k in 6:
			if i in [0, 2, 4]:
				kit.food([["soda-can", "pineapple"], ["bowl-soup", "bowl-broth"], ["fish", "orange"]][i / 2][k % 2], Vector3(x - 1.8 + k * 0.7, 1.08, 124.65), k, 0.55)
			elif i == 1:
				B.add_detail_cylinder(s.root, "Board", Vector3(x + 3.2 + k * 0.6, 1.3, 126.2), 0.05, 0.32, 2.5, s.m(tints[k % 5], 0.1, 0.3), Vector3(0.14, 0, 0))
			else:
				B.add_detail_cylinder(s.root, "Hat", Vector3(x - 1.8 + k * 0.7, 1.14, 124.65), 0.26, 0.28, 0.03, s.m(tints[k % 5], 0, 1))
				B.add_detail_cylinder(s.root, "Crown", Vector3(x - 1.8 + k * 0.7, 1.21, 124.65), 0.11, 0.14, 0.13, s.m(tints[k % 5], 0, 1))
		if i in [0, 2, 4]:
			for d in [-5.4, 5.4]:
				North.parasol(s, kit, crowd, rng, Vector3(x + d, 0.04, 125.6), tint, 2 if d < 0.0 else 1)
	# People on the boardwalk's rail and in knots, talking.
	for k in 9:
		var x := -262.0 + k * 62.0
		if absf(x + 102.0) < 9.0:
			continue
		for j in 2 + k % 2:
			var a := j * 2.2 + k
			person(s, crowd, rng, "idle", Vector3(x + sin(a) * 0.9, 0.04, 121.6 + cos(a) * 0.9), atan2(sin(a), cos(a)))
	# Guards up on their towers, rings and floats on the rails.
	for x in [-222.0, -160.0, 14.0, 252.0]:
		person(s, crowd, rng, "idle", Vector3(x - 1.5, 2.9, 139.6), PI)
		for k in 10:
			var a := TAU * k / 10.0
			B.add_detail(s.root, "Ring", Vector3(x + 1.68, 3.9 + sin(a) * 0.32, 141.9 + cos(a) * 0.32), Vector3(0.1, 0.1, 0.22), s.m(Color("ff5a3c") if k % 5 < 3 else Color("fff6e8"), 0, 0.6), Vector3(-a, 0, 0))
	# The marina at work: a slip crane, stacked hulls, pots and nets, a chandler's counter, people.
	s.box(70.6, 71.4, 132.6, 133.4, 0.05, 6.4, n.stucco(s, Color("ffc27a")))
	n.truss(s, Vector3(71, 6.0, 133), Vector3(71, 7.6, 146.5), 0.45, n.stucco(s, Color("ffc27a")))
	n.truss(s, Vector3(71, 6.4, 133), Vector3(71, 3.4, 130), 0.3, n.stucco(s, Color("ffc27a")))
	s.trim(70.97, 71.03, 146.0, 146.06, 3.4, 7.4, iron)
	s.box(70.2, 71.8, 145.6, 146.5, 2.9, 3.4, iron)
	for i in 6:
		var at := Vector3(122.0 + (i % 3) * 1.5, 0.05, 131.6 + (i / 3) * 0.0)
		B.add_detail_cylinder(s.root, "Pot", at + Vector3.UP * (0.35 + (i / 3) * 0.7), 0.55, 0.6, 0.65, s.m(Color("8a5a3a"), 0, 1))
	kit.solid(Vector3(123.5, 0.75, 131.6), Vector3(4.2, 1.4, 1.2))
	s.box(199, 200, 131, 137, 0.05, 1.1, wood)
	s.box(203.4, 203.8, 130, 138, 0.05, 3.0, n.stucco(s, Color("8fc0f0")))
	s.box(198.4, 204, 129.8, 138.2, 3.0, 3.2, cream)
	for z in [130.0, 137.8]:
		s.box(198.6, 198.8, z, z + 0.2, 0.05, 3.0, cream)
	for k in 12:
		B.add_detail_cylinder(s.root, "Float", Vector3(203.3, 1.0 + (k / 6) * 0.9, 130.8 + (k % 6) * 1.25), 0.2, 0.2, 0.4, s.m([Color("ff5a3c"), Color("ffd94a"), Color("fff6e8")][k % 3], 0, 0.6))
	Places.say(s, "CHANDLER  ROPE PAINT CHARTS", Vector3(198.3, 2.7, 134), -PI / 2, 0.4, Color("fff6d8"))
	person(s, crowd, rng, "work", Vector3(201.4, 0.05, 134), PI / 2)
	person(s, crowd, rng, "idle", Vector3(198.0, 0.05, 133.2), -PI / 2)
	for spot: Array in [[86.6, 158.0, -PI / 2, "work"], [82.2, 176.0, PI / 2, "idle"], [147.0, 172.0, PI / 2, "work"], [152.2, 190.0, -PI / 2, "phone"], [210.0, 162.0, PI / 2, "idle"], [214.6, 188.0, -PI / 2, "work"], [118.0, 213.0, PI, "idle"], [119.4, 213.0, PI, "idle"], [92.0, 133.0, 0.4, "phone"], [160.0, 131.0, 2.0, "idle"], [161.2, 131.6, -1.4, "idle"]]:
		person(s, crowd, rng, spot[3], Vector3(spot[0], 0.05, spot[1]), spot[2])
	# The harbour restaurant's kitchen and its regulars.
	s.box(172, 186, 151.0, 151.9, 0.05, 1.1, wood)
	kit.prop("kitchenStove", Vector3(164.0, 0.05, 151.3), 0.0, 1.2)
	kit.prop("kitchenFridge", Vector3(165.6, 0.05, 151.3), 0.0, 1.3)
	kit.prop("kitchenSink", Vector3(167.2, 0.05, 151.3), 0.0, 1.2)
	for k in 7:
		kit.food(["fish", "pot-stew", "plate-dinner", "soda-bottle"][k % 4], Vector3(173.0 + k * 2.0, 1.1, 151.4), k, 0.7)
	for x in [168.15, 172.85, 185.15, 189.85]:
		crowd.sit(Places.face(rng, int(x) % 2 == 0, false), Vector3(x, 0.58, 164), PI / 2 if int(x) in [168, 185] else -PI / 2, true, 0.53)
	person(s, crowd, rng, "work", Vector3(180.0, 0.05, 158.2), 0.6)
	# The ferry hall: timetable, ticket window, vending, luggage and those who wait on it.
	s.trim(-137.45, -137.35, 147, 152.6, 1.2, 3.6, s.m(Color("12151f")))
	for k in 5:
		Places.say(s, ["LAST LIGHT   19:40  BOARDING", "LAST LIGHT   21:10", "NIGHT BOAT   23:55", "NIGHT BOAT   23:55  AGAIN", "RETURNS      --"][k], Vector3(-137.3, 3.25 - k * 0.42, 149.8), PI / 2, 0.24, Color("ffc46a"))
	Places.say(s, "TICKETS", Vector3(-134.5, 2.2, 165.9), PI, 0.5, Color("ffffff"))
	for k in 3:
		s.box(-137.4, -136.6, 142.0 + k * 1.3, 143.1 + k * 1.3, 0.05, 1.95, n.stucco(s, tints[k]))
		s.trim(-136.6, -136.56, 142.15 + k * 1.3, 142.75 + k * 1.3, 0.8, 1.7, n.glow(s, tints[k], 1.4))
	for k in 5:
		person(s, crowd, rng, ["idle", "phone", "idle", "idle", "phone"][k], Vector3(-134.4 + 0.2 * (k % 2), 0.05, 162.4 - k * 1.15), PI)
	for k in 8:
		var at := Vector3(-126.0 + (k % 2) * 1.0, 0.05, 144.5 + (k / 2) * 6.0)
		B.add_detail(s.root, "Luggage", at + Vector3.UP * 0.34, Vector3(0.45, 0.68, 0.28), s.m(tints[k % 5].darkened(0.3), 0, 0.7), Vector3(0, k, 0))
	for k in 3:
		North.seated_bench(s, kit, crowd, rng, Vector3(-126.0, 0.05, 147.6 + k * 6.0), PI / 2 if k % 2 else -PI / 2, 2)
	for k in 4:
		person(s, crowd, rng, "idle" if k % 2 else "phone", Vector3(-101.0 + (k % 2) * 1.2, 0.05, 172.0 + k * 1.3), PI)

# Who is out when. Set last, from where each of them is: the beach empties at dusk and in the rain, the
# diners come out at noon, the dance floor fills after eight, and wet nights fill the halls.
static func hours(crowd) -> void:
	for p in crowd.people:
		var at: Vector3 = p.home
		var roll: int = (p.number * 7) % 10
		if p.role == "work" and at.z < 126.0:
			continue
		if at.x < -134.0 and at.x > -213.0 and at.z > 14.0 and at.z < 88.5:
			if roll < 4:
				p.hours = Vector2(20, 6)
		elif at.z > 128.0 and not (at.x > -139.0 and at.x < -110.0) and at.y < 2.0 and not (at.x > 160.0 and at.x < 198.0):
			p.hours = Vector2(7 + roll % 3, 20 + roll % 3)
			p.fair = true
		elif at.z > 116.0 and at.z < 128.0:
			if roll < 6:
				p.hours = Vector2(7, 23)
			p.fair = roll % 2 == 0
		elif absf(at.x) > 243.0 or (at.z < -141.0 and at.x < -134.0):
			if roll < 7:
				p.hours = Vector2(6 + roll % 3, 21)
			p.fair = true
		elif at.x > -118.0 and at.x < -9.0 and at.z > 14.0 and at.z < 88.0:
			if roll < 5:
				p.hours = Vector2(11, 1)
		elif at.x > 14.0 and at.x < 113.0 and at.z > 14.0 and at.z < 88.0:
			if roll < 6:
				p.hours = Vector2(9, 22)
		elif roll == 3:
			p.hours = Vector2(6, 22)
