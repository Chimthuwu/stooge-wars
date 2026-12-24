extends RefCounted
# The finish on Neon Shores: patterned pavements and their furniture, what the hotels have indoors,
# the club's street side, shop ceilings, and the paint on the back walls.

const B := preload("res://arena_builder.gd")
const D := preload("res://vault/kickflip_district.gd")
const Places := preload("res://vault/kickflip_places.gd")
const Graffiti := preload("res://graffiti.gd")

static func N() -> GDScript:
	return load("res://vault/neon_shores.gd")

# ---------------------------------------------------------------- the pavements
static func pavements(s, kit, crowd) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6412
	var n := N()
	var wave: StandardMaterial3D = D.tex(s, "res://art/neon/promenade.png", Color("e9ddd6"), 3.4)
	var blocks := [[-212.0, -133.5], [-116.8, -10.0], [10.0, 116.8], [133.5, 212.0]]
	for span: Array in blocks:
		s.trim(span[0], span[1], 9.7, 13.9, 0.006, 0.02, wave)
		s.trim(span[0], span[1], 88.5, 91.8, 0.006, 0.02, wave)
		if span[0] > -200.0:
			s.trim(span[0], span[1], -13.9, -9.7, 0.006, 0.02, wave)
	for strip: Array in [[-134.8, -131.4], [-118.6, -117.1], [-11.6, -8.4], [8.4, 11.6], [115.2, 118.6], [131.4, 134.8]]:
		s.trim(strip[0], strip[1], 14.0, 88.4, 0.006, 0.02, wave)
		if strip[0] > -130.0:
			s.trim(strip[0], strip[1], -88.0, -14.0, 0.006, 0.02, wave)
	# Drains at the kerb, covers in the road.
	var iron: StandardMaterial3D = s.m(Color("2c2f36"), 0.5, 0.6)
	for x in range(-204, 210, 31):
		for z in [-8.7, 8.7]:
			s.trim(x, x + 1.4, z - 0.25, z + 0.25, 0.05, 0.062, iron)
			for k in 5:
				s.trim(x + 0.15 + k * 0.25, x + 0.25 + k * 0.25, z - 0.2, z + 0.2, 0.062, 0.068, s.m(Color("08090b")))
		B.add_detail_cylinder(s.root, "Cover", Vector3(x + 12.0, 0.052, 3.6), 0.42, 0.42, 0.02, iron)
	# Things to walk round, kept to the wall side and clear of every door.
	var shell: StandardMaterial3D = n.stucco(s, Color("fff1e4"))
	var steel: StandardMaterial3D = D.iron(s, Color("6b7788"))
	var i := 0
	var spots: Array = []
	for k in 7:
		if k > 0 and k < 6:
			spots.append(Vector3(-117.0 + k * 17.8, 0, 13.2))
	for x in [-104.0, -76.0, -52.0, -22.0, 22.0, 52.0, 76.0, 104.0]:
		spots.append(Vector3(x, 0, -13.2))
	for x in [22.0, 34.0, 48.0, 62.0, 78.0, 96.0, 140.0, 186.0, 200.0]:
		spots.append(Vector3(x, 0, 13.0))
	for at: Vector3 in spots:
		match i % 4:
			0:      # a planter
				s.box(at.x - 1.3, at.x + 1.3, at.z - 0.4, at.z + 0.4, 0, 0.6, shell)
				s.trim(at.x - 1.15, at.x + 1.15, at.z - 0.28, at.z + 0.28, 0.6, 0.62, s.m(Color("4a3526"), 0.0, 1.0))
				for d in [-0.8, 0.0, 0.8]:
					kit._place("res://art/neon/nature/%s.glb" % ["plant_bush", "flower_redA", "plant_bushLarge"][int(d + 1.0)], at + Vector3(d, 0.6, 0), d * 5.0, 1.6)
			1:      # a bin and a pair of news boxes
				B.add_detail_cylinder(s.root, "Bin", at + Vector3(0.9, 0.5, 0), 0.32, 0.28, 1.0, steel)
				B.add_detail_cylinder(s.root, "Lid", at + Vector3(0.9, 1.05, 0), 0.2, 0.36, 0.12, iron)
				for k in 2:
					var tint: Color = [Color("e2574c"), Color("2f8fb0"), Color("e0a53a")][(i + k) % 3]
					s.box(at.x - 1.0 + k * 0.62, at.x - 0.45 + k * 0.62, at.z - 0.25, at.z + 0.25, 0.25, 1.15, s.m(tint, 0.1, 0.5))
					s.trim(at.x - 0.94 + k * 0.62, at.x - 0.51 + k * 0.62, at.z - 0.27, at.z + 0.27, 0.65, 1.05, s.m(Color("1c2a44"), 0.7, 0.15))
					s.trim(at.x - 0.76 + k * 0.62, at.x - 0.69 + k * 0.62, at.z - 0.04, at.z + 0.04, 0, 0.25, iron)
			2:
				Places.bench(s, kit, at, 0.0 if at.z < 0.0 else PI)
			3:      # a phone hood on a post, and a hydrant
				s.box(at.x - 0.06, at.x + 0.06, at.z - 0.06, at.z + 0.06, 0, 2.2, steel)
				s.trim(at.x - 0.45, at.x + 0.45, at.z - 0.3, at.z + 0.3, 2.1, 2.25, n.glow(s, Color("4ff0dd"), 1.4))
				for d in [-0.44, 0.41]:
					s.trim(at.x + d, at.x + d + 0.04, at.z - 0.28, at.z + 0.28, 1.0, 2.1, s.m(Color("8fe0ea"), 0.4, 0.15))
				s.trim(at.x - 0.2, at.x + 0.2, at.z - 0.1, at.z + 0.14, 1.05, 1.7, iron)
				B.add_detail_cylinder(s.root, "Hydrant", at + Vector3(1.5, 0.38, 0), 0.13, 0.16, 0.76, s.m(Color("d8463c"), 0.2, 0.5))
				s.trim(at.x + 1.26, at.x + 1.74, at.z - 0.08, at.z + 0.08, 0.42, 0.56, s.m(Color("d8463c"), 0.2, 0.5))
		i += 1

# ---------------------------------------------------------------- a hotel's ground floor
# What each podium has beyond its desk and sofas: a bar and a guest room in the back corners, lifts,
# panelled walls with pictures and lamps, a coffered ceiling, luggage, and people at the tables.
static func lobby(s, kit, crowd, rng: RandomNumberGenerator, i: int, x0: float, x1: float, tint: Color) -> void:
	var n := N()
	var mid := (x0 + x1) * 0.5
	var brass: StandardMaterial3D = s.m(Color("c39a52"), 0.7, 0.35)
	var panel: StandardMaterial3D = D.tex(s, "res://vault/sources/Pallet-Texture.png", tint.darkened(0.45), 2.0)
	var cream: StandardMaterial3D = n.stucco(s, Color("fbeadb"))
	var lamp: StandardMaterial3D = n.glow(s, Color("ffdca6"), 2.2)
	var dark: StandardMaterial3D = s.m(Color("1d1a22"), 0.3, 0.5)
	s.trim(x0 + 0.6, x1 - 0.6, -83.4, -20.6, 4.37, 4.4, D.tex(s, "res://art/neon/ceiling.png", Color("fff4e8"), 4.0))
	for z in [-75.0, -54.0, -45.0, -27.0]:
		s.trim(x0 + 0.6, x1 - 0.6, z - 0.2, z + 0.2, 4.12, 4.37, cream)
	# The runner up the middle gets a border.
	for d in [-1.0, 1.0]:
		s.trim(mid + d * 2.75 - 0.08, mid + d * 2.75 + 0.08, -60, -20.6, 0.04, 0.046, brass)
	for k in 9:
		B.add_detail(s.root, "Motif", Vector3(mid, 0.041, -57.5 + k * 4.2), Vector3(0.9, 0.006, 0.9), brass, Vector3(0, PI / 4, 0))
	# Side walls: panelling to waist height, a rail, wall lamps and pictures between them.
	for side in [-1.0, 1.0]:
		var wx: float = (x0 + 0.6) if side < 0 else (x1 - 0.6)
		for run: Array in [[-83.4, -40.2], [-33.8, -20.6]]:
			s.trim(wx, wx - side * 0.06, run[0], run[1], 0, 1.15, panel)
			s.trim(wx, wx - side * 0.1, run[0], run[1], 1.15, 1.25, brass)
			s.trim(wx, wx - side * 0.12, run[0], run[1], 4.0, 4.12, cream)
			var z: float = run[0] + 11.0
			while z < run[1] - 1.0:
				s.trim(wx, wx - side * 0.22, z - 0.12, z + 0.12, 2.3, 2.85, lamp)
				s.trim(wx, wx - side * 0.12, z - 0.2, z + 0.2, 2.15, 2.3, brass)
				z += 6.4
		for spot: Array in [[-49.0, 3.0], [-27.4, 3.0]]:
			s.trim(wx, wx - side * 0.07, spot[0] - 1.65, spot[0] + 1.65, 1.6, 3.35, brass)
			n.board(s, (i * 2 + int(side + 1.0) + int(spot[0])) % 6 if spot[0] > 0 else (i * 2 + int(side + 1.0)) % 6, Vector3(wx - side * 0.09, 2.48, spot[0]), -side * PI / 2, 3.1)
	# Lifts in the west wall.
	for z in [-60.5, -56.5]:
		var wx := x0 + 0.6
		s.trim(wx, wx + 0.14, z - 1.4, z + 1.4, 0, 3.1, brass)
		for d in [-1.0, 1.0]:
			s.trim(wx + 0.1, wx + 0.18, z + d * 0.6 - 0.56, z + d * 0.6 + 0.56, 0.04, 2.7, s.m(Color("b9bdc6"), 0.8, 0.3))
		s.trim(wx + 0.12, wx + 0.2, z - 0.35, z + 0.35, 2.78, 3.0, n.glow(s, Color("ff8a4c"), 1.8))
	Places.say(s, "LIFTS", Vector3(x0 + 0.85, 3.45, -58.5), PI / 2, 0.5, Color("ffe3b0"))
	# West corner: the lounge bar.
	var bx := x0 + 0.6
	s.box(bx + 3.2, bx + 4.0, -82.4, -74.0, 0, 1.12, panel)
	s.trim(bx + 3.0, bx + 4.2, -82.6, -73.8, 1.12, 1.2, brass)
	s.trim(bx, bx + 0.3, -82.4, -74.0, 1.3, 3.6, s.m(Color("2a2030"), 0.2, 0.5))
	for shelf in 3:
		s.trim(bx + 0.3, bx + 0.62, -82.2, -74.2, 1.5 + shelf * 0.65, 1.55 + shelf * 0.65, lamp if shelf == 0 else brass)
		for k in 10:
			kit.food(["soda-bottle", "bottle-ketchup", "soda-can", "soda-bottle"][(k + shelf) % 4], Vector3(bx + 0.46, 1.55 + shelf * 0.65, -81.8 + k * 0.8), k, 0.5)
	for k in 5:
		kit.prop("stoolBar", Vector3(bx + 5.0, 0, -81.6 + k * 1.7), 0.0, 0.8)
		if k % 2 == 0:
			kit.food("cup-coffee", Vector3(bx + 3.7, 1.2, -81.6 + k * 1.7), 0.0, 0.45)
	for k in 3:
		B.add_detail(s.root, "Cord", Vector3(bx + 3.6, 3.7, -81.0 + k * 2.8), Vector3(0.03, 1.3, 0.03), dark)
		B.add_detail_cylinder(s.root, "Pendant", Vector3(bx + 3.6, 2.95, -81.0 + k * 2.8), 0.1, 0.32, 0.3, lamp)
	Places.person(s, crowd, rng, "work", Vector3(bx + 2.0, 0, -78.0), PI / 2)
	# East corner: a guest room with its door open.
	var gx := x1 - 0.6
	s.box(gx - 10.0, gx - 9.8, -83.4, -74.0, 0, 4.12, cream)
	s.box(gx - 9.8, gx - 5.6, -74.2, -74.0, 0, 4.12, cream)
	s.box(gx - 4.0, gx, -74.2, -74.0, 0, 4.12, cream)
	s.box(gx - 5.6, gx - 4.0, -74.2, -74.0, 2.5, 4.12, cream)
	s.trim(gx - 9.8, gx, -83.4, -74.2, 0.017, 0.03, s.m(tint.darkened(0.35), 0.0, 0.95))
	s.trim(gx - 5.75, gx - 5.6, -74.3, -73.9, 0, 2.62, brass)
	s.trim(gx - 4.0, gx - 3.85, -74.3, -73.9, 0, 2.62, brass)
	Places.say(s, "ROOM 1%d" % (i + 1), Vector3(gx - 4.8, 2.85, -73.95), 0.0, 0.4, Color("ffe3b0"))
	kit.prop("bedSingle", Vector3(gx - 6.4, 0, -81.4), 0.0, 1.4)
	kit.solid(Vector3(gx - 6.4, 0.3, -81.4), Vector3(2.0, 0.6, 2.6))
	for d in [-1.9, 1.9]:
		kit.prop("sideTable", Vector3(gx - 6.4 + d, 0, -82.8), 0.0, 1.0)
		kit.prop("lampRoundFloor", Vector3(gx - 6.4 + d * 1.45, 0, -82.8), 0.0, 1.0)
	kit.prop("bookcaseClosedWide", Vector3(gx - 0.6, 0, -78.6), -PI / 2, 1.0)
	kit.prop("cabinetTelevision", Vector3(gx - 7.6, 0, -74.8), PI, 1.0)
	kit.prop("televisionVintage", Vector3(gx - 7.6, 0.5, -74.8), PI, 1.0)
	kit.prop("loungeChair", Vector3(gx - 1.6, 0, -75.6), PI * 0.8, 1.1)
	s.trim(gx - 8.4, gx - 4.4, -83.4, -83.32, 1.7, 3.5, brass)
	n.board(s, (i + 4) % 6, Vector3(gx - 6.4, 2.6, -83.29), 0.0, 3.4)
	B.add_arena_fill(s.root, Vector3(gx - 5.0, 3.2, -78.6), Color(1.0, 0.82, 0.64), 8.0)
	# A luggage trolley by the desk, and the bell.
	for d in [-0.5, 0.5]:
		B.add_detail(s.root, "Pole", Vector3(mid - 9.6 + d, 0.95, -69.4), Vector3(0.05, 1.7, 0.05), brass)
	s.box(mid - 10.3, mid - 8.9, -69.8, -69.0, 0.14, 0.24, brass)
	s.trim(mid - 10.15, mid - 9.05, -69.43, -69.37, 1.78, 1.84, brass)
	for bag: Array in [[-0.35, 0.0, 0.5, "7a3b46"], [0.25, 0.0, 0.7, "35506b"], [-0.3, 0.5, 0.35, "c9a35c"]]:
		B.add_detail(s.root, "Suitcase", Vector3(mid - 9.6 + bag[0], 0.24 + bag[1] + bag[2] * 0.5, -69.4), Vector3(0.52, bag[2], 0.6), s.m(Color(bag[3]), 0.1, 0.6))
	for d in [-1.0, 1.0]:
		for k in 4:
			B.add_detail_cylinder(s.root, "Post", Vector3(mid + 3.4 * d, 0.5, -68.6 + k * 1.8), 0.03, 0.03, 1.0, brass)
			B.add_detail_cylinder(s.root, "Foot", Vector3(mid + 3.4 * d, 0.03, -68.6 + k * 1.8), 0.2, 0.22, 0.05, brass)
			if k < 3:
				B.add_detail(s.root, "Rope", Vector3(mid + 3.4 * d, 0.86, -67.7 + k * 1.8), Vector3(0.05, 0.06, 1.75), s.m(Color("8a2440"), 0.0, 0.9))
	Places.person(s, crowd, rng, "idle", Vector3(mid + 1.8, 0, -68.9), 0.0)
	Places.person(s, crowd, rng, "phone", Vector3(bx + 2.6, 0, -58.5), -PI / 2)
	# Somebody at the tables on each side.
	for d in [-14.0, 14.0]:
		crowd.sit(Places.face(rng, rng.randf() < 0.5, false), Vector3(mid + d + 1.15, 0.53, -27.0), PI / 2, true, 0.53)
		if d > 0.0:
			crowd.sit(Places.face(rng, rng.randf() < 0.5, false), Vector3(mid + d - 1.15, 0.53, -27.0), -PI / 2, true, 0.53)

# ---------------------------------------------------------------- the club from the street
# Along a wall from `a` to `b`: a tube of light bent into a wave.
static func tube(s, a: Vector3, b: Vector3, swing: float, phase: float, mat: StandardMaterial3D) -> void:
	var count := int(a.distance_to(b) / 1.1)
	var last := a + Vector3.UP * sin(phase) * swing
	for k in range(1, count + 1):
		var t := float(k) / count
		var at := a.lerp(b, t) + Vector3.UP * sin(phase + t * count * 0.36) * swing
		var bit := B.add_detail(s.root, "Tube", (last + at) * 0.5, Vector3(0.13, 0.13, last.distance_to(at) + 0.06), mat)
		bit.basis = Basis.looking_at(at - last)
		last = at

static func club_front(s, kit) -> void:
	var n := N()
	var black: StandardMaterial3D = s.m(Color("1b1826"), 0.2, 0.7)
	var deep: StandardMaterial3D = n.stucco(s, Color("3c2662"))
	var steel: StandardMaterial3D = D.iron(s, Color("6a7280"))
	var pink: StandardMaterial3D = n.glow(s, Color("ff4fa0"), 2.4)
	var cyan: StandardMaterial3D = n.glow(s, Color("55e6ff"), 2.4)
	var amber: StandardMaterial3D = n.glow(s, Color("ffc46a"), 2.0)
	# West, along the ring road's long straight; east, on the side street.
	for side in [-1.0, 1.0]:
		var wx := -213.0 if side < 0 else -135.0
		for run: Array in [[14.0, 44.0], [58.0, 88.0]]:
			s.trim(wx, wx + side * 0.16, run[0], run[1], 0, 1.0, black)
			for k in 5:
				var z: float = run[0] + 0.4 + k * 7.3
				s.box(wx, wx + side * 0.5, z - 0.35, z + 0.35, 0, 11.6, deep)
				s.trim(wx + side * 0.5, wx + side * 0.56, z - 0.07, z + 0.07, 1.2, 10.6, pink if k % 2 else cyan)
		tube(s, Vector3(wx + side * 0.6, 9.4, 14.5), Vector3(wx + side * 0.6, 9.4, 87.5), 0.9, 0.0, pink)
		tube(s, Vector3(wx + side * 0.66, 9.0, 14.5), Vector3(wx + side * 0.66, 9.0, 87.5), 0.9, 1.6, cyan)
		s.trim(wx, wx + side * 0.7, 14.0, 88.0, 11.5, 11.95, black)
		# The side door: a canopy with a rim of bulbs.
		s.box(wx, wx + side * 3.2, 43.0, 59.0, 4.7, 5.1, black)
		s.trim(wx + side * 3.2, wx + side * 3.28, 43.0, 59.0, 4.75, 5.05, pink)
		for k in 16:
			B.add_detail(s.root, "Bulb", Vector3(wx + side * 3.0, 4.63, 43.5 + k), Vector3(0.16, 0.14, 0.16), amber)
		Places.say(s, "UNDERTOW", Vector3(wx + side * 0.3, 6.5, 51.0), side * PI / 2, 2.0, Color("ff7ad0"))
		# Bays: lit boards, a painted wall, a row of bills, and the plant that keeps it cool.
		n.board(s, 2, Vector3(wx + side * 0.1, 4.6, 26.2), side * PI / 2, 6.2)
		n.board(s, 5, Vector3(wx + side * 0.1, 4.6, 77.3), side * PI / 2, 6.2)
		for at: Array in [[26.2, "piece_slooma"], [77.3, "piece_chimi"]]:
			s.trim(wx, wx + side * 0.08, at[0] - 3.3, at[0] + 3.3, 2.85, 6.35, black)
		D.art(s, "piece_slooma" if side < 0 else "piece_dixon", Vector3(wx + side * 0.04, 4.2, 33.6), side * PI / 2, 6.0, 4.6)
		D.art(s, "piece_chimi" if side < 0 else "tag_gooch", Vector3(wx + side * 0.04, 4.0, 69.9), side * PI / 2, 6.0, 4.6)
		Places.poster_run(s, Vector3(wx, 2.4, 16.0), Vector3(wx, 2.4, 21.6), side * PI / 2, 4, 1 if side < 0 else 4)
		for z in [83.0, 86.0]:
			s.box(wx, wx + side * 0.9, z - 1.0, z + 1.0, 0.2, 1.7, steel)
			B.add_detail_cylinder(s.root, "Fan", Vector3(wx + side * 0.92, 0.95, z), 0.6, 0.6, 0.06, black, Vector3(0, 0, PI / 2))
		for z in [36.9, 66.0]:
			B.add_detail_cylinder(s.root, "Pipe", Vector3(wx + side * 0.62, 5.6, z + 0.5), 0.09, 0.09, 11.0, steel)
		# The stage door.
		s.trim(wx, wx + side * 0.1, 60.2, 61.8, 0, 2.5, steel)
		s.trim(wx, wx + side * 1.0, 59.9, 62.1, 2.75, 2.9, black)
		Places.say(s, "ARTISTS ONLY", Vector3(wx + side * 0.14, 3.15, 61.0), side * PI / 2, 0.35, Color("ffe3b0"))
	# The back, on Flamingo Way.
	tube(s, Vector3(-212.5, 9.2, 13.6), Vector3(-135.5, 9.2, 13.6), 0.9, 0.4, cyan)
	for k in 7:
		var x := -209.0 + k * 11.7
		s.box(x - 0.35, x + 0.35, 13.5, 14.0, 0, 11.6, deep)
		s.trim(x - 0.07, x + 0.07, 13.44, 13.5, 1.2, 10.6, pink if k % 2 else cyan)
	n.board(s, 2, Vector3(-191.0, 5.0, 13.95), PI, 9.0)
	n.board(s, 0, Vector3(-156.0, 5.0, 13.95), PI, 9.0)
	D.art(s, "piece_gleegack", Vector3(-179.5, 4.0, 13.96), PI, 9.0, 5.0)
	D.art(s, "piece_greedo", Vector3(-144.4, 4.0, 13.96), PI, 9.0, 5.0)

# ---------------------------------------------------------------- shops
# Overhead and underfoot: beams, a duct, lamps on cords or fans, a skirting in the shop's own colour
# and a menu over the counter.
static func shop(s, kit, kind: String, i: int, x0: float, x1: float, z0: float, z1: float, tint: Color) -> void:
	var n := N()
	var zc := (z0 + z1) * 0.5
	var mid := (x0 + x1) * 0.5
	var wood: StandardMaterial3D = n.planks(s, Color("8d6246"))
	var dark: StandardMaterial3D = s.m(Color("26222c"), 0.3, 0.5)
	var metal: StandardMaterial3D = s.m(Color("a8adb6"), 0.7, 0.4)
	var lamp: StandardMaterial3D = n.glow(s, Color("ffdca6"), 2.0)
	if kind in ["diner", "ice", "corner"]:
		s.trim(x0 + 0.3, x1 - 0.3, z0 + 0.3, z1 - 0.3, 4.37, 4.4, D.tex(s, "res://art/neon/ceiling.png", Color("fff4e8"), 3.0))
	else:
		s.trim(x0 + 0.3, x1 - 0.3, z0 + 0.3, z1 - 0.3, 4.37, 4.4, n.planks(s, tint.darkened(0.35)))
	for k in 5:
		var z := z0 + 3.0 + k * (z1 - z0 - 6.0) / 4.0
		s.trim(x0 + 0.3, x1 - 0.3, z - 0.12, z + 0.12, 4.1, 4.32, wood)
	s.trim(x1 - 2.6, x1 - 2.0, z0 + 0.4, z1 - 0.4, 3.75, 4.25, metal)
	for k in 6:
		s.trim(x1 - 2.66, x1 - 1.94, z0 + 2.0 + k * 3.4, z0 + 2.12 + k * 3.4, 3.7, 4.3, dark)
	# Skirting along both side walls.
	for x: Array in [[x0 + 0.3, x0 + 0.36], [x1 - 0.36, x1 - 0.3]]:
		s.trim(x[0], x[1], z0 + 0.3, z1 - 0.3, 0, 1.0, s.m(tint.darkened(0.5), 0.1, 0.6))
	match kind:
		"diner", "ice", "bar":
			for k in 4:
				var at := Vector3(x0 + 3.6, 0, zc - 4.8 + k * 3.2)
				B.add_detail(s.root, "Cord", at + Vector3.UP * 3.7, Vector3(0.03, 1.2, 0.03), dark)
				B.add_detail_cylinder(s.root, "Shade", at + Vector3.UP * 3.0, 0.08, 0.36, 0.28, s.m(tint.darkened(0.2), 0.3, 0.4))
				B.add_detail_cylinder(s.root, "Bulb", at + Vector3.UP * 2.85, 0.14, 0.14, 0.06, lamp)
			s.trim(x0 + 0.3, x0 + 0.4, zc - 5.5, zc + 5.5, 2.4, 3.6, dark)
			for k in 3:
				Places.say(s, [["SOUP 6", "PIE 4", "EGGS 5"], ["LEMON 3", "MINT 3", "FIG 4"], ["HALF 5", "PINT 8", "SHOT 6"]][["diner", "ice", "bar"].find(kind)][k], Vector3(x0 + 0.43, 3.0, zc + 3.6 - k * 3.6), PI / 2, 0.55, Color("ffe3b0"))
		"surf", "clothes", "records":
			for k in 3:
				var at := Vector3(mid, 4.0, z0 + 5.0 + k * 6.0)
				B.add_detail(s.root, "Hub", at, Vector3(0.24, 0.3, 0.24), dark)
				for a in 4:
					B.add_detail(s.root, "Blade", at + Vector3(sin(a * PI / 2), -0.08, cos(a * PI / 2)) * 0.75, Vector3(0.2, 0.03, 1.2), wood, Vector3(0, a * PI / 2, 0))
	if kind == "arcade":
		for k in 6:
			s.trim(x0 + 0.6, x1 - 2.8, z0 + 2.4 + k * 3.4, z0 + 2.5 + k * 3.4, 4.3, 4.36, n.glow(s, [Color("ff5fa8"), Color("4ff0dd"), Color("b98cff")][k % 3], 2.0))

# ---------------------------------------------------------------- the paint
# Mostly round the back: the quarantine, the containers, the garage, and the sides of a few shops.
static func paint(s, _kit, _crowd) -> void:
	D.art(s, "piece_hellman", Vector3(-212.03, 2.3, -76.0), -PI / 2, 11.0, 3.4)
	D.art(s, "old_dixon", Vector3(-212.03, 2.2, -61.0), -PI / 2, 8.0, 3.2)
	D.art(s, "tag_peta", Vector3(-183.97, 1.8, -55.0), PI / 2, 4.0, 2.2)
	D.art(s, "piece_doz", Vector3(-206.0, 1.35, -27.97), 0.0, 6.0, 1.9)
	D.art(s, "old_hellman", Vector3(-206.0, 1.35, -37.97), 0.0, 6.5, 1.9)
	D.art(s, "piece_gooch", Vector3(-152.0, 1.35, -81.97), 0.0, 6.0, 1.9)
	# The clinic's upper walls carry a stencil; the shore keeps two on the harbour office.
	D.art(s, "piece_peta", Vector3(118.03, 2.6, 132.6), PI / 2, 2.8, 3.0)
	D.art(s, "piece_skullfuck", Vector3(-152.0, 1.35, -86.03), PI, 6.0, 1.9)

# ---------------------------------------------------------------- the ends of the blocks
# The lane's shops and the aquarium turn blank ends to the cross streets: a plinth, bays, high
# windows and lamps on the shops, and a run of lit portholes with something swimming past on the tank.
static func ends(s, _kit, _crowd) -> void:
	var n := N()
	var cream: StandardMaterial3D = n.stucco(s, Color("fff1e4"))
	var teal: StandardMaterial3D = n.stucco(s, Color("7fd6cc"))
	var iron: StandardMaterial3D = D.iron(s, Color("5b6578"))
	var dark: StandardMaterial3D = s.m(Color("26323f"), 0.4, 0.3)
	var lit: StandardMaterial3D = n.glow(s, Color("ffdca0"), 0.9)
	var strip: StandardMaterial3D = n.glow(s, Color("4ff0dd"), 1.6)
	for wall: Array in [[-10.3, 1.0, 14.0, 36.0], [-10.3, 1.0, 66.0, 88.0], [-116.9, -1.0, 14.0, 36.0], [-116.9, -1.0, 66.0, 88.0]]:
		var x: float = wall[0]
		var out: float = wall[1]
		var skin := func(deep: float, z0: float, z1: float, y0: float, y1: float, mat: StandardMaterial3D) -> void:
			s.trim(minf(x, x + out * deep), maxf(x, x + out * deep), z0, z1, y0, y1, mat)
		skin.call(0.12, wall[2], wall[3], 0.0, 0.7, dark)
		skin.call(0.16, wall[2], wall[3], 0.7, 0.8, cream)
		skin.call(0.22, wall[2], wall[3], 4.1, 4.4, cream)
		skin.call(0.26, wall[2], wall[3], 4.02, 4.1, strip)
		for k in 6:
			var z: float = wall[2] + 0.3 + k * (wall[3] - wall[2] - 0.6) / 5.0
			skin.call(0.18, z - 0.2, z + 0.2, 0.0, 4.4, teal if k % 5 else cream)
			if k < 5 and k != 2:
				var mid: float = z + (wall[3] - wall[2] - 0.6) / 10.0
				skin.call(0.05, mid - 1.3, mid + 1.3, 2.3, 3.6, lit if (k + int(x)) % 3 else dark)
				skin.call(0.1, mid - 1.4, mid + 1.4, 2.2, 2.3, cream)
				skin.call(0.09, mid - 0.04, mid + 0.04, 2.3, 3.6, cream)
				skin.call(0.9, mid - 1.45, mid + 1.45, 3.66, 3.74, s.m([Color("e2574c"), Color("2f8fb0"), Color("e0a53a")][k % 3]))
	for wall: Array in [[14.0, -1.0, 14.0, 44.0], [14.0, -1.0, 58.0, 88.0], [113.0, 1.0, 14.0, 44.0]]:
		var x: float = wall[0]
		var out: float = wall[1]
		var skin := func(deep: float, z0: float, z1: float, y0: float, y1: float, mat: StandardMaterial3D) -> void:
			s.trim(minf(x, x + out * deep), maxf(x, x + out * deep), z0, z1, y0, y1, mat)
		skin.call(0.14, wall[2], wall[3], 0.0, 0.9, cream)
		skin.call(0.3, wall[2], wall[3], 11.5, 12.0, cream)
		for band in 3:
			skin.call(0.06, wall[2], wall[3], 8.7 + band * 0.75, 9.1 + band * 0.75, [teal, n.stucco(s, Color("4f9fc4")), cream][band])
		skin.call(0.12, wall[2], wall[3], 8.4, 8.5, strip)
		for k in 6:
			var z: float = wall[2] + 2.5 + k * 5.0
			var turn := Vector3(0, 0, PI * 0.5)
			var tank: StandardMaterial3D = n.glow(s, Color("2f9fc0").lerp(Color("4fe0d0"), float(k % 3) * 0.3), 0.55)
			B.add_detail_cylinder(s.root, "PortRim", Vector3(x + out * 0.06, 4.6, z), 1.75, 1.75, 0.3, iron, turn)
			B.add_detail_cylinder(s.root, "Port", Vector3(x + out * 0.2, 4.6, z), 1.5, 1.5, 0.1, tank, turn)
			for f in 3:
				var at := Vector3(x + out * 0.27, 4.1 + f * 0.5, z + sin(k * 2.1 + f * 1.9) * 0.7)
				var size := 0.55 - 0.1 * f
				var body := B.add_detail_cylinder(s.root, "Fish", at, size * 0.5, size * 0.5, 0.03, dark, turn)
				body.scale.x = 0.46     # its own x stands up once the disc is turned to the street
				B.add_detail(s.root, "Tail", at + Vector3(0, 0, size * 0.62 * (1 if (k + f) % 2 else -1)), Vector3(0.03, size * 0.36, size * 0.36), dark, Vector3(PI * 0.25, 0, 0))
