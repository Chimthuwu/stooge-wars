extends RefCounted
# Club Undertow, x -213..-135, z 14..88. In from the boulevard through a foyer (security, tickets,
# cloakroom, toilets), under the lounge booths to a lit dance floor before the stage; the long bar on
# the east wall, a second one under the balcony, the VIP booths above it, the Tidepool lounge by the
# east door and the dressing room and stores behind the stage. What moves is in neon_shores_live.gd.
# Kept clear: the aisle from door to door (z 48..54), the middle line x -176..-172 from the foyer to
# z 40, the balcony stair (x -208..-204, z 72..87) and the balcony's rail side (x -206..-200).

const B := preload("res://arena_builder.gd")
const D := preload("res://vault/kickflip_district.gd")
const Places := preload("res://vault/kickflip_places.gd")
const FLOOR := [-188.0, -160.0, 28.0, 46.5]      # the lit floor: x, x, z, z

static func N() -> GDScript:
	return load("res://vault/neon_shores.gd")

# Skins, by name, so every room draws from one palette.
static func skins(s) -> Dictionary:
	var n := N()
	return {
		"black": s.m(Color("17141f"), 0.25, 0.65), "steel": D.iron(s, Color("6a7280")), "chrome": s.m(Color("b4bac6"), 0.85, 0.25),
		"wall": n.stucco(s, Color("4a3270")), "deep": n.stucco(s, Color("2c1e48")), "velvet": s.m(Color("7a1f4c"), 0.0, 0.95, 0.06),
		"teal": s.m(Color("1d5a66"), 0.0, 0.95, 0.06), "gold": s.m(Color("c89a4e"), 0.75, 0.32), "wood": n.planks(s, Color("5a3b34")),
		"floor": D.tex(s, "res://art/neon/terrazzo.png", Color("4b4260"), 3.0), "tile": D.tex(s, "res://art/neon/mosaic.png", Color("cfd6e4"), 2.4),
		"pink": n.glow(s, Color("ff4fa0"), 2.4), "cyan": n.glow(s, Color("55e6ff"), 2.4), "amber": n.glow(s, Color("ffc46a"), 1.9), "violet": n.glow(s, Color("9a6bff"), 2.0),
		"glass": s.m(Color("8fe0ea"), 0.4, 0.12, 0.35), "mirror": s.m(Color("7d8a9c"), 0.95, 0.08), "white": s.m(Color("e9e4ee"), 0.1, 0.5)}

# ---------------------------------------------------------------- pieces
# A box given in a turned frame: `f` is where its middle of floor is and which way it faces (+Z).
static func put(s, f: Transform3D, at: Vector3, size: Vector3, mat: StandardMaterial3D, solid := false) -> void:
	var world := f * at
	var node: Node3D
	if solid:
		node = B.add_box(s.root, "Piece", world, size, mat)
	else:
		node = B.add_detail(s.root, "Piece", world, size, mat)
	node.basis = f.basis

# Somebody sitting: `front` is the middle of the seat's front edge, in the frame, and they face `way`.
static func sitter(crowd, rng, f: Transform3D, front: Vector3, way: Vector3, tall: float, drinking := false):
	var face := (f.basis * way).normalized()
	var top := f * (front - way * 0.25) + Vector3.UP * tall
	return crowd.sit(Places.face(rng, rng.randf() < 0.5, rng.randf() < 0.3), top, atan2(-face.x, -face.z), drinking, tall, 0.25)

# A horseshoe booth, open towards +Z: cushions, a high quilted back with a lit rim, a table, drinks.
static func booth(s, kit, crowd, rng, f: Transform3D, wide: float, deep: float, cloth: StandardMaterial3D, k: Dictionary, guests: int) -> void:
	var hx := wide * 0.5
	var hz := deep * 0.5
	put(s, f, Vector3(0, 0.23, -hz + 0.45), Vector3(wide, 0.46, 0.9), cloth, true)
	put(s, f, Vector3(0, 0.7, -hz + 0.12), Vector3(wide, 1.4, 0.24), cloth, true)
	put(s, f, Vector3(0, 1.43, -hz + 0.12), Vector3(wide + 0.06, 0.06, 0.3), k.gold)
	for d in [-1.0, 1.0]:
		put(s, f, Vector3(d * (hx - 0.45), 0.23, 0.35), Vector3(0.9, 0.46, deep - 0.9), cloth, true)
		put(s, f, Vector3(d * (hx - 0.12), 0.7, 0.1), Vector3(0.24, 1.4, deep - 0.2), cloth, true)
		put(s, f, Vector3(d * (hx - 0.12), 1.43, 0.1), Vector3(0.3, 0.06, deep - 0.14), k.gold)
	for i in int(wide / 0.55):
		put(s, f, Vector3(-hx + 0.4 + i * 0.55, 0.95, -hz + 0.255), Vector3(0.03, 0.8, 0.03), k.gold)
	put(s, f, Vector3(0, 0.06, -hz + 0.93), Vector3(wide - 1.8, 0.05, 0.04), k.pink)
	# The table, low enough to see over, lit from under its top.
	var table := f * Vector3(0, 0, 0.35)
	B.add_detail_cylinder(s.root, "Foot", table + Vector3.UP * 0.3, 0.12, 0.3, 0.6, k.black)
	B.add_detail_cylinder(s.root, "Top", table + Vector3.UP * 0.62, 0.62, 0.62, 0.05, k.glass)
	B.add_detail_cylinder(s.root, "Rim", table + Vector3.UP * 0.585, 0.56, 0.56, 0.03, k.amber)
	kit.solid(table + Vector3.UP * 0.32, Vector3(0.9, 0.64, 0.9))
	for i in 3:
		var a := i * 2.1 + wide
		kit.food(["soda-bottle", "cup-coffee", "soda-can"][i], table + Vector3(sin(a) * 0.32, 0.645, cos(a) * 0.32), a, 0.42)
	var seats := [[Vector3(-0.75, 0, -hz + 0.9), Vector3.BACK], [Vector3(-hx + 0.9, 0, 0.5), Vector3.RIGHT], [Vector3(0.75, 0, -hz + 0.9), Vector3.BACK], [Vector3(hx - 0.9, 0, 0.3), Vector3.LEFT]]
	for i in mini(guests, 4):
		sitter(crowd, rng, f, seats[i][0], seats[i][1], 0.46, i % 2 == 0)

# A bar, seen from +Z: counter, taps, stools, and behind it lit shelves of bottles and fridges.
static func bar(s, kit, crowd, rng, f: Transform3D, long: float, k: Dictionary, glow: StandardMaterial3D, drinkers: int) -> void:
	var half := long * 0.5
	put(s, f, Vector3(0, 0.54, 0), Vector3(long, 1.08, 0.8), k.black, true)
	put(s, f, Vector3(0, 1.12, 0.04), Vector3(long + 0.3, 0.08, 1.0), k.chrome)
	put(s, f, Vector3(0, 0.95, 0.42), Vector3(long, 0.05, 0.05), glow)
	put(s, f, Vector3(0, 0.12, 0.46), Vector3(long, 0.05, 0.05), glow)
	for i in int(long / 1.2):
		put(s, f, Vector3(-half + 0.6 + i * 1.2, 0.55, 0.415), Vector3(0.9, 0.6, 0.04), k.velvet)
	put(s, f, Vector3(0, 0.32, 0.72), Vector3(long, 0.05, 0.05), k.gold)
	# The back bar.
	put(s, f, Vector3(0, 1.7, -2.36), Vector3(long, 3.4, 0.16), k.deep)
	put(s, f, Vector3(0, 0.45, -2.0), Vector3(long, 0.9, 0.6), k.black, true)
	put(s, f, Vector3(0, 0.93, -2.0), Vector3(long, 0.06, 0.64), k.chrome)
	for i in int(long / 1.7):
		var x := -half + 0.95 + i * 1.7
		if i % 3 == 1:      # a glass-door fridge under the shelf
			put(s, f, Vector3(x, 0.47, -1.69), Vector3(1.3, 0.72, 0.03), k.glass)
			for j in 5:
				put(s, f, Vector3(x - 0.48 + j * 0.24, 0.4, -1.67), Vector3(0.09, 0.3, 0.02), [k.amber, k.cyan, k.pink][j % 3])
	for shelf in 3:
		var y := 1.35 + shelf * 0.62
		put(s, f, Vector3(0, y, -2.14), Vector3(long - 0.4, 0.04, 0.32), k.glass)
		put(s, f, Vector3(0, y - 0.05, -2.24), Vector3(long - 0.4, 0.04, 0.05), glow)
		for i in int((long - 0.8) / 0.42):
			var h := 0.26 + 0.05 * ((i * 7 + shelf) % 4)
			var tint: Color = [Color("4e8f5a"), Color("b8742c"), Color("7c2f3e"), Color("d9d2c0"), Color("2f6f9a"), Color("c9a53a")][(i * 5 + shelf * 2) % 6]
			var at := f * Vector3(-half + 0.5 + i * 0.42, y + 0.02 + h * 0.5, -2.12)
			B.add_detail_cylinder(s.root, "Bottle", at, 0.045, 0.055, h, s.m(tint, 0.2, 0.2, 0.25))
			B.add_detail_cylinder(s.root, "Neck", at + Vector3.UP * (h * 0.5 + 0.05), 0.018, 0.022, 0.12, s.m(tint, 0.2, 0.2, 0.25))
	# Taps, glasses upside down on a rack overhead, stools.
	for i in maxi(1, int(long / 6.0)):
		var x := -half + 2.0 + i * 6.0
		put(s, f, Vector3(x, 1.42, -0.1), Vector3(0.9, 0.09, 0.09), k.gold)
		for d in [-0.35, 0.0, 0.35]:
			put(s, f, Vector3(x + d, 1.3, -0.1), Vector3(0.06, 0.28, 0.06), k.gold)
			put(s, f, Vector3(x + d, 1.55, -0.02), Vector3(0.05, 0.18, 0.05), k.black)
	put(s, f, Vector3(0, 3.2, -0.1), Vector3(long, 0.22, 1.3), k.black)
	put(s, f, Vector3(0, 3.08, 0.5), Vector3(long, 0.05, 0.05), glow)
	put(s, f, Vector3(0, 3.07, -0.1), Vector3(long - 0.4, 0.03, 0.3), k.amber)
	for d in [-half + 0.15, half - 0.15]:
		put(s, f, Vector3(d, 2.12, -0.3), Vector3(0.1, 1.95, 0.1), k.black)
	var taken := 0
	for i in int(long / 1.5):
		var x := -half + 0.8 + i * 1.5
		B.add_detail_cylinder(s.root, "Stool", f * Vector3(x, 0.74, 1.05), 0.21, 0.19, 0.1, k.velvet)
		B.add_detail_cylinder(s.root, "Stem", f * Vector3(x, 0.36, 1.05), 0.03, 0.03, 0.7, k.chrome)
		B.add_detail_cylinder(s.root, "Base", f * Vector3(x, 0.03, 1.05), 0.2, 0.24, 0.05, k.chrome)
		if i % 2 == 0 and taken < drinkers:
			taken += 1
			sitter(crowd, rng, f, Vector3(x, 0, 0.88), Vector3.FORWARD, 0.79, true)
			kit.food("cup-coffee", f * Vector3(x + 0.25, 1.16, 0.25), 0.0, 0.42)
	for i in maxi(1, int(long / 8.0)):
		var at := f * Vector3(-half + long * (i + 0.5) / maxi(1, int(long / 8.0)), 0, -1.15)
		var out := f.basis * Vector3.BACK
		Places.person(s, crowd, rng, "work", at, atan2(-out.x, -out.z))

# A partition of upright slats with a lit foot, from a to b.
static func slats(s, a: Vector3, b: Vector3, tall: float, mat: StandardMaterial3D, lit: StandardMaterial3D) -> void:
	var count := int(a.distance_to(b) / 0.45)
	var along := (b - a).normalized()
	for i in count + 1:
		B.add_detail(s.root, "Slat", a.lerp(b, float(i) / count) + Vector3.UP * tall * 0.5, Vector3(0.1, tall, 0.22) if absf(along.x) > 0.5 else Vector3(0.22, tall, 0.1), mat)
	var mid := (a + b) * 0.5
	var size := Vector3(a.distance_to(b), 0.12, 0.26) if absf(along.x) > 0.5 else Vector3(0.26, 0.12, a.distance_to(b))
	B.add_detail(s.root, "Foot", mid + Vector3.UP * 0.06, size, lit)
	B.add_detail(s.root, "Head", mid + Vector3.UP * tall, size, mat)
	var body := StaticBody3D.new()
	body.position = mid + Vector3.UP * tall * 0.5
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, tall, size.z)
	shape.shape = box
	body.add_child(shape)
	s.root.add_child(body)

static func frame(x: float, y: float, z: float, yaw := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z))

# ---------------------------------------------------------------- the rooms
static func fit(s, kit, crowd) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2450
	var k := skins(s)
	s.trim(-212.2, -135.8, 14.8, 87.2, 0.036, 0.05, k.floor)
	# Underfoot: a tiled border round the lit floor, a carpet from the foyer to it and one down the aisle.
	s.trim(-198.6, -159.0, 26.2, 57.0, 0.05, 0.056, k.tile)
	s.trim(-190.0, -158.0, 26.4, 48.6, 0.056, 0.06, k.black)
	s.trim(-177.4, -170.6, 57.0, 73.0, 0.05, 0.062, k.velvet)
	s.trim(-198.0, -150.0, 57.4, 62.2, 0.05, 0.058, k.wood)
	for x in [-177.5, -170.6]:
		s.trim(x, x + 0.1, 57.0, 73.0, 0.05, 0.068, k.gold)
	_shell(s, k)
	_stage(s, crowd, rng, k)
	_floor(s, crowd, rng, k)
	_foyer(s, kit, crowd, rng, k)
	_restrooms(s, kit, crowd, rng, k)
	_backstage(s, kit, crowd, rng, k)
	_tidepool(s, kit, crowd, rng, k)
	_booths(s, kit, crowd, rng, k)
	_balcony(s, kit, crowd, rng, k)
	# The long bar down the east wall, and the Undercurrent under the balcony.
	bar(s, kit, crowd, rng, frame(-140.6, 0, 69.5, -PI / 2), 18.0, k, k.cyan, 5)
	Places.say(s, "HIGH TIDE", Vector3(-138.0, 4.75, 69.5), -PI / 2, 1.0, Color("8affea"))
	B.add_arena_fill(s.root, Vector3(-143, 3.8, 69), Color(0.5, 0.9, 1.0), 13.0)
	bar(s, kit, crowd, rng, frame(-207.4, 0, 30.0, PI / 2), 17.0, k, k.pink, 5)
	Places.say(s, "UNDERCURRENT", Vector3(-206.7, 3.75, 30.0), PI / 2, 0.55, Color("ff9ad0"))
	B.add_arena_fill(s.root, Vector3(-204, 3.6, 30), Color(1.0, 0.5, 0.8), 12.0)
	for spot: Array in [[-144.0, 63.0, 0.6], [-145.2, 63.8, -2.2], [-145.0, 77.5, 1.0], [-202.6, 24.4, -1.2], [-201.6, 25.5, 2.0], [-202.0, 35.4, 1.4]]:
		Places.person(s, crowd, rng, "idle", Vector3(spot[0], 0, spot[1]), spot[2])

# Ribbed walls, a rolling ceiling of baffles, the lighting grid.
static func _shell(s, k: Dictionary) -> void:
	for i in 30:
		var x := -211.0 + i * 2.55
		var y := 10.35 + sin(i * 0.55) * 0.45
		s.trim(x - 0.09, x + 0.09, 15.0, 87.0, y - 0.3, 11.0, k.deep)
		if i % 5 == 2:
			s.trim(x - 0.1, x + 0.1, 15.0, 87.0, y - 0.34, y - 0.3, k.violet)
	for z in range(17, 87, 3):
		if z > 43 and z < 59:
			continue
		for wx: Array in [[-212.2, 1.0], [-135.8, -1.0]]:
			s.trim(wx[0], wx[0] + wx[1] * 0.35, z - 0.2, z + 0.2, 5.1 if wx[0] < -200.0 else 0.05, 10.2, k.deep)
			if z % 2:
				s.trim(wx[0], wx[0] + wx[1] * 0.12, z + 1.4, z + 1.52, 5.4 if wx[0] < -200.0 else 3.7, 9.6, k.pink if z % 4 == 1 else k.cyan)
	for x in range(-210, -136, 3):
		if x > -188 and x < -160:
			continue
		s.trim(x - 0.2, x + 0.2, 86.85, 87.2, 5.0, 10.2, k.deep)
	# Trusses: four lattice runs across, two along, cans on all of them.
	for z in [28.0, 40.0, 54.0, 68.0]:
		_truss(s, Vector3(-211, 8.9, z), Vector3(-137, 8.9, z), k)
	for x in [-190.0, -158.0]:
		_truss(s, Vector3(x, 8.35, 16), Vector3(x, 8.35, 70), k)
	for z in [28.0, 40.0, 54.0]:
		for i in 8:
			var x := -206.0 + i * 9.2
			B.add_detail_cylinder(s.root, "Can", Vector3(x, 8.2, z), 0.2, 0.26, 0.5, k.black)
			B.add_detail_cylinder(s.root, "Lens", Vector3(x, 7.93, z), 0.2, 0.2, 0.04, [k.pink, k.cyan, k.violet, k.amber][i % 4])
	for spot: Array in [[Vector3(-174, 6.4, 36), Color(1.0, 0.45, 0.85), 21.0], [Vector3(-174, 6.0, 62), Color(0.55, 0.6, 1.0), 20.0]]:
		B.add_arena_fill(s.root, spot[0], spot[1], spot[2])

static func _truss(s, a: Vector3, b: Vector3, k: Dictionary) -> void:
	var along := (b - a).normalized()
	var side := along.cross(Vector3.UP) * 0.22
	for off: Vector3 in [side + Vector3.UP * 0.2, -side + Vector3.UP * 0.2, side - Vector3.UP * 0.2, -side - Vector3.UP * 0.2]:
		N().truss(s, a + off, b + off, 0.07, k.chrome)
	var count := int(a.distance_to(b) / 1.4)
	for i in count:
		var p := a.lerp(b, (i + 0.0) / count)
		var q := a.lerp(b, (i + 1.0) / count)
		var up := 0.2 if i % 2 else -0.2
		N().truss(s, p + side + Vector3.UP * up, q + side - Vector3.UP * up, 0.04, k.chrome)
		N().truss(s, p - side - Vector3.UP * up, q - side + Vector3.UP * up, 0.04, k.chrome)
	for i in 4:
		var p := a.lerp(b, (i + 0.5) / 4.0)
		s.trim(p.x - 0.02, p.x + 0.02, p.z - 0.02, p.z + 0.02, p.y + 0.2, 11.0, k.black)

# The stage: a decked riser, the booth on it, a wall of light behind, flown arrays and subs below.
static func _stage(s, crowd, rng, k: Dictionary) -> void:
	s.box(-190, -158, 14.8, 26, 0, 1.2, k.black)
	for i in 16:
		s.trim(-190.0 + i * 2.0, -188.06 + i * 2.0, 14.8, 25.8, 1.2, 1.215, k.wood)
	s.trim(-190, -158, 25.95, 26.08, 1.02, 1.18, k.cyan)
	for i in 15:
		s.trim(-189.4 + i * 2.13, -187.6 + i * 2.13, 26.0, 26.06, 0.15, 0.9, k.deep)
	s.flight("DJ steps", Vector3(-192.6, 0, 30), Vector3(-191, 1.2, 25), 2.4, k.black)
	s.box(-192.2, -190, 20, 25, 0, 1.2, k.black)
	# The booth: an angled front of lit ribs, decks, a mixer, two screens and a laptop.
	s.box(-178.5, -169.5, 21.4, 22.8, 1.2, 2.25, k.black)
	for i in 19:
		var x := -178.4 + i * 0.49
		s.trim(x, x + 0.14, 22.8, 22.95 + 0.25 * sin(PI * i / 18.0), 1.3, 2.15, k.pink if i % 2 else k.violet)
	s.trim(-178.7, -169.3, 21.2, 23.1, 2.25, 2.33, k.chrome)
	for x in [-176.4, -171.6]:
		s.trim(x - 0.55, x + 0.55, 21.6, 22.5, 2.33, 2.43, k.steel)
		B.add_detail_cylinder(s.root, "Platter", Vector3(x, 2.45, 22.05), 0.36, 0.36, 0.05, k.black)
		B.add_detail_cylinder(s.root, "Label", Vector3(x, 2.48, 22.05), 0.12, 0.12, 0.02, k.amber)
		s.trim(x + 0.38, x + 0.44, 21.7, 22.3, 2.46, 2.5, k.chrome)
	s.trim(-174.6, -173.4, 21.6, 22.5, 2.33, 2.45, k.black)
	for i in 6:
		for j in 3:
			s.trim(-174.5 + i * 0.18, -174.42 + i * 0.18, 21.7 + j * 0.25, 21.78 + j * 0.25, 2.45, 2.48, [k.cyan, k.pink, k.amber][(i + j) % 3])
	for x in [-178.0, -170.0]:
		s.box(x - 0.45, x + 0.45, 22.0, 22.7, 2.33, 3.0, k.black)
	Places.person(s, crowd, rng, "dance", Vector3(-174, 1.2, 20.3), PI)
	for d in [-1.0, 1.0]:
		Places.person(s, crowd, rng, "dance", Vector3(-174 + d * 10.5, 1.2, 22.5), PI)
		# A podium for each dancer.
		B.add_detail_cylinder(s.root, "Podium", Vector3(-174 + d * 10.5, 1.21, 22.5), 1.2, 1.2, 0.03, k.pink)
	# Line arrays either side, curving in as they hang, over stacks of subs.
	for d in [-1.0, 1.0]:
		var x: float = -174.0 + d * 14.2
		for i in 8:
			var at := Vector3(x, 8.0 - i * 0.62, 25.2 - 0.045 * i * i)
			var box := B.add_detail(s.root, "Array", at, Vector3(2.2, 0.56, 1.0), k.black, Vector3(i * 0.055, 0, 0))
			box.rotation.y = -d * 0.12
			B.add_detail(s.root, "Grille", at + Vector3(0, 0, 0.52), Vector3(1.9, 0.38, 0.05), k.steel, Vector3(i * 0.055, 0, 0))
		s.trim(x - 0.04, x + 0.04, 25.1, 25.2, 8.2, 11.0, k.chrome)
		for i in 2:
			for j in 2:
				var sx: float = -174.0 + d * (9.0 + i * 2.6)
				s.box(sx - 1.2, sx + 1.2, 26.1, 27.3, j * 1.05, j * 1.05 + 1.0, k.black)
				B.add_detail_cylinder(s.root, "Sub", Vector3(sx, j * 1.05 + 0.5, 27.32), 0.42, 0.42, 0.06, k.steel, Vector3(PI / 2, 0, 0))
				B.add_detail_cylinder(s.root, "Cone", Vector3(sx, j * 1.05 + 0.5, 27.35), 0.17, 0.17, 0.05, k.black, Vector3(PI / 2, 0, 0))
	# Drapes behind and at the wings.
	for i in 22:
		var x := -189.6 + i * 0.35 if i < 11 else -162.0 + (i - 11) * 0.35
		s.trim(x, x + 0.24, 14.85, 15.15 + 0.12 * (i % 2), 1.2, 9.6, k.velvet)

# The floor itself is a sheet of light (see the live script); this is its frame, its steps in the
# light, and the people on it, in the knots people dance in.
static func _floor(s, crowd, rng, k: Dictionary) -> void:
	for edge: Array in [[FLOOR[0] - 0.4, FLOOR[1] + 0.4, FLOOR[2] - 0.4, FLOOR[2]], [FLOOR[0] - 0.4, FLOOR[1] + 0.4, FLOOR[3], FLOOR[3] + 0.4], [FLOOR[0] - 0.4, FLOOR[0], FLOOR[2], FLOOR[3]], [FLOOR[1], FLOOR[1] + 0.4, FLOOR[2], FLOOR[3]]]:
		s.trim(edge[0], edge[1], edge[2], edge[3], 0.04, 0.085, k.chrome)
	var knots := [[-184.6, 31.4, 5], [-179.6, 30.6, 4], [-168.6, 30.8, 4], [-163.6, 31.8, 5], [-185.2, 37.0, 4], [-180.0, 36.2, 6], [-168.2, 36.4, 6], [-163.0, 37.4, 4], [-184.0, 43.0, 5], [-179.0, 42.2, 4], [-168.8, 42.6, 5], [-163.6, 43.2, 4]]
	for knot: Array in knots:
		var turn: float = rng.randf() * TAU
		for i in knot[2]:
			var a: float = turn + TAU * i / knot[2]
			var r: float = 1.15 + rng.randf() * 0.35
			var at: Vector3 = Vector3(knot[0] + sin(a) * r, 0.08, knot[1] + cos(a) * r)
			# In towards their friends, or up at the booth.
			var way := Vector3(-sin(a), 0, -cos(a)) if i % 3 else (Vector3(-174, 0, 21) - at).normalized()
			Places.person(s, crowd, rng, "dance", at, atan2(-way.x, -way.z))
	# Those who only watch, at the rail along the floor's south side.
	for x in [-187.0, -183.5, -166.5, -163.0, -160.8]:
		Places.person(s, crowd, rng, "idle", Vector3(x, 0.05, 47.9), rng.randf_range(-0.3, 0.3))

# In off the boulevard: detectors, the desk, the list, the cloakroom hatch.
static func _foyer(s, kit, crowd, rng, k: Dictionary) -> void:
	for x: Array in [[-186.3, -186.0], [-162.0, -161.7]]:
		B.add_wall(s.root, "FoyerSide", "x", x[0], x[1], 73.0, 87.2, 0.0, 4.4, [{"lo": 77.5, "hi": 83.5, "top": 2.6}] if x[0] < -170.0 else [], k.wall)
	B.add_wall(s.root, "FoyerIn", "z", 73.0, 73.3, -186.0, -162.0, 0.0, 4.4, [{"lo": -180.0, "hi": -168.0, "top": 3.3}], k.wall)
	s.box(-200.3, -147.7, 72.8, 87.2, 4.4, 4.7, k.black)
	s.trim(-186, -162, 73.3, 87.2, 4.3, 4.4, k.deep)
	for i in 7:
		s.trim(-185.2, -162.8, 74.6 + i * 1.9, 74.7 + i * 1.9, 4.26, 4.3, k.violet if i % 2 else k.pink)
	s.trim(-177.4, -170.6, 73.4, 88.0, 0.05, 0.062, k.velvet)
	for x in [-177.5, -170.6]:
		s.trim(x, x + 0.1, 73.4, 88.0, 0.05, 0.068, k.gold)
	Places.say(s, "MIND THE UNDERTOW", Vector3(-174, 3.75, 73.38), 0.0, 0.62, Color("ff9ad0"))
	Places.say(s, "UNDERTOW", Vector3(-174, 3.75, 72.95), PI, 0.8, Color("8affea"))
	# Two arches to walk through, and the people who make you.
	for x in [-176.4, -171.6]:
		for d in [-0.75, 0.6]:
			s.box(x + d, x + d + 0.15, 82.0, 82.7, 0.05, 2.45, k.steel)
			s.trim(x + d - 0.01, x + d + 0.16, 82.7, 82.72, 0.4, 2.2, k.cyan)
		s.trim(x - 0.75, x + 0.75, 82.0, 82.7, 2.45, 2.7, k.steel)
	Places.person(s, crowd, rng, "work", Vector3(-179.4, 0, 81.2), PI)
	Places.person(s, crowd, rng, "idle", Vector3(-169.0, 0, 81.0), PI - 0.4)
	# Tickets on the east side.
	s.box(-164.6, -163.8, 76.0, 81.0, 0, 1.1, k.black)
	s.trim(-164.8, -163.7, 75.9, 81.1, 1.1, 1.17, k.chrome)
	s.trim(-164.66, -164.6, 76.2, 80.8, 0.4, 0.46, k.pink)
	for z in [77.2, 79.6]:
		s.trim(-164.3, -164.0, z - 0.3, z + 0.3, 1.17, 1.6, k.black)
	Places.say(s, "ENTRY 12   LIST FREE", Vector3(-162.05, 3.2, 78.5), -PI / 2, 0.42, Color("ffe3b0"))
	N().board(s, 2, Vector3(-162.06, 2.3, 84.4), -PI / 2, 3.2)
	Places.person(s, crowd, rng, "work", Vector3(-163.0, 0, 78.4), PI / 2)
	for i in 3:
		Places.person(s, crowd, rng, ["idle", "phone", "idle"][i], Vector3(-165.8 - i * 1.15, 0, 78.4 + 0.2 * i), -PI / 2)
	# The cloakroom through its hatch: rails of coats, tickets, a shelf of helmets.
	B.add_wall(s.root, "CloakN", "z", 73.0, 73.3, -200.0, -186.3, 0.0, 4.4, [{"lo": -198.8, "hi": -197.2, "top": 2.4}], k.wall)
	s.box(-200.3, -200.0, 73.0, 87.2, 0, 4.4, k.wall)
	s.box(-186.6, -185.7, 77.5, 83.5, 0, 1.08, k.wood)
	s.trim(-186.8, -185.5, 77.4, 83.6, 1.08, 1.15, k.chrome)
	Places.say(s, "COATS", Vector3(-185.95, 3.2, 80.5), PI / 2, 0.6, Color("ffe3b0"))
	for z in [75.5, 78.5, 81.5, 84.5]:
		s.trim(-198.8, -189.4, z - 0.03, z + 0.03, 1.85, 1.91, k.chrome)
		for x in [-198.8, -189.4]:
			s.trim(x - 0.04, x + 0.04, z - 0.04, z + 0.04, 0, 1.9, k.chrome)
		for i in 21:
			var tint: Color = [Color("3a3340"), Color("7a4a3a"), Color("2f4a5e"), Color("6a2f48"), Color("8a7a58"), Color("28303a")][rng.randi() % 6]
			var tall: float = rng.randf_range(0.8, 1.15)
			B.add_detail(s.root, "Coat", Vector3(-198.4 + i * 0.44, 1.8 - tall * 0.5, z), Vector3(0.2, tall, 0.55), s.m(tint, 0.0, 0.95, 0.05))
		kit.solid(Vector3(-194.1, 1.0, z), Vector3(9.4, 2.0, 0.6))
	Places.person(s, crowd, rng, "work", Vector3(-187.6, 0, 80.2), -PI / 2)
	Places.person(s, crowd, rng, "idle", Vector3(-184.6, 0, 80.4), PI / 2)
	B.add_arena_fill(s.root, Vector3(-174, 3.6, 80), Color(1.0, 0.62, 0.8), 12.0)
	B.add_arena_fill(s.root, Vector3(-191, 3.6, 80), Color(1.0, 0.85, 0.65), 9.0)

# Two rooms: stalls, basins under lit mirrors, a queue for one of them.
static func _restrooms(s, kit, crowd, rng, k: Dictionary) -> void:
	B.add_wall(s.root, "WashN", "z", 75.0, 75.3, -161.7, -148.0, 0.0, 4.4, [{"lo": -160.2, "hi": -158.4, "top": 2.5}, {"lo": -152.2, "hi": -150.4, "top": 2.5}], k.wall)
	s.box(-148.0, -147.7, 75.0, 87.2, 0, 4.4, k.wall)
	s.box(-155.3, -155.0, 75.3, 87.2, 0, 4.4, k.white)
	s.trim(-161.7, -148.0, 75.3, 87.2, 0.05, 0.06, k.tile)
	for room: Array in [[-161.7, -155.3, 1.0, "SALT"], [-155.0, -148.0, -1.0, "PEPPER"]]:
		var x0: float = room[0]
		var x1: float = room[1]
		var door := -159.3 if room[2] > 0.0 else -151.3
		Places.say(s, room[3], Vector3(door, 2.85, 74.95), PI, 0.42, Color("ffe3b0"))
		for i in 4:
			var x := x0 + 0.25 + i * 1.6
			s.box(x, x + 0.06, 85.0, 87.2, 0.2, 2.2, k.teal)
			if i < 3:
				s.trim(x + 0.86, x + 1.6, 85.0, 85.06, 0.2, 2.1, k.teal)
				var leaf := B.add_detail(s.root, "Door", Vector3(x + 0.35, 1.15, 84.72), Vector3(0.06, 1.9, 0.76), k.teal, Vector3(0, 0.5, 0))
				leaf.name = "StallDoor"
				kit.prop("toilet", Vector3(x + 0.8, 0.05, 86.7), PI, 1.0)
		s.trim(x0, x1, 87.1, 87.2, 0, 2.6, k.tile)
		# Basins along the side wall, a lit mirror over them.
		var wx: float = x0 + 0.02 if room[2] > 0.0 else x1 - 0.02
		var to: float = room[2]
		s.box(wx, wx + to * 0.6, 77.4, 82.8, 0.62, 0.86, k.black)
		s.trim(wx, wx + to * 0.05, 77.2, 83.0, 1.2, 2.5, k.mirror)
		s.trim(wx, wx + to * 0.09, 77.1, 83.1, 2.5, 2.58, k.pink if to > 0.0 else k.cyan)
		for i in 3:
			B.add_detail_cylinder(s.root, "Basin", Vector3(wx + to * 0.32, 0.875, 78.3 + i * 1.8), 0.2, 0.2, 0.03, k.white)
			s.trim(wx + to * 0.04, wx + to * 0.24, 78.27 + i * 1.8, 78.33 + i * 1.8, 1.02, 1.07, k.chrome)
		Places.person(s, crowd, rng, "idle", Vector3(wx + to * 1.1, 0.05, 80.1), PI / 2 if to > 0.0 else -PI / 2)
		B.add_arena_fill(s.root, Vector3((x0 + x1) * 0.5, 3.4, 81), Color(1.0, 0.8, 0.9), 7.0)
	for i in 3:
		Places.person(s, crowd, rng, ["phone", "idle", "idle"][i], Vector3(-153.2 - i * 1.1, 0, 74.0), 0.2 * i)

# Behind the stage: dressing room, stores and the passage between, with a door on to the stage.
static func _backstage(s, kit, crowd, rng, k: Dictionary) -> void:
	B.add_wall(s.root, "BackS", "z", 29.7, 30.0, -157.0, -135.8, 0.0, 4.4, [{"lo": -147.4, "hi": -145.0, "top": 2.6}], k.wall)
	B.add_wall(s.root, "BackW", "x", -157.3, -157.0, 14.8, 30.0, 0.0, 4.4, [{"lo": 17.6, "hi": 20.2, "top": 3.9}], k.wall)
	B.add_wall(s.root, "DressE", "x", -147.7, -147.4, 14.8, 29.7, 0.0, 4.4, [{"lo": 17.6, "hi": 20.0, "top": 2.6}], k.white)
	B.add_wall(s.root, "StoreW", "x", -145.0, -144.7, 14.8, 29.7, 0.0, 4.4, [{"lo": 23.0, "hi": 25.4, "top": 2.6}], k.white)
	s.box(-157.3, -135.8, 14.8, 30.0, 4.4, 4.7, k.black)
	Places.say(s, "STAFF AND ARTISTS", Vector3(-146.2, 3.0, 30.05), 0.0, 0.42, Color("ffc46a"))
	for i in 3:
		s.box(-157.0 + 0.7 * i, -156.3 + 0.7 * i, 17.6, 20.2, 0, 1.2 - 0.4 * (i + 0), k.black)
	# The dressing room: mirrors ringed with bulbs, a rail of outfits, a sofa and tomorrow's running order.
	for i in 3:
		var z := 23.0 + i * 2.1
		s.box(-156.95, -156.3, z - 0.9, z + 0.9, 0.7, 0.78, k.white)
		s.trim(-156.97, -156.93, z - 0.7, z + 0.7, 1.05, 2.25, k.mirror)
		for j in 5:
			for d in [-0.78, 0.78]:
				B.add_detail(s.root, "Bulb", Vector3(-156.9, 1.1 + j * 0.28, z + d), Vector3(0.09, 0.09, 0.09), k.amber)
		kit.prop("stoolBar", Vector3(-155.6, 0, z), 0.0, 0.6)
	Places.person(s, crowd, rng, "idle", Vector3(-155.1, 0, 25.1), PI / 2)
	s.trim(-154.6, -149.2, 15.7, 15.76, 1.9, 1.96, k.chrome)
	for x in [-154.6, -149.2]:
		s.trim(x, x + 0.06, 15.7, 15.76, 0, 1.9, k.chrome)
	for i in 12:
		B.add_detail(s.root, "Costume", Vector3(-154.3 + i * 0.43, 1.32, 15.73), Vector3(0.2, 1.1, 0.5), [k.pink, k.gold, k.teal, k.velvet, k.violet][i % 5])
	kit.prop("loungeSofa", Vector3(-150.6, 0, 28.6), PI, 1.2)
	kit.solid(Vector3(-150.6, 0.4, 28.6), Vector3(2.6, 0.8, 1.0))
	Places.person(s, crowd, rng, "phone", Vector3(-151.6, 0, 20.6), 0.6)
	# Stores: kegs, crates of bottles, racked flight cases, a mop.
	for i in 12:
		B.add_detail_cylinder(s.root, "Keg", Vector3(-143.9 + (i % 4) * 0.72, 0.42 + (i / 8) * 0.84, 16.0 + ((i % 8) / 4) * 0.74), 0.32, 0.32, 0.8, k.chrome)
	kit.solid(Vector3(-142.8, 0.8, 16.4), Vector3(3.0, 1.6, 1.6))
	for i in 3:
		s.box(-137.0, -135.9, 16.0 + i * 3.4, 18.8 + i * 3.4, 0, 0.12, k.steel)
		for shelf in 4:
			s.trim(-137.0, -135.9, 16.0 + i * 3.4, 18.8 + i * 3.4, shelf * 0.8 + 0.1, shelf * 0.8 + 0.16, k.steel)
			for j in 4:
				if (i + j + shelf) % 4:
					B.add_detail(s.root, "Stock", Vector3(-136.45, shelf * 0.8 + 0.42, 16.45 + i * 3.4 + j * 0.64), Vector3(0.8, 0.5, 0.5), [k.wood, k.teal, k.deep][(i + j) % 3])
		kit.solid(Vector3(-136.45, 1.5, 17.4 + i * 3.4), Vector3(1.1, 3.0, 2.8))
	for i in 4:
		s.box(-142.6 + (i % 2) * 1.7, -141.2 + (i % 2) * 1.7, 27.3, 28.5, (i / 2) * 0.95, (i / 2) * 0.95 + 0.9, k.black)
		s.trim(-142.62 + (i % 2) * 1.7, -141.18 + (i % 2) * 1.7, 27.28, 27.3, (i / 2) * 0.95 + 0.4, (i / 2) * 0.95 + 0.48, k.chrome)
	Places.person(s, crowd, rng, "work", Vector3(-141.2, 0, 21.4), 0.8)
	for spot: Vector3 in [Vector3(-152.4, 3.6, 22.5), Vector3(-140.5, 3.6, 22.5)]:
		B.add_arena_fill(s.root, spot, Color(1.0, 0.86, 0.68), 9.0)
		s.trim(spot.x - 1.6, spot.x + 1.6, spot.z - 0.1, spot.z + 0.1, 4.3, 4.4, k.amber)

# The Tidepool, by the east door: a low, slow room for sitting out the noise.
static func _tidepool(s, kit, crowd, rng, k: Dictionary) -> void:
	slats(s, Vector3(-158.4, 0.05, 30.4), Vector3(-158.4, 0.05, 38.6), 3.3, k.wood, k.cyan)
	slats(s, Vector3(-154.6, 0.05, 43.6), Vector3(-136.2, 0.05, 43.6), 3.3, k.wood, k.cyan)
	s.box(-158.6, -135.9, 30.0, 43.8, 4.4, 4.6, k.deep)
	s.trim(-158.4, -136.0, 30.2, 43.6, 0.05, 0.064, k.tile)
	for i in 26:
		var a := i * 2.4
		var r := 0.9 + i * 0.27
		B.add_detail(s.root, "Drop", Vector3(-147 + sin(a) * r * 1.2, 4.0 - 0.25 * sin(i * 1.7), 37 + cos(a) * r * 0.75), Vector3(0.1, 0.5, 0.1), k.cyan if i % 3 else k.violet)
	booth(s, kit, crowd, rng, frame(-151.6, 0.05, 32.2), 4.4, 3.4, k.teal, k, 3)
	booth(s, kit, crowd, rng, frame(-141.2, 0.05, 32.2), 4.4, 3.4, k.teal, k, 2)
	booth(s, kit, crowd, rng, frame(-138.3, 0.05, 39.4, -PI / 2), 4.4, 3.4, k.teal, k, 3)
	# A column tank in the middle, lit from its foot.
	B.add_detail_cylinder(s.root, "Plinth", Vector3(-148.5, 0.35, 39.2), 1.1, 1.2, 0.7, k.black)
	B.add_detail_cylinder(s.root, "Water", Vector3(-148.5, 2.5, 39.2), 0.95, 0.95, 3.7, k.glass)
	for i in 9:
		B.add_detail_cylinder(s.root, "Bubble", Vector3(-148.5 + sin(i * 2.0) * 0.9, 0.9 + i * 0.4, 39.2 + cos(i * 2.0) * 0.9), 0.09, 0.09, 0.09, k.cyan)
	kit.solid(Vector3(-148.5, 2.2, 39.2), Vector3(1.8, 4.4, 1.8))
	Places.say(s, "TIDEPOOL", Vector3(-145.4, 3.75, 43.95), 0.0, 0.8, Color("8affea"))
	Places.person(s, crowd, rng, "idle", Vector3(-145.4, 0.05, 37.0), 1.0)
	Places.person(s, crowd, rng, "idle", Vector3(-146.4, 0.05, 36.0), -2.0)
	B.add_arena_fill(s.root, Vector3(-147, 3.4, 37), Color(0.35, 0.8, 1.0), 11.0)

# Between the foyer and the aisle: four booths on low plinths and standing tables among them.
static func _booths(s, kit, crowd, rng, k: Dictionary) -> void:
	for spec: Array in [[-193.6, 68.0, 4], [-184.6, 68.0, 3], [-163.4, 68.0, 4], [-154.4, 68.0, 3]]:
		s.trim(spec[0] - 2.9, spec[0] + 2.9, spec[1] - 2.5, spec[1] + 2.6, 0.05, 0.065, k.velvet)
		booth(s, kit, crowd, rng, frame(spec[0], 0.0, spec[1], PI), 5.0, 3.8, k.velvet, k, spec[2])
		s.trim(spec[0] - 0.02, spec[0] + 0.02, spec[1] - 0.02, spec[1] + 0.02, 3.0, 8.9, k.black)
		B.add_detail_cylinder(s.root, "Shade", Vector3(spec[0], 2.8, spec[1]), 0.12, 0.6, 0.4, k.gold)
		B.add_detail_cylinder(s.root, "Lamp", Vector3(spec[0], 2.6, spec[1]), 0.4, 0.4, 0.04, k.amber)
	for spot: Vector2 in [Vector2(-196.5, 59.5), Vector2(-189.0, 59.0), Vector2(-181.5, 60.0), Vector2(-166.5, 60.0), Vector2(-159.0, 59.0), Vector2(-151.5, 60.0)]:
		var at := Vector3(spot.x, 0, spot.y)
		B.add_detail_cylinder(s.root, "Post", at + Vector3.UP * 0.55, 0.05, 0.05, 1.1, k.chrome)
		B.add_detail_cylinder(s.root, "Base", at + Vector3.UP * 0.08, 0.34, 0.36, 0.05, k.chrome)
		B.add_detail_cylinder(s.root, "Top", at + Vector3.UP * 1.12, 0.42, 0.42, 0.05, k.black)
		B.add_detail_cylinder(s.root, "Rim", at + Vector3.UP * 1.085, 0.43, 0.43, 0.02, k.cyan)
		kit.solid(at + Vector3.UP * 0.55, Vector3(0.5, 1.1, 0.5))
		kit.food("soda-bottle", at + Vector3(0.12, 1.145, 0.1), 0.0, 0.42)
		var turn: float = rng.randf() * TAU
		for i in 2 + int(spot.x) % 2:
			var a: float = turn + i * 2.2
			Places.person(s, crowd, rng, "idle", at + Vector3(sin(a), 0, cos(a)) * 0.95, atan2(sin(a), cos(a)))

# Upstairs: four curtained booths, each its own colour, a small bar at the head of the stairs.
static func _balcony(s, kit, crowd, rng, k: Dictionary) -> void:
	s.box(-212.2, -200, 14.8, 72, 4.6, 5.0, k.black)
	s.trim(-212.2, -200.0, 14.8, 72.0, 5.0, 5.02, k.wood)
	s.trim(-200.1, -199.9, 14.8, 72, 4.6, 4.8, k.pink)
	s.trim(-206.4, -202.6, 21.0, 71.0, 5.02, 5.03, k.velvet)
	for x in [-206.5, -202.6]:
		s.trim(x, x + 0.08, 21.0, 71.0, 5.02, 5.036, k.gold)
	for z in [20.0, 38.6, 47.0, 57.0, 62.0]:
		s.box(-200.5, -200, z - 0.25, z + 0.25, 0, 4.6, k.deep)
		s.trim(-200.56, -199.94, z - 0.06, z + 0.06, 0.4, 4.4, k.cyan)
	# Glass between gold posts, so the floor below can be watched.
	for i in 15:
		var z := 15.0 + i * 4.05
		s.trim(-200.26, -200.14, z - 0.06, z + 0.06, 5.0, 6.1, k.gold)
		if i < 14:
			s.trim(-200.22, -200.18, z + 0.1, z + 3.95, 5.12, 5.95, k.glass)
	D.rail(s, Vector3(-200.2, 6.1, 14.8), Vector3(-200.2, 6.1, 72), k.gold, 0)
	for z: Array in [[14.8, 72.0]]:
		kit.solid(Vector3(-200.2, 5.5, (z[0] + z[1]) * 0.5), Vector3(0.12, 1.0, z[1] - z[0]))
	s.flight("Balcony stairs", Vector3(-206, 0, 85), Vector3(-206, 5, 72), 4.0, k.black)
	Places.say(s, "V I P", Vector3(-212.1, 8.6, 45), PI / 2, 1.6, Color("ffd36b"))
	for i in 4:
		var z := 25.5 + i * 9.4
		var cloth: StandardMaterial3D = [k.velvet, k.teal, k.velvet, k.teal][i]
		booth(s, kit, crowd, rng, frame(-209.7, 5.02, z, PI / 2), 6.0, 4.4, cloth, k, [4, 3, 4, 2][i])
		# Partitions with a curtain gathered at the end of each.
		for d in [-3.6, 3.6]:
			s.trim(-212.2, -207.3, z + d - 0.06, z + d + 0.06, 5.0, 7.7, k.deep)
			s.trim(-212.0, -207.5, z + d - 0.08, z + d + 0.08, 7.7, 7.78, k.gold)
			for j in 4:
				s.trim(-207.4 + j * 0.16, -207.28 + j * 0.16, z + d - 0.14 - 0.05 * (j % 2), z + d + 0.14 + 0.05 * (j % 2), 5.02, 7.9, cloth)
		s.trim(-207.45, -207.3, z - 3.6, z + 3.6, 7.8, 7.95, k.gold)
		# A chandelier of hanging rods over the table, and a lit niche behind.
		for j in 11:
			var a := j * 2.4
			B.add_detail(s.root, "Rod", Vector3(-209.4 + sin(a) * 0.12 * j * 0.6, 8.1 - (j % 4) * 0.16, z + cos(a) * 0.12 * j * 0.6), Vector3(0.05, 0.9, 0.05), k.amber)
		s.trim(-212.2, -212.05, z - 2.4, z + 2.4, 6.7, 8.2, [k.pink, k.cyan, k.violet, k.amber][i])
		s.trim(-212.2, -211.98, z - 2.25, z + 2.25, 6.85, 8.05, k.deep)
		if i % 2 == 0:
			B.add_arena_fill(s.root, Vector3(-208.4, 7.6, z + 4.0), Color(1.0, 0.72, 0.5), 11.0)
	bar(s, kit, crowd, rng, frame(-208.4, 5.02, 65.2, PI / 2), 6.4, k, k.amber, 2)
	Places.person(s, crowd, rng, "work", Vector3(-202.0, 5.02, 70.6), PI)
	for spot: Array in [[24.0, -PI / 2], [31.5, -PI / 2], [33.0, -PI / 2 + 0.4], [48.0, -PI / 2], [57.5, -PI / 2]]:
		Places.person(s, crowd, rng, "idle", Vector3(-201.2, 5.02, spot[0]), spot[1])
