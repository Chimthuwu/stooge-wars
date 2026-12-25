extends RefCounted
# Kickflip District's neighbourhoods. Each function fills one zone; kickflip_district.gd joins it.
# The plan (x east, z south): skate park x -134..-28 z -100..-28, multistorey x 34..118 z -98..-34,
# strip x -24..24, warehouse x -134..-28 z 28..102, plaza x 30..82 z 28..102, hall x 88..134 z 34..100.

const Props := preload("res://destruction/props.gd")
const B := preload("res://arena_builder.gd")
const Skate := preload("res://vault/kickflip_skate.gd")
const Site := preload("res://arena_site.gd")
const Life := preload("res://vice_life.gd")
const Streets := preload("res://vault/streets.gd")

const Graffiti := preload("res://graffiti.gd")
const POSTERS := 6
const GOODS := ["soda-can", "soda-bottle", "bottle-ketchup", "loaf", "bowl-broth", "orange", "apple"]

# The district module holds the materials and paint; loaded late, as it loads this one.
static func D() -> GDScript:
	return load("res://vault/kickflip_district.gd")

static func say(s, text: String, at: Vector3, yaw: float, size: float, color: Color) -> void:
	Site.Facade.new(s.root, at, yaw).sign_text(text, Vector3.ZERO, size, color)

# A kerbside lamp; `reach` is which way its arm goes, along x or (flat) along z.
static func lamp(s, at: Vector3, reach: float, flat := false) -> void:
	var mark := Props.begin(s)
	var pole: StandardMaterial3D = s.m(Color("2f3340"), 0.6, 0.5)
	var warm: StandardMaterial3D = s.m(Color("ffcf8a"), 0.0, 0.4, 1.6)
	s.box(at.x - 0.12, at.x + 0.12, at.z - 0.12, at.z + 0.12, at.y, at.y + 5.4, pole)
	var arm := Vector3(0, 0, -reach) if flat else Vector3(reach, 0, 0)
	B.add_detail(s.root, "Arm", at + Vector3.UP * 5.35 + arm * 0.6, Vector3(0.1, 0.1, 1.2) if flat else Vector3(1.2, 0.1, 0.1), pole)
	B.add_detail(s.root, "Lamp", at + Vector3.UP * 5.22 + arm * 1.15, Vector3(0.45, 0.14, 0.45), warm)
	Props.end(mark, "lamp")

static func crate(s, kit, at: Vector3, size := 1.3) -> void:
	var mark := Props.begin(kit)
	kit.food("barrel", at, 0.0, size)
	kit.solid(at + Vector3.UP * 0.4 * size, Vector3(0.6, 0.8, 0.6) * size)
	Props.end(mark, "crate")

static func bench(s, kit, at: Vector3, yaw: float) -> void:
	var mark := Props.begin(kit)
	kit.prop("bench", at, yaw, 1.1)
	var wide := Vector3(1.6, 0.5, 0.55) if absf(cos(yaw)) > 0.5 else Vector3(0.55, 0.5, 1.6)
	kit.solid(at + Vector3.UP * 0.25, wide)
	Props.end(mark, "bench")

# A few faces seen often: a new body costs a mesh build, a repeated one is nearly free.
static func face(rng: RandomNumberGenerator, female: bool, dancer: bool) -> Array:
	var again := RandomNumberGenerator.new()
	again.seed = 640 + rng.randi() % 4
	return Life._look(again, female, dancer)

static func person(s, crowd, rng: RandomNumberGenerator, role: String, at: Vector3, yaw: float, extra := {}) -> void:
	crowd.add(role, face(rng, rng.randf() < 0.5, role == "dance"), at, yaw, extra)

# A roll of paintings along a wall: `from`/`to` at mid height, `yaw` out of the wall.
static func painted(s, from: Vector3, to: Vector3, yaw: float, first: int, width := 8.0, tall := INF) -> void:
	var count := maxi(1, int(from.distance_to(to) / (width + 1.0)))
	width = minf(width, from.distance_to(to) / count - 0.4)
	var out := Vector3(sin(yaw), 0, cos(yaw))
	for i in count:
		var at := from.lerp(to, (i + 0.5) / count) + out * 0.04
		D().art(s, Graffiti.piece(first * 5 + i), at, yaw, width, tall)

static func poster_run(s, from: Vector3, to: Vector3, yaw: float, count: int, first: int) -> void:
	var out := Vector3(sin(yaw), 0, cos(yaw))
	for i in count:
		D().art(s, "poster_%d" % ((first + i) % POSTERS), from.lerp(to, (i + 0.5) / count) + out * 0.04, yaw, 1.3)

static func floodlight(s, x: float, z: float, aim: Vector3) -> void:
	var pole: StandardMaterial3D = s.m(Color("343947"), 0.6, 0.45)
	s.box(x - 0.25, x + 0.25, z - 0.25, z + 0.25, 0, 14, pole)
	var head := B.add_detail(s.root, "Head", Vector3(x, 14.2, z), Vector3(2.6, 1.0, 0.5), pole)
	head.basis = Basis.looking_at(aim - head.position)
	var glass := B.add_detail(s.root, "Glass", head.position - head.basis.z * 0.27, Vector3(2.3, 0.75, 0.06), s.m(Color("fff0c8"), 0.0, 0.3, 2.4))
	glass.basis = head.basis

# ---------------------------------------------------------------- the skate park
const BOWLS := [
	# centre x, centre z, half x, half z, corner, depth
	[-108.0, -72.0, 8.0, 6.0, 4.0, 3.0],
	[-86.0, -70.0, 4.0, 4.0, 3.5, 2.2],
	[-106.0, -48.0, 3.0, 3.0, 3.0, 2.4],
]
const LIP := 42.0               # degrees the transitions reach: still walkable all the way up

static func park_height(x: float, z: float) -> float:
	var y := 0.0
	for b: Array in BOWLS:
		var corner: float = b[4]
		var q := Vector2(absf(x - b[0]) - (b[2] - corner), absf(z - b[1]) - (b[3] - corner))
		var d := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - corner
		var depth: float = b[5]
		var radius := depth / (1.0 - cos(deg_to_rad(LIP)))
		var run := radius * sin(deg_to_rad(LIP))
		if d < run:
			var t := maxf(d, 0.0)
			y = minf(y, -depth + radius - sqrt(radius * radius - t * t))
	# The pyramid: four banks and a flat top.
	var off := maxf(absf(x + 45.0), absf(z + 82.0))
	return maxf(y, clampf((7.0 - off) * 0.47, 0.0, 1.6)) if y > -0.01 else y

# The park's floor painted to its own shape: bowls banded by depth, the pyramid in terracotta,
# saw-cut joints and grain in the concrete.
static func park_paint() -> StandardMaterial3D:
	var w := 106 * 5
	var h := 72 * 5
	var image := Image.create(w, h, false, Image.FORMAT_RGB8)
	var grain := FastNoiseLite.new()
	grain.seed = 12
	grain.frequency = 0.045
	for py in h:
		var z := -100.0 + py / 5.0
		for px in w:
			var x := -134.0 + px / 5.0
			var y := park_height(x, z)
			var c := Color("a39f98")
			if y < -0.03:
				c = Color("63b5ac")
				if y < -0.35:
					c = Color("4b9a97")
				if y < -1.5:
					c = Color("377c82")
				if absf(y + 0.3) < 0.06:
					c = Color("e9dfc8")
			elif y > 0.03:
				c = Color("e9dfc8") if y > 1.57 else Color("c66a55")
			elif px % 20 == 0 or py % 20 == 0:
				c = Color("837f7a")
			var v := grain.get_noise_2d(px, py) * 0.11 + grain.get_noise_2d(px * 6.0, py * 6.0) * 0.05
			image.set_pixel(px, py, Color(c.r + v, c.g + v, c.b + v))
	image.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(image)
	m.roughness = 0.82
	return m

static func park(s, kit, crowd) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var d := D()
	var poured: StandardMaterial3D = d.concrete(s, Color("a9a59e"))
	Skate.field(s, -134.0, -28.0, -100.0, -28.0, 0.6, park_height, park_paint(), true)
	var coping: StandardMaterial3D = s.m(Color("f2c14e"), 0.4, 0.4, 0.3)
	var steel: StandardMaterial3D = d.iron(s, Color("8b95a1"))
	# Coping round each bowl, where it is not opened into its neighbour.
	for i in BOWLS.size():
		var b: Array = BOWLS[i]
		var run: float = b[5] / (1.0 - cos(deg_to_rad(LIP))) * sin(deg_to_rad(LIP))
		var half := Vector2(b[2] - b[4], b[3] - b[4])
		var reach: float = b[4] + run
		var ring: Array = []
		for c in 4:
			var sx := 1.0 if c in [0, 3] else -1.0
			var sz := 1.0 if c < 2 else -1.0
			for k in 9:
				var a := PI * 0.5 * c + PI * 0.5 * k / 8.0
				ring.append(Vector3(b[0] + sx * half.x + cos(a) * reach, 0.04, b[1] + sz * half.y + sin(a) * reach))
		for k in ring.size():
			var from: Vector3 = ring[k]
			var to: Vector3 = ring[(k + 1) % ring.size()]
			var mid := (from + to) * 0.5
			if from.distance_to(to) < 0.05 or park_height(mid.x, mid.z) < -0.15:
				continue
			var piece := B.add_detail(s.root, "Lip", mid, Vector3(0.22, 0.1, from.distance_to(to) + 0.05), coping)
			piece.basis = Basis.looking_at(to - from)
	# The half pipe on the east lawn, with decks and a way up to each.
	var ply: StandardMaterial3D = d.tex(s, "res://vault/sources/Pallet-Texture.png", Color("d9b27e"), 3.0)
	var frame: StandardMaterial3D = d.corrugated(s, Color("4f9e98"))
	var run: float = Skate.run_of(2.6, 45.0)
	for side in [-1.0, 1.0]:
		var foot := Vector3(-45.0 + side * 6.0, 0.02, -46.0)
		Skate.quarter(s, foot, -side * PI * 0.5, 14.0, 2.6, 45.0, ply, coping)
		var lip: float = foot.x + side * run
		s.box(lip, lip + side * 3.2, -53, -39, 2.3, 2.6, ply)
		s.box(lip + side * 2.9, lip + side * 3.2, -53, -39, 0, 2.3, frame)
		s.flight("Deck stairs", Vector3(lip + side * 1.6, 0, -32.5), Vector3(lip + side * 1.6, 2.6, -39), 3.0, poured)
		d.rail(s, Vector3(lip + side * 3.15, 3.6, -53), Vector3(lip + side * 3.15, 3.6, -39), steel, 5, 2.6, 2.6)
		d.path(s, [Vector3(lip + side * 1.6, 0.2, -31), Vector3(lip + side * 1.6, 2.8, -40), Vector3(lip + side * 1.6, 2.8, -50)])
		var way: float = -55.0 if side < 0 else -37.0
		d.path(s, [Vector3(lip + side * 1.6, 0.2, -31), Vector3(way, 0.2, -31), Vector3(way, 0.2, -63)])
		d.art(s, "mural_%d" % (1 if side < 0 else 6), Vector3(lip + side * 3.24, 1.2, -46), side * PI * 0.5, 4.6)
	# Rails, ledges and hips on the flat.
	for spec in [[Vector3(-70, 0.7, -92), Vector3(-58, 0.7, -92)], [Vector3(-72, 0.6, -56), Vector3(-62, 0.6, -46)], [Vector3(-60, 0.8, -96), Vector3(-34, 0.8, -96)], [Vector3(-124, 0.55, -36), Vector3(-116, 0.55, -36)]]:
		d.rail(s, spec[0], spec[1], steel, 4, 0.0, 0.0)
	var edge: StandardMaterial3D = s.m(Color("f2c14e"), 0.3, 0.5, 0.2)
	for block in [[-72.0, -64.0, -66.0, -63.5, 0.5], [-96.0, -84.0, -40.0, -37.5, 0.6], [-72.0, -66.0, -36.0, -32.0, 1.0]]:
		s.box(block[0], block[1], block[2], block[3], 0, block[4], d.brick(s, Color("c9a08c")))
		s.trim(block[0] - 0.05, block[1] + 0.05, block[2] - 0.05, block[2] + 0.12, block[4], block[4] + 0.04, edge)
		s.trim(block[0] - 0.05, block[1] + 0.05, block[3] - 0.12, block[3] + 0.05, block[4], block[4] + 0.04, edge)
	# A kicker onto the long ledge, and one out of the park over the road.
	d.kicker(s, "Ledge kicker", Vector3(-78, 0, -64.75), Vector3(-72, 0.5, -64.75), 2.5, ply)
	d.kicker(s, "Park exit", Vector3(-118, 0, -97), Vector3(-128, 2.2, -97), 5.0, frame)
	# Quarter pipes down the south side, a spine, and a stair set with a rail and ledges.
	for spec in [[-112.0, 16.0, 1.8], [-82.0, 18.0, 2.4]]:
		Skate.quarter(s, Vector3(spec[0], 0.02, -28.3 - Skate.run_of(spec[2], 46.0)), PI, spec[1], spec[2], 46.0, ply, coping)
		s.box(spec[0] - spec[1] * 0.5, spec[0] + spec[1] * 0.5, -28.3, -27.6, 0, spec[2], frame)
		d.art(s, "mural_%d" % (int(spec[1]) % 8), Vector3(spec[0], spec[2] * 0.5, -27.56), 0.0, spec[2] * 1.9)
	for side in [-1.0, 1.0]:
		Skate.quarter(s, Vector3(-52.0 + side * Skate.run_of(1.4, 45.0), 0.02, -71.0), side * PI * 0.5, 8.0, 1.4, 45.0, ply, coping)
	s.box(-82, -72, -97, -91, 0, 1.2, poured)
	s.flight("Park stairs", Vector3(-77, 0, -86.5), Vector3(-77, 1.2, -91), 4.0, poured)
	d.rail(s, Vector3(-75.2, 0.75, -86.5), Vector3(-75.2, 2.0, -91), steel, 3, 0.0, 1.2)
	for x in [-81.0, -73.0]:
		d.kicker(s, "Stair bank", Vector3(x + (-4.0 if x < -77.0 else 4.0), 0, -94), Vector3(x + (-1.0 if x < -77.0 else 1.0), 1.2, -94), 6.0, ply)
	for spot in [[-78.0, -42.0, 13.0, 0], [-121.0, -92.0, 11.0, 6], [-66.0, -86.0, 7.0, 3]]:
		d.floor_art(s, "mural_%d" % spot[3], Vector3(spot[0], 0.0, spot[1]), spot[2])
	# Stands along the north edge, and the judges' tower.
	var seat: StandardMaterial3D = d.corrugated(s, Color("c25a48"))
	for tier in 4:
		s.box(-112, -78, -104.6 + (3 - tier) * 1.1, -103.5 + (3 - tier) * 1.1, 0, 0.45 * (tier + 1), poured if tier % 2 else seat)
	for i in 9:
		var row := i % 3
		crowd.sit(face(rng, i % 2 == 0, false), Vector3(-108.0 + i * 3.4, 0.45 * (row + 2), -104.05 + (2 - row) * 1.1), PI, false, 0.45, 0.55)
	for x in [-76.0, -72.0]:
		for z in [-104.0, -101.0]:
			s.box(x - 0.15, x + 0.15, z - 0.15, z + 0.15, 0, 4, steel)
	s.box(-76.5, -71.5, -104.5, -100.5, 4, 4.3, ply)
	s.box(-76.5, -71.5, -104.6, -104.4, 4.3, 5.5, frame)
	person(s, crowd, rng, "work", Vector3(-74, 4.3, -102), 0.0)
	# The competition banner, hung between two masts over the deep bowl.
	for x in [-122.0, -92.0]:
		s.box(x - 0.2, x + 0.2, -90.2, -89.8, 0, 9, steel)
	s.trim(-122, -92, -90.1, -89.9, 6.6, 8.8, s.m(Color("2b2540")))
	say(s, "SLAB JAM  -  BEST TRICK WINS", Vector3(-107, 7.7, -89.85), 0.0, 1.3, Color("c8f050"))
	for spot in [Vector2(-130, -96), Vector2(-130, -32), Vector2(-66, -92), Vector2(-64, -30)]:
		floodlight(s, spot.x, spot.y, Vector3(-95, 0, -64))
	# A painted boundary wall on the west and a low one on the south, with gaps to ride out of.
	var wall: StandardMaterial3D = d.brick(s)
	s.box(-137, -136, -98, -74, 0, 4.2, wall)
	s.box(-137, -136, -56, -30, 0, 4.2, wall)
	painted(s, Vector3(-136, 2.1, -98), Vector3(-136, 2.1, -74), PI * 0.5, 0, 7.0)
	painted(s, Vector3(-136, 2.1, -56), Vector3(-136, 2.1, -30), PI * 0.5, 4, 7.0)
	for i in 6:
		d.floor_art(s, Graffiti.tag(i + 3), Vector3(-130.0 + i * 18.0 + rng.randf() * 6.0, 0.0, -33.0), 4.0)
	for at in [Vector3(-54, 0, -101), Vector3(-62, 0, -101)]:
		bench(s, kit, at, 0.0)
	# Skaters and watchers.
	for spot in [Vector3(-92, 0, -86), Vector3(-66, 0, -72), Vector3(-90, 0, -44), Vector3(-34, 0, -70)]:
		person(s, crowd, rng, "idle", spot, rng.randf() * TAU)
	for walk in [[Vector3(-130, 0, -94), Vector3(-130, 0, -36)], [Vector3(-62.5, 0, -88), Vector3(-62.5, 0, -58)], [Vector3(-82.5, 0, -44), Vector3(-66, 0, -41)]]:
		person(s, crowd, rng, "walk", walk[0], 0.0, {"b": walk[1], "speed": 1.1})
	# Foot routes: round the park, through the big bowl, over the pyramid.
	d.path(s, [Vector3(0, 0.2, -63), Vector3(-28, 0.2, -63), Vector3(-55, 0.2, -63), Vector3(-55, 0.2, -82), Vector3(-45, 1.8, -82), Vector3(-37, 0.2, -82), Vector3(-37, 0.2, -63), Vector3(-28, 0.2, -63)])
	d.path(s, [Vector3(-55, 0.2, -63), Vector3(-74, 0.2, -70), Vector3(-92, park_height(-92, -70) + 0.2, -71), Vector3(-108, -2.8, -72), Vector3(-108, park_height(-108, -60) + 0.2, -60), Vector3(-106, -2.2, -48), Vector3(-99, 0.2, -48), Vector3(-88, 0.2, -48), Vector3(-74, 0.2, -70)])
	d.to_ring(s, Vector3(-55, 0.2, -82))
	s.pickups.append({"kind": "rail", "pos": Vector3(-108, -2.2, -72), "fixed": true})
	s.pickups.append({"kind": "health", "pos": Vector3(-45, 2.4, -82), "fixed": true})
	s.spots.append_array([Vector3(-86, -1.4, -70), Vector3(-106, -1.6, -48), Vector3(-45, 3.4, -46), Vector3(-74, 5.1, -102), Vector3(-126, 0.8, -40)])

# ---------------------------------------------------------------- the multistorey
# The top deck is a car park and a lookout. The jump lane across it (z -71..-61) and the ramp's mouth
# stay bare; cars and lamps keep to the bays.
static func _garage_roof(s, paint: StandardMaterial3D, lit: StandardMaterial3D) -> void:
	var d := D()
	var y := 15.0
	var tar: StandardMaterial3D = d.tarmac(s)
	var joint: StandardMaterial3D = s.m(Color("5d5852"), 0.0, 1.0)
	var post: StandardMaterial3D = d.iron(s, Color("6b7788"))
	var yellow: StandardMaterial3D = s.m(Color("f2c14e"), 0.0, 0.7, 0.15)
	s.trim(34.4, 117.6, -87.5, -50.5, y + 0.004, y + 0.012, tar)
	for x in [48.0, 62.0, 76.0, 90.0, 104.0]:
		s.trim(x - 0.06, x + 0.06, -97.6, -44.2, y + 0.012, y + 0.018, joint)
	for z in [-71.4, -60.6]:
		var x := 36.0
		while x < 115.0:
			s.trim(x, x + 2.0, z - 0.08, z + 0.08, y + 0.014, y + 0.022, yellow)
			x += 3.4
	# Which way round, painted on both aisles, and the landing's hatching at the two open edges.
	for lane: Array in [[-80.0, 1.0], [-55.0, -1.0]]:
		for x in [44.0, 72.0, 100.0]:
			var way: float = lane[1]
			s.trim(x - 1.4, x + 1.4, lane[0] - 0.12, lane[0] + 0.12, y + 0.014, y + 0.022, paint)
			for side in [-1.0, 1.0]:
				B.add_detail(s.root, "Arrow", Vector3(x + way * 1.2, y + 0.018, lane[0] + side * 0.36), Vector3(1.1, 0.008, 0.22), paint, Vector3(0, side * way * 0.7, 0))
	for x in [36.4, 115.6]:
		for k in 6:
			B.add_detail(s.root, "Hatch", Vector3(x, y + 0.018, -70.2 + k * 1.68), Vector3(3.0, 0.008, 0.3), yellow, Vector3(0, 0.6, 0))
	for spot: Array in [["Car_1_R", 41.0, -92.5], ["Van_1", 47.0, -92.0], ["Pick_Up_1", 101.0, -92.5], ["Car_1_R", 113.0, -92.5], ["Pick_Up_1", 41.0, -46.0], ["Van_1", 107.0, -46.5]]:
		Streets.vehicle(s, spot[0], Vector3(spot[1], y, spot[2]), 0.0 if spot[2] < -60.0 else PI)
	for x in [54.0, 98.0]:
		for z in [-88.4, -51.0]:
			s.box(x - 0.3, x + 0.3, z - 0.3, z + 0.3, y, y + 0.7, yellow)
			s.trim(x - 0.08, x + 0.08, z - 0.08, z + 0.08, y + 0.7, y + 6.0, post)
			s.trim(x - 1.3, x + 1.3, z - 0.14, z + 0.14, y + 5.9, y + 6.04, post)
			for side in [-1.0, 1.0]:
				s.trim(x + side * 1.1 - 0.3, x + side * 1.1 + 0.3, z - 0.2, z + 0.2, y + 5.78, y + 5.9, lit)

static func garage(s, kit, crowd) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 808
	var d := D()
	var deck: StandardMaterial3D = d.concrete(s, Color("aaa49c"))
	var post: StandardMaterial3D = d.concrete(s, Color("938c86"))
	var paint: StandardMaterial3D = s.m(Color("eee8da"), 0.0, 0.7, 0.15)
	var lit: StandardMaterial3D = s.m(Color("ffd9a0"), 0.0, 0.4, 1.8)
	var colours := [Color("ef596f"), Color("42c9bc"), Color("f0b94a"), Color("9463b5")]
	# Floors. The ramp bays (x 60..80) alternate: south, north, south.
	var south := [60.0, 80.0, -44.0, -34.0]
	var north := [60.0, 80.0, -98.0, -88.0]
	Skate.slab(s, [34.0, 118.0, -98.0, -34.0], [south], 4.5, 5.0, deck)
	Skate.slab(s, [34.0, 118.0, -98.0, -34.0], [north], 9.5, 10.0, deck)
	Skate.slab(s, [34.0, 118.0, -98.0, -34.0], [south], 14.5, 15.0, deck)
	s.ramp_x("Garage 1", Vector3(60, 0, -39), Vector3(80, 5, -39), 9.0, deck)
	s.ramp_x("Garage 2", Vector3(80, 5, -93), Vector3(60, 10, -93), 9.0, deck)
	s.ramp_x("Garage 3", Vector3(60, 10, -39), Vector3(80, 15, -39), 9.0, deck)
	for level in 4:
		var y := level * 5.0
		for x in [34.6, 46.0, 58.0, 70.0, 82.0, 100.0, 117.4]:
			for z in [-97.4, -82.0, -50.0, -34.6]:
				if level == 3 or (x > 58.5 and x < 81.0 and (z < -87.0 or z > -45.0)):
					continue
				s.box(x - 0.45, x + 0.45, z - 0.45, z + 0.45, y, y + 4.5, post)
				s.trim(x - 0.5, x + 0.5, z - 0.5, z + 0.5, y + 0.9, y + 1.5, s.m(colours[level], 0.0, 0.8, 0.15))
		if level > 0:
			# Parapets, open where the ramps, walkway and roof jumps are.
			for run in [[34.0, 118.0, -98.0, -97.6], [34.0, 118.0, -34.4, -34.0]]:
				s.box(run[0], run[1], run[2], run[3], y, y + 1.0, post)
			var west: Array = [[-98.0, -70.0], [-64.0, -34.0]] if level == 1 else ([[-98.0, -71.0], [-61.0, -34.0]] if level == 3 else [[-98.0, -34.0]])
			for part: Array in west:
				s.box(34.0, 34.4, part[0], part[1], y, y + 1.0, post)
			var east: Array = [[-98.0, -71.0], [-61.0, -34.0]] if level == 3 else [[-98.0, -34.0]]
			for part: Array in east:
				s.box(117.6, 118.0, part[0], part[1], y, y + 1.0, post)
			s.trim(33.9, 118.1, -34.05, -33.95, y - 0.5, y, s.m(colours[level], 0.0, 0.8, 0.3))
			s.trim(33.9, 118.1, -98.05, -97.95, y - 0.5, y, s.m(colours[level], 0.0, 0.8, 0.3))
		# Bays, lamps under the slab above, numbers and paint.
		for x in range(38, 116, 6):
			if x > 56 and x < 84:
				continue
			for z in [-92.0, -46.0]:
				s.trim(x, x + 0.14, z - 4, z + 4, y + 0.02, y + 0.035, paint)
		if level < 3:
			for x in [46.0, 90.0, 108.0]:
				for z in [-82.0, -52.0]:
					s.trim(x - 1.4, x + 1.4, z - 0.15, z + 0.15, y + 4.4, y + 4.48, lit)
			say(s, "LEVEL %d" % level, Vector3(34.5 if level else 46.0, y + 2.8, -66 if level else -81.5), -PI * 0.5 if level else 0.0, 0.8, Color("f4ead2"))
			# A shear wall fills one bay a floor on the canal side: that is what the big work is on.
			s.box(88.0, 98.0, -34.4, -34.0, y, y + 4.5, post)
			d.art(s, ["mural_2", "piece_greedo", "piece_skullfuck"][level], Vector3(93, y + 2.3, -34.43), PI, 8.0, 4.0)
			d.art(s, ["piece_dixon", "mural_5", "piece_chimi"][level], Vector3(93, y + 2.3, -33.97), 0.0, 8.0, 3.9)
			if level > 0:
				d.art(s, Graffiti.tag(level + 6), Vector3(100, y + 0.5, -97.57), 0.0, 1.8, 0.85)
				d.art(s, Graffiti.tag(level + 1), Vector3(108, y + 0.5, -34.43), PI, 1.8, 0.85)
	s.trim(34, 118, -98, -34, 0.012, 0.028, d.tarmac(s))
	_garage_roof(s, paint, lit)
	for part: Array in [[34.4, 58.0], [84.0, 117.6]]:
		s.box(part[0], part[1], -98.4, -98.0, 0, 3.6, d.brick(s, Color("c58d7a")))
		painted(s, Vector3(part[0], 1.8, -98.0), Vector3(part[1], 1.8, -98.0), 0.0, 3, 6.4)
		painted(s, Vector3(part[1], 1.8, -98.4), Vector3(part[0], 1.8, -98.4), PI, 1, 6.4)
	for i in 9:
		Streets.vehicle(s, ["Car_1_R", "Van_1", "Pick_Up_1"][(i + 1) % 3], Vector3(38.0 + i * 3.1 if i < 6 else 92.0 + (i - 6) * 6.0, 0, -88.0), 0.0 if i % 2 else PI)
	var barrier: StandardMaterial3D = s.m(Color("f2c14e"), 0.0, 0.7, 0.15)
	for x in [34.8, 117.2]:
		for z in [-90.0, -54.0]:
			s.box(x - 0.25, x + 0.25, z - 2, z + 2, 0, 0.9, barrier)
	for x in [40.0, 52.0, 102.0, 110.0]:
		crate(s, kit, Vector3(x, 0, -35.5), 1.2)
	person(s, crowd, rng, "idle", Vector3(92, 0, -56), 1.2)
	person(s, crowd, rng, "work", Vector3(94, 0, -86), PI)
	# Parked cars, some bays taken on each floor.
	for i in 14:
		var level := i % 4
		var x := 41.0 + (i * 6) % 18 if i % 2 else 89.0 + (i * 12) % 24
		var z := -92.0 if i % 3 else -48.0
		Streets.vehicle(s, ["Car_1_R", "Van_1", "Pick_Up_1"][i % 3], Vector3(x, level * 5.0, z), 0.0 if i % 4 else PI)
	# The roof jumps: west over the strip, east over the ring road.
	var launch: StandardMaterial3D = d.corrugated(s, Color("d0793f"))
	d.kicker(s, "Roof jump west", Vector3(46, 15, -66), Vector3(35, 17, -66), 8.0, launch)
	d.kicker(s, "Roof jump east", Vector3(106, 15, -66), Vector3(117, 17, -66), 8.0, launch)
	# Roof hangout and the sign seen from the park.
	for at in [Vector3(94, 15, -90), Vector3(98, 15, -90)]:
		bench(s, kit, at, 0.0)
	for i in 4:
		crate(s, kit, Vector3(104 + i * 1.4, 15, -94 + (i % 2)))
	person(s, crowd, rng, "idle", Vector3(96, 15, -86), 0.6)
	person(s, crowd, rng, "idle", Vector3(98, 15, -87), -1.6)
	# Up here: bays, a lift house, plant on a frame, lamp masts and scorch marks where people practise.
	for x in range(38, 116, 6):
		if x > 56 and x < 84:
			continue
		for z in [-52.0, -80.0]:
			s.trim(x, x + 0.14, z - 4, z + 4, 15.012, 15.025, paint)
	s.box(100, 106, -58, -53, 15, 18.2, d.brick(s, Color("c58d7a")))
	s.trim(99.7, 106.3, -58.3, -52.7, 18.2, 18.5, post)
	s.trim(101.6, 104.4, -58.06, -58.0, 15, 17.4, d.iron(s, Color("8b95a1")))
	s.trim(102.96, 103.04, -58.09, -58.05, 15, 17.4, s.m(Color("23262c")))
	say(s, "LIFT - NOT WORKING SINCE 1998", Vector3(103, 17.75, -58.05), PI, 0.24, Color("f2c14e"))
	d.art(s, "piece_hellman", Vector3(103, 16.6, -52.97), 0.0, 5.4, 2.8)
	d.art(s, Graffiti.tag(9), Vector3(99.97, 16.4, -55.5), -PI * 0.5, 3.0)
	for k in 3:
		s.box(54.0 + k * 5.0, 57.4 + k * 5.0, -78.5, -76, 15.35, 17.0, d.iron(s, Color("8b95a1")))
		drum(s, Vector3(55.7 + k * 5.0, 17.1, -77.25), 0.85, 0.24)
		for dx in [0.3, 3.0]:
			s.trim(54.0 + k * 5.0 + dx, 54.2 + k * 5.0 + dx, -78.3, -76.2, 15, 15.35, post)
	for x in [58.0, 94.0]:
		lamp(s, Vector3(x, 15, -60), 1.0)
		lamp(s, Vector3(x - 0.3, 15, -60), -1.0)
	for spot in [[74.0, -62.0, 3.6], [68.0, -68.0, 2.8]]:
		for k in 26:
			var a := TAU * k / 26.0
			var mark := B.add_detail(s.root, "Skid", Vector3(spot[0] + sin(a) * spot[2], 15.008, spot[1] + cos(a) * spot[2]), Vector3(0.3, 0.01, spot[2] * 0.26), s.m(Color("4a4643")))
			mark.rotation.y = a + PI * 0.5
	s.box(39, 40, -98, -97, 15, 19, post)
	s.box(63, 64, -98, -97, 15, 19, post)
	s.trim(38, 65, -97.9, -97.3, 18, 21.4, s.m(Color("2b2540")))
	say(s, "TOP DECK PARKING", Vector3(51.5, 19.7, -97.25), 0.0, 2.0, Color("ff7ab0"))
	# A walkway from the first floor to the strip's east roofs.
	var steel: StandardMaterial3D = d.iron(s)
	s.box(15.4, 34, -70, -64, 4.6, 5.0, d.corrugated(s, Color("8f6a52")))
	for z in [-69.9, -64.1]:
		d.rail(s, Vector3(15.6, 6.0, z), Vector3(34, 6.0, z), steel, 7, 5.0, 5.0)
	# Routes: in at the west, up the three ramps, and a lane straight through on the ground.
	d.path(s, [Vector3(0, 0.2, -39), Vector3(30, 0.2, -39), Vector3(58, 0.2, -39), Vector3(81, 5.2, -39), Vector3(88, 5.2, -66), Vector3(88, 5.2, -93), Vector3(81, 5.2, -93), Vector3(59, 10.2, -93), Vector3(50, 10.2, -66), Vector3(50, 10.2, -39), Vector3(59, 10.2, -39), Vector3(81, 15.2, -39), Vector3(88, 15.2, -66), Vector3(88, 15.2, -84)], true)
	d.path(s, [Vector3(0, 0.2, -66), Vector3(24, 0.2, -76), Vector3(52, 0.2, -66), Vector3(100, 0.2, -66), Vector3(126, 0.2, -66)], true)
	d.to_ring(s, Vector3(126, 0.2, -66))
	d.path(s, [Vector3(88, 5.2, -66), Vector3(36, 5.2, -67), Vector3(22, 5.2, -67), Vector3(14, 5.2, -67)])
	s.pickups.append({"kind": "sniper", "pos": Vector3(92, 15.8, -80), "fixed": true})
	s.spots.append_array([Vector3(44, 0.8, -56), Vector3(108, 5.8, -66), Vector3(46, 10.8, -92), Vector3(108, 15.8, -42), Vector3(72, 0.8, -66)])

# A skateboard deck hung on a wall: rounded nose and tail, trucks and wheels standing off the back.
static func board(s, at: Vector3, out: Vector3, long: float, mat: StandardMaterial3D) -> void:
	var node := MeshInstance3D.new()
	node.name = "Board"
	var shape := CapsuleMesh.new()
	shape.radius = 0.2
	shape.height = long
	shape.radial_segments = 12
	shape.rings = 4
	node.mesh = shape
	node.material_override = mat
	var x := Vector3.UP.cross(out)
	node.transform = Transform3D(Basis(x, Vector3.UP, out * 0.12), at)
	s.root.add_child(node)
	for end in [-1.0, 1.0]:
		var axle: Vector3 = at + Vector3.UP * end * long * 0.3 + out * 0.07
		B.add_detail(s.root, "Truck", axle, Vector3(0.24, 0.05, 0.05) if absf(out.z) > 0.5 else Vector3(0.05, 0.05, 0.24), s.m(Color("9aa3ad"), 0.7, 0.35))
		for d in [-1.0, 1.0]:
			B.add_detail(s.root, "Wheel", axle + x * d * 0.14, Vector3(0.07, 0.09, 0.09), s.m(Color("f0e6d0"), 0.0, 0.6))

# ---------------------------------------------------------------- the strip
const SHOPS := [["skate", "GRIP CO."], ["records", "DEAD WAX"], ["clothes", "BAGGY SUPPLY"], ["corner", "CORNER MART"], ["food", "HOT BOX NOODLES"], ["repair", "BENT AXLE REPAIRS"], ["records", "B-SIDE TAPES"], ["clothes", "SECOND SKIN"]]

static func strip(s, kit, crowd) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2402
	var d := D()
	var n := 0
	for side in [-1.0, 1.0]:
		for block in [[-100.0, -74.0], [-58.0, -28.0], [28.0, 56.0], [70.0, 100.0]]:
			# Each block is two shops; the gaps between blocks are the west-east lanes.
			var mid: float = (block[0] + block[1]) * 0.5
			for part in [[block[0], mid], [mid, block[1]]]:
				_shop(s, kit, crowd, rng, side, part[0], part[1], n)
				n += 1
		# Stairs up the back to the roofs, one each side of the canal.
		var x: float = side * 25.6
		var iron: StandardMaterial3D = d.concrete(s, Color("8d857e"))
		for dir in [-1.0, 1.0]:
			s.flight("Roof stairs", Vector3(x, 0, dir * 29.0), Vector3(x, 5, dir * 42.0), 2.4, iron)
			s.box(side * 23.8, side * 26.8, minf(dir * 42.0, dir * 45.5), maxf(dir * 42.0, dir * 45.5), 4.6, 5.0, iron)
			d.path(s, [Vector3(x, 0.2, dir * 27.0), Vector3(x, 5.2, dir * 43.5), Vector3(side * 15.0, 5.2, dir * 43.5)])
			d.path(s, [Vector3(x, 0.2, dir * 27.0), Vector3(side * 12.0, 0.2, dir * 24.0), Vector3(0, 0.2, dir * 24.0)])
		# The roof line carries on over the canal on a plank bridge, and over the lanes between blocks.
		var wood: StandardMaterial3D = d.tex(s, "res://vault/sources/Pallet-Texture.png", Color("b98d63"), 3.0)
		for span in [[-28.0, 28.0], [-74.0, -58.0], [56.0, 70.0]]:
			s.box(side * 12.0, side * 15.5, span[0], span[1], 4.65, 5.0, wood)
			for edge in [12.1, 15.4]:
				# The garage walkway comes in over the east side of the north lane.
				var runs: Array = [[span[0], -70.0], [-64.0, span[1]]] if side > 0.0 and edge > 15.0 and span[0] == -74.0 else [span]
				for run: Array in runs:
					d.rail(s, Vector3(side * edge, 6.0, run[0]), Vector3(side * edge, 6.0, run[1]), d.iron(s), 3, 5.0, 5.0)
		d.path(s, [Vector3(side * 15.0, 5.2, -92), Vector3(side * 14.0, 5.2, -67), Vector3(side * 14.0, 5.2, -43.5), Vector3(side * 14.0, 5.2, 43.5), Vector3(side * 14.0, 5.2, 92)])
		# Pavement people.
		for z in [-90.0, -46.0, 34.0, 80.0]:
			person(s, crowd, rng, "walk", Vector3(side * 10.2, 0, z), 0.0, {"b": Vector3(side * 10.2, 0, z + 14.0), "speed": rng.randf_range(0.8, 1.3)})
	s.pickups.append({"kind": "shotgun", "pos": Vector3(14, 5.8, 0), "fixed": true})
	s.spots.append_array([Vector3(-14, 5.8, 0), Vector3(-17, 5.8, -86), Vector3(17, 5.8, 86), Vector3(-17, 0.8, 63)])

static func _shop(s, kit, crowd, rng: RandomNumberGenerator, side: float, z0: float, z1: float, n: int) -> void:
	var d := D()
	var kind: String = SHOPS[n % SHOPS.size()][0]
	var tints := [Color("d9705c"), Color("4f9e98"), Color("e0ac55"), Color("8d6cae"), Color("6f8fc4"), Color("c2698f"), Color("7fa45e"), Color("c9c0ae")]
	var tint: Color = tints[n % tints.size()]
	var paint: StandardMaterial3D = d.concrete(s, tint)
	var inner: StandardMaterial3D = d.concrete(s, Color("d8cdbb"))
	var front := side * 11.0
	var back := side * 23.8
	var x0 := minf(front, back)
	var x1 := maxf(front, back)
	var w := z1 - z0
	var mid := (z0 + z1) * 0.5
	# Back and end walls, a shopfront with a wide door, the roof slab you can walk.
	s.box(back - side * 0.4, back, z0, z1, 0, 4.6, paint)
	for z in [z0, z1 - 0.3]:
		s.box(x0, x1, z, z + 0.3, 0, 4.6, paint)
	for part in [[z0, mid - 2.2], [mid + 2.2, z1]]:
		s.box(front, front + side * 0.3, part[0], part[1], 0, 0.7, paint)
		s.box(front, front + side * 0.3, part[0], part[1], 3.3, 4.6, paint)
		for z in [part[0], (part[0] + part[1]) * 0.5, part[1] - 0.18]:
			s.box(front, front + side * 0.3, z, z + 0.18, 0.7, 3.3, d.iron(s))
	s.box(front, front + side * 0.3, mid - 2.2, mid + 2.2, 3.3, 4.6, paint)
	s.box(x0, x1, z0, z1, 4.6, 5.0, inner)
	s.trim(front + side * 0.5, back - side * 0.4, z0 + 0.3, z1 - 0.3, 0.01, 0.03, d.tex(s, "res://vault/sources/Pallet-Texture.png", Color("a07c5a"), 2.0))
	var out := -PI * 0.5 * side
	say(s, SHOPS[n % SHOPS.size()][1], Vector3(front - side * 0.12, 3.9, mid), out, minf(0.85, w * 0.06), Color("fff2d8"))
	var awning := B.add_detail(s.root, "Awning", Vector3(front - side * 0.75, 3.2, mid), Vector3(1.6, 0.08, w - 1.0), s.m(tints[(n + 3) % tints.size()], 0.0, 0.8, 0.15))
	awning.rotation.z = side * 0.22
	for z in [mid - 2.0, mid + 2.0]:
		s.trim(x0 + 3, x1 - 3, z - 0.1, z + 0.1, 4.52, 4.6, s.m(Color("ffe3b0"), 0.0, 0.4, 2.0))
	B.add_arena_fill(s.root, Vector3((x0 + x1) * 0.5, 3.6, mid), Color(1.0, 0.78, 0.52), 6.0)
	poster_run(s, Vector3(front - side * 0.02, 1.9, z0 + 0.4), Vector3(front - side * 0.02, 1.9, z0 + 4.0), out, 2, n)
	d.art(s, Graffiti.tag(n), Vector3((x0 + x1) * 0.5, 2.0, z1 + 0.04), 0.0, 5.0)
	# Some have a room on the roof, kept to the back half so the roof walk stays clear.
	if n % 3 == 0:
		var rx0 := minf(side * 17.0, side * 23.8)
		var rx1 := maxf(side * 17.0, side * 23.8)
		s.box(rx0, rx1, z0 + 2.0, z1 - 2.0, 5.0, 8.0, paint)
		kit.shell(rx0, rx1, z0 + 2.0, z1 - 2.0, 5.0, 1, n % 5)
	else:
		# A parapet, open where the back stairs land.
		for part: Array in [[z0, minf(z1, -46.0)], [maxf(z0, -46.0), minf(z1, -41.0)], [maxf(z0, -41.0), minf(z1, 41.0)], [maxf(z0, 46.0), z1]]:
			if part[1] - part[0] > 0.1 and not (part[0] >= -46.0 and part[1] <= -41.0):
				s.box(back - side * 0.3, back, part[0], part[1], 5.0, 5.7, paint)
		drum(s, Vector3(side * 20.5, 6.2, z0 + 3.0), 0.9, 2.4)
		for k in 3:
			crate(s, kit, Vector3(side * (18.0 + k * 1.5), 5.0, z1 - 2.0), 1.1)
	# Inside.
	var wall_x := back - side * 0.9
	var face := out
	var colours := [Color("ef596f"), Color("42c9bc"), Color("f0b94a"), Color("9463b5"), Color("e7dfcf"), Color("2f3a52")]
	match kind:
		"skate":
			for k in 9:
				var z := z0 + 1.2 + k * (w - 2.4) / 8.0
				if absf(z - mid) > 2.0:
					board(s, Vector3(back - side * 0.46, 2.3, z), Vector3(-side, 0, 0), 1.3, s.m(colours[k % colours.size()], 0.1, 0.6, 0.12))
			bench(s, kit, Vector3(side * 17.0, 0, z0 + 3.0), face)
			for wall_z in [z0 + 0.36, z1 - 0.36]:
				for k in 7:
					board(s, Vector3(side * (14.0 + k * 1.2), 0.95, wall_z), Vector3(0, 0, 1.0 if wall_z < mid else -1.0), 1.2, s.m(colours[(k + 2) % colours.size()], 0.1, 0.6, 0.12))
			for k in 4:
				kit.prop("table", Vector3(side * 19.5, 0, mid - 2.4 + k * 1.6), 0.0)
				for w4 in 5:
					kit.food("soda-can", Vector3(side * 19.5 - 0.4 + w4 * 0.2, 0.78, mid - 2.4 + k * 1.6), 0.0, 0.4)
		"records":
			for k in int((w - 3.0) / 1.4):
				var z := z0 + 1.6 + k * 1.4
				kit.prop("bookcaseOpen", Vector3(wall_x, 0, z), face)
				for r in 3:
					kit.prop("books", Vector3(wall_x, 0.45 + r * 0.45, z), face, 0.9)
			kit.solid(Vector3(wall_x, 1.0, mid), Vector3(0.7, 2.0, w - 3.0))
			# Crates of records down the middle, sleeves up.
			for row in [mid - 1.6, mid + 1.6]:
				s.box(minf(side * 15.0, side * 19.4), maxf(side * 15.0, side * 19.4), row - 0.45, row + 0.45, 0, 0.8, d.tex(s, "res://vault/sources/Pallet-Texture.png", Color("b98d63"), 3.0))
				for k in 20:
					B.add_detail(s.root, "Sleeve", Vector3(side * (15.2 + k * 0.21), 0.92, row), Vector3(0.05, 0.3, 0.62), s.m(colours[(k * 5 + n) % colours.size()], 0.0, 0.8, 0.08), Vector3(0, 0, side * 0.2))
		"clothes":
			for k in 2:
				var x := side * (15.5 + k * 4.0)
				s.box(x - 0.05, x + 0.05, mid - 3.5, mid + 3.5, 1.9, 2.0, d.iron(s))
				for h in 12:
					B.add_detail(s.root, "Hoodie", Vector3(x, 1.4, mid - 3.1 + h * 0.56), Vector3(0.6, 0.85, 0.12), s.m(colours[(h + k * 2) % colours.size()], 0.0, 0.95, 0.08))
				kit.solid(Vector3(x, 1.0, mid), Vector3(0.6, 2.0, 7.0))
		"corner":
			var z := z0 + 1.0
			while z < z1 - 1.0:
				kit.prop("kitchenFridge", Vector3(wall_x, 0, z), face)
				z += 1.0
			kit.solid(Vector3(wall_x, 1.0, mid), Vector3(0.7, 2.0, w - 2.0))
			for k in 5:
				kit.prop("bookcaseOpen", Vector3(side * 17.5, 0, z0 + 2.0 + k * 0.92), PI * 0.5)
				for r in 3:
					kit.food(GOODS[(k + r) % GOODS.size()], Vector3(side * 17.5, 0.45 + r * 0.45, z0 + 2.0 + k * 0.92), 0.0, 0.5)
			kit.solid(Vector3(side * 17.5, 0.95, z0 + 3.84), Vector3(0.6, 1.9, 4.6))
		"food":
			var z := z0 + 1.2
			var k := 0
			while z < z1 - 1.0:
				var item: String = ["kitchenStove", "kitchenCabinet", "kitchenSink", "kitchenStove", "kitchenFridge"][k % 5]
				kit.prop(item, Vector3(wall_x, 0, z), face)
				if item == "kitchenStove":
					kit.food("pot-stew", Vector3(wall_x, 1.0, z), rng.randf() * TAU, 0.7)
				z += 1.0
				k += 1
			kit.solid(Vector3(wall_x, 0.6, mid), Vector3(0.7, 1.2, w - 2.0))
			for j in 5:
				var zz := mid - 1.9 + j * 0.95
				kit.prop("kitchenBar", Vector3(side * 18.4, 0, zz), face)
				kit.food("bowl-broth", Vector3(side * 18.4, 0.93, zz), rng.randf() * TAU, 0.45)
				kit.prop("stoolBar", Vector3(side * 17.2, 0, zz), 0.0, 0.75)
			kit.solid(Vector3(side * 18.4, 0.46, mid), Vector3(0.5, 0.92, 4.8))
		"repair":
			for k in 4:
				crate(s, kit, Vector3(wall_x, 0, z0 + 1.4 + k * 1.2), 1.1)
			for k in 5:
				B.add_detail_cylinder(s.root, "Tyre", Vector3(side * 20.0, 0.16 + k * 0.3, z1 - 1.8), 0.55, 0.55, 0.28, s.m(Color("22242a"), 0.0, 0.9))
			kit.solid(Vector3(side * 20.0, 0.75, z1 - 1.8), Vector3(1.1, 1.5, 1.1))
			kit.prop("kitchenBar", Vector3(side * 17.0, 0, mid + 2.5), face)
			kit.prop("kitchenBar", Vector3(side * 17.0, 0, mid + 3.45), face)
			kit.solid(Vector3(side * 17.0, 0.46, mid + 3.0), Vector3(0.6, 0.92, 2.0))
	# What every one of them has: paper on the walls, a counter by the door, stock at the ends.
	for k in 4:
		var x := side * (13.5 + k * 2.6)
		d.art(s, "poster_%d" % ((n + k) % POSTERS), Vector3(x, 2.3, z0 + 0.33), 0.0, 1.4)
		d.art(s, "poster_%d" % ((n + k + 3) % POSTERS), Vector3(x, 2.3, z1 - 0.33), PI, 1.4)
	d.art(s, Graffiti.piece(n + 2), Vector3(back - side * 0.43, 3.55, mid), face, 3.6, 1.7)
	s.trim(minf(side * 13.0, side * 21.0), maxf(side * 13.0, side * 21.0), mid - 2.5, mid + 2.5, 0.032, 0.045, s.m(colours[n % colours.size()].darkened(0.35), 0.0, 0.95))
	for k in 2:
		kit.prop("kitchenBar", Vector3(side * 13.6, 0, z0 + 1.1 + k * 0.95), PI * 0.5 * side)
	kit.solid(Vector3(side * 13.6, 0.46, z0 + 1.6), Vector3(0.6, 0.92, 1.9))
	kit.food("cup-coffee", Vector3(side * 13.6, 0.93, z0 + 1.0), 0.0, 0.5)
	for k in 3:
		kit.prop("cardboardBoxClosed", Vector3(side * (19.0 + k * 1.1), 0, z0 + 0.9), rng.randf())
		kit.prop("cardboardBoxOpen", Vector3(side * (19.0 + k * 1.1), 0, z1 - 0.9), rng.randf())
	kit.prop("pottedPlant", Vector3(side * 12.0, 0, z1 - 1.0), 0.0, 1.2)
	person(s, crowd, rng, "work", Vector3(side * 21.5, 0, mid + 0.6), face)

static func drum(s, at: Vector3, radius: float, height: float) -> void:
	B.add_detail_cylinder(s.root, "Tank", at, radius, radius, height, D().corrugated(s, Color("8d7a6a")))

# A long side wall that faces the street: a plinth, a string course above the paint, and over it bays between
# brick piers with a steel window or a bricked-up one in each. `x` is the wall's face, `out` which way it looks,
# `clear` the stretch over the door that carries the name.
static func brickwork(s, x: float, out: float, z0: float, z1: float, high: float, course: float, clear: Array, brick: Color) -> void:
	var d := D()
	var pier: StandardMaterial3D = d.brick(s, brick.lightened(0.12))
	var stone: StandardMaterial3D = d.concrete(s, Color("a89c8c"))
	var blind: StandardMaterial3D = d.brick(s, brick.darkened(0.25))
	var frame: StandardMaterial3D = d.iron(s, Color("39444a"))
	var glass: StandardMaterial3D = s.m(Color("2c3b46"), 0.5, 0.15)
	var warm: StandardMaterial3D = s.m(Color("ffcf8a"), 0.0, 0.5, 0.7)
	var slab := func(za: float, zb: float, ya: float, yb: float, deep: float, mat: StandardMaterial3D) -> void:
		s.trim(x, x + out * deep, za, zb, ya, yb, mat)
	for run in [[z0, 56.0], [70.0, z1]]:
		slab.call(run[0], run[1], 0.0, 0.7, 0.12, stone)
	slab.call(z0, z1, course - 0.3, course, 0.2, stone)
	for i in 3:
		slab.call(z0, z1, high - 0.3 - i * 0.25, high - 0.08 - i * 0.25, 0.42 - i * 0.12, stone if i == 0 else pier)
	var bays := roundi((z1 - z0) / 7.4)
	var wide := (z1 - z0) / bays
	for i in bays + 1:
		var z := clampf(z0 + i * wide, z0 + 0.45, z1 - 0.45)
		if z > clear[0] and z < clear[1]:
			continue
		slab.call(z - 0.45, z + 0.45, course, high - 0.8, 0.24, pier)
		if i % 3 == 1:      # rainwater
			slab.call(z + 0.6, z + 0.82, 0.1, high - 0.9, 0.24, frame)
			slab.call(z + 0.45, z + 0.97, high - 1.4, high - 0.9, 0.34, frame)
	var low := course + (0.8 if high > 12.0 else 0.45)
	var top := high - (1.9 if high > 12.0 else 1.25)
	for i in bays:
		var a := z0 + i * wide + 1.5
		var b := z0 + (i + 1) * wide - 1.5
		if b > clear[0] and a < clear[1]:
			continue
		slab.call(a - 0.2, b + 0.2, low - 0.22, low, 0.26, stone)
		slab.call(a - 0.2, b + 0.2, top, top + 0.35, 0.14, stone)
		if i % 4 == 2:
			slab.call(a, b, low, top, 0.04, blind)
			continue
		slab.call(a, b, low, top, 0.05, glass)
		var panes := 5
		for j in panes + 1:
			var z := lerpf(a, b, float(j) / panes)
			slab.call(z - 0.05, z + 0.05, low, top, 0.12, frame)
		var rows := 4 if high > 12.0 else 2
		for j in rows + 1:
			var y := lerpf(low, top, float(j) / rows)
			slab.call(a, b, y - 0.05, y + 0.05, 0.12, frame)
		if i % 2 == 0:      # somebody is in
			slab.call(lerpf(a, b, 0.2), lerpf(a, b, 0.4), lerpf(low, top, 1.0 / rows), lerpf(low, top, 2.0 / rows), 0.07, warm)

# ---------------------------------------------------------------- the warehouse park
static func warehouse(s, kit, crowd) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1966
	var d := D()
	var wall: StandardMaterial3D = d.brick(s, Color("b47c6c"))
	var steel: StandardMaterial3D = d.iron(s, Color("5a626e"))
	var floor_mat: StandardMaterial3D = d.concrete(s, Color("7f7a78"))
	var ply: StandardMaterial3D = d.tex(s, "res://vault/sources/Pallet-Texture.png", Color("c99a68"), 3.0, 0.12)
	var coping: StandardMaterial3D = s.m(Color("c8f050"), 0.3, 0.4, 0.6)
	s.trim(-134, -28, 28, 102, 0.01, 0.03, floor_mat)
	B.add_wall(s.root, "WareW", "x", -134.0, -133.2, 28.0, 102.0, 0.0, 16.0, [{"lo": 56.0, "hi": 70.0, "top": 6.0}], wall)
	B.add_wall(s.root, "WareE", "x", -28.8, -28.0, 28.0, 102.0, 0.0, 16.0, [{"lo": 56.0, "hi": 70.0, "top": 6.0}], wall)
	B.add_wall(s.root, "WareN", "z", 28.0, 28.8, -133.2, -28.8, 0.0, 16.0, [{"lo": -92.0, "hi": -82.0, "top": 4.5}], wall)
	B.add_wall(s.root, "WareS", "z", 101.2, 102.0, -133.2, -28.8, 0.0, 16.0, [{"lo": -62.0, "hi": -48.0, "top": 6.0}], wall)
	# The roof, with glazed strips that let the evening in.
	var roof: StandardMaterial3D = d.corrugated(s, Color("6b5a54"))
	Skate.slab(s, [-134.0, -28.0, 28.0, 102.0], [], 16.0, 16.5, roof)
	for x in [-112.0, -82.0, -52.0]:
		s.trim(x - 2, x + 2, 34, 96, 15.9, 15.98, s.m(Color("f7b27a"), 0.0, 0.3, 1.3))
	var vent: StandardMaterial3D = d.iron(s, Color("8b95a1"))
	d.floor_art(s, "mural_6", Vector3(-82, 16.5, 68), 30.0)
	for i in 7:
		var x := -128.0 + i * 15.0
		s.box(x, x + 3.0, 33, 36, 16.5, 17.7, vent)
		B.add_detail_cylinder(s.root, "Vent", Vector3(x + 5.0, 17.0, 96), 0.7, 0.7, 1.0, vent)
	for x in [-120.0, -44.0]:
		B.add_detail_cylinder(s.root, "Tank", Vector3(x, 19.6, 90), 2.2, 2.2, 3.6, d.corrugated(s, Color("8d7a6a")))
		B.add_detail_cylinder(s.root, "Lid", Vector3(x, 21.7, 90), 0.3, 2.35, 0.7, vent)
		s.trim(x - 1.9, x + 1.9, 88.1, 91.9, 17.6, 17.82, vent)
		for dx in [-1.6, 1.6]:
			for dz in [-1.6, 1.6]:
				s.trim(x + dx - 0.12, x + dx + 0.12, 90 + dz - 0.12, 90 + dz + 0.12, 16.5, 17.6, vent)
		kit.solid(Vector3(x, 19.0, 90), Vector3(3.8, 5.0, 3.8))
	for x in [-129.0, -33.0]:
		for z in range(36, 100, 14):
			s.box(x, x + 1.0, z, z + 6, 16.5, 17.1, vent)
	for x in [-106.0, -80.0, -55.0]:
		for z in [44.0, 82.0]:
			s.box(x - 0.3, x + 0.3, z - 0.3, z + 0.3, 0, 16, steel)
			s.trim(x - 0.34, x + 0.34, z - 0.34, z + 0.34, 0.6, 1.4, s.m(Color("f2c14e"), 0.0, 0.7, 0.2))
	for z in [40.0, 54.0, 68.0, 82.0, 94.0]:
		s.trim(-133, -29, z - 0.15, z + 0.15, 14.2, 14.5, steel)
		s.trim(-133, -29, z - 0.1, z + 0.1, 15.7, 15.9, steel)
		for x in range(-130, -32, 6):
			D().rail(s, Vector3(x, 14.4, z), Vector3(x + 3, 15.8, z), steel, 0)
		for x in [-118.0, -94.0, -68.0, -42.0]:
			s.trim(x - 0.03, x + 0.03, z - 0.03, z + 0.03, 11.6, 14.2, steel)
			s.trim(x - 0.6, x + 0.6, z - 0.4, z + 0.4, 11.3, 11.6, steel)
			s.trim(x - 0.45, x + 0.45, z - 0.28, z + 0.28, 11.22, 11.3, s.m([Color("ff7ab0"), Color("7ae8ff"), Color("ffd27a")][int(x + z) % 3], 0.0, 0.3, 2.6))
	# Indoor half pipe in the north west corner.
	var run: float = Skate.run_of(3.4, 48.0)
	for side in [-1.0, 1.0]:
		var foot := Vector3(-115.0 + side * 6.0, 0.03, 42.0)
		Skate.quarter(s, foot, -side * PI * 0.5, 18.0, 3.4, 48.0, ply, coping)
		var lip: float = foot.x + side * run
		s.box(lip, lip + side * 2.6, 33, 51, 3.1, 3.4, ply)
		s.box(lip + side * 2.3, lip + side * 2.6, 33, 51, 0, 3.1, roof)
		d.art(s, "mural_%d" % (2 if side < 0 else 7), Vector3(lip + side * 2.64, 1.55, 42), side * PI * 0.5, 6.0)
	# Quarter pipes against the south wall, either side of the big door.
	for spec in [[-112.0, 34.0], [-82.0, 20.0], [-40.0, 18.0]]:
		var height := 3.6
		var r: float = Skate.run_of(height, 50.0)
		Skate.quarter(s, Vector3(spec[0], 0.03, 101.2 - r), PI, spec[1], height, 50.0, ply, coping)
	# A spine across the middle and a pyramid between the big doors.
	for side in [-1.0, 1.0]:
		Skate.quarter(s, Vector3(-68.0 + side * Skate.run_of(2.0, 45.0), 0.03, 87.0), side * PI * 0.5, 9.0, 2.0, 45.0, ply, coping)
	var hill := func(x: float, z: float) -> float:
		return clampf((9.0 - maxf(absf(x + 80.0), absf(z - 63.0) * 1.3)) * 0.44, 0.02, 1.8)
	Skate.field(s, -89.0, -71.0, 56.0, 70.0, 0.75, hill, ply)
	# The mezzanine along the north wall, up a long stair.
	s.box(-72, -34, 28.8, 39, 5.6, 6.0, d.corrugated(s, Color("7b8f8a")))
	for x in [-71.5, -58.0, -46.0, -34.5]:
		s.box(x - 0.2, x + 0.2, 38.4, 38.8, 0, 5.6, steel)
	s.flight("Mezzanine stairs", Vector3(-86, 0, 34), Vector3(-72, 6, 34), 3.4, floor_mat)
	d.rail(s, Vector3(-72, 7.0, 38.9), Vector3(-34, 7.0, 38.9), steel, 12, 6.0, 6.0)
	d.rail(s, Vector3(-72, 7.0, 36.0), Vector3(-72, 7.0, 38.9), steel, 2, 6.0, 6.0)
	for k in 2:
		kit.prop("loungeSofa", Vector3(-66 + k * 9.0, 6.0, 30.0), 0.0, 1.3)
		kit.solid(Vector3(-66 + k * 9.0, 6.45, 30.0), Vector3(3.0, 0.9, 1.0))
		kit.prop("tableCoffee", Vector3(-66 + k * 9.0, 6.0, 31.8), 0.0)
		kit.food("soda-can", Vector3(-66 + k * 9.0, 6.45, 31.8), 0.0, 0.5)
	person(s, crowd, rng, "idle", Vector3(-60, 6, 33), 0.4)
	person(s, crowd, rng, "idle", Vector3(-48, 6, 35), -0.7)
	# Maintenance corner behind the south east quarter: benches, lockers, spares.
	for k in 7:
		s.box(-30.0, -28.8, 76.0 + k * 1.2, 77.0 + k * 1.2, 0, 2.3, s.m([Color("4f9e98"), Color("c25a48")][k % 2], 0.4, 0.5, 0.08))
		s.trim(-30.04, -30.0, 76.3 + k * 1.2, 76.7 + k * 1.2, 1.7, 1.85, steel)
	for k in 3:
		kit.prop("kitchenBar", Vector3(-31.5, 0, 87.0 + k * 0.95), -PI * 0.5, 1.1)
		crate(s, kit, Vector3(-30.5, 0, 91.5 + k * 1.3), 1.4)
	kit.solid(Vector3(-31.5, 0.5, 87.95), Vector3(0.7, 1.0, 2.9))
	person(s, crowd, rng, "work", Vector3(-32.8, 0, 88.0), PI * 0.5)
	say(s, "GRIP TAPE  -  BEARINGS  -  BANDAGES", Vector3(-28.85, 3.4, 82.0), -PI * 0.5, 0.55, Color("c8f050"))
	# Paint on every wall, inside and out.
	painted(s, Vector3(-133.15, 4.0, 72), Vector3(-133.15, 4.0, 100), PI * 0.5, 1, 9.0)
	painted(s, Vector3(-133.15, 9.5, 30), Vector3(-133.15, 9.5, 100), PI * 0.5, 5, 10.0)
	painted(s, Vector3(-28.85, 4.0, 30), Vector3(-28.85, 4.0, 54), -PI * 0.5, 2, 9.0)
	painted(s, Vector3(-28.85, 9.5, 30), Vector3(-28.85, 9.5, 100), -PI * 0.5, 6, 10.0)
	painted(s, Vector3(-132, 9.0, 101.15), Vector3(-30, 9.0, 101.15), PI, 0, 12.0)
	painted(s, Vector3(-132, 10.0, 28.85), Vector3(-30, 10.0, 28.85), 0.0, 3, 12.0)
	painted(s, Vector3(-28, 3.6, 30), Vector3(-28, 3.6, 54), PI * 0.5, 4, 8.0)
	painted(s, Vector3(-28, 3.6, 72), Vector3(-28, 3.6, 100), PI * 0.5, 7, 8.0)
	painted(s, Vector3(-134, 3.6, 30), Vector3(-134, 3.6, 54), -PI * 0.5, 2, 8.0)
	# Outside, the long walls carry windows high up and paint at street level.
	for x in range(-130, -34, 12):
		kit.wall(Vector3(x, 9.0, 102.02), Vector3(x + 8.0, 9.0, 102.02), 2, 2 + (x & 1), false)
		kit.wall(Vector3(x + 8.0, 9.0, 27.98), Vector3(x, 9.0, 27.98), 2, 2, false)
	painted(s, Vector3(-132, 3.4, 102.0), Vector3(-66, 3.4, 102.0), 0.0, 6, 11.0)
	brickwork(s, -134.0, -1.0, 28.0, 102.0, 16.0, 7.6, [50.0, 76.0], Color("8a5a4c"))
	brickwork(s, -28.0, 1.0, 28.0, 102.0, 16.0, 7.6, [50.0, 76.0], Color("8a5a4c"))
	painted(s, Vector3(-44, 3.4, 102.0), Vector3(-30, 3.4, 102.0), 0.0, 1, 11.0)
	painted(s, Vector3(-80, 3.4, 28.0), Vector3(-32, 3.4, 28.0), PI, 2, 11.0)
	for x in [-126.0, -100.0, -74.0, -40.0]:
		s.box(x - 0.5, x + 0.5, 102.0, 102.6, 0, 16.6, d.brick(s, Color("8f5f55")))
	say(s, "THE FOUNDATION", Vector3(-85, 7.6, 102.1), 0.0, 2.2, Color("fff2d8"))
	say(s, "THE FOUNDATION  -  INDOOR PARK", Vector3(-27.9, 8.6, 63), PI * 0.5, 1.5, Color("fff2d8"))
	say(s, "THE FOUNDATION", Vector3(-134.1, 8.6, 63), -PI * 0.5, 2.0, Color("fff2d8"))
	for x in [-112.0, -80.0, -48.0]:
		for z in [46.0, 82.0]:
			B.add_arena_fill(s.root, Vector3(x, 8.0, z), Color(1.0, 0.72, 0.55) if x != -80.0 else Color(0.6, 0.8, 1.0), 19.0)
	for walk in [[Vector3(-100, 0, 58), Vector3(-100, 0, 92)], [Vector3(-52, 0, 74), Vector3(-36, 0, 50)], [Vector3(-96, 0, 74), Vector3(-72, 0, 76)]]:
		person(s, crowd, rng, "walk", walk[0], 0.0, {"b": walk[1], "speed": 1.0})
	for spot in [Vector3(-96, 0, 56), Vector3(-60, 0, 90), Vector3(-44, 0, 74)]:
		person(s, crowd, rng, "idle", spot, rng.randf() * TAU)
	# Routes: the drive-through, the doors, the mezzanine.
	d.path(s, [Vector3(0, 0.2, 63), Vector3(-28, 0.2, 63), Vector3(-64, 0.2, 63), Vector3(-80, 1.9, 63), Vector3(-96, 0.2, 63), Vector3(-134, 0.2, 63), Vector3(-142, 0.2, 63)], true)
	d.to_ring(s, Vector3(-142, 0.2, 63))
	d.path(s, [Vector3(-87, 0.2, 24), Vector3(-87, 0.2, 31), Vector3(-90, 0.2, 34), Vector3(-86, 0.2, 34), Vector3(-71, 6.2, 34), Vector3(-44, 6.2, 34)])
	d.path(s, [Vector3(-90, 0.2, 34), Vector3(-92, 0.2, 63), Vector3(-96, 0.2, 63)])
	d.path(s, [Vector3(-64, 0.2, 63), Vector3(-55, 0.2, 92), Vector3(-55, 0.2, 116)], false)
	d.path(s, [Vector3(-87, 0.2, 24), Vector3(-66, 0.2, 24)])
	s.pickups.append({"kind": "launcher", "pos": Vector3(-40, 6.8, 33), "fixed": true})
	s.pickups.append({"kind": "health", "pos": Vector3(-115, 0.8, 42), "fixed": true})
	s.spots.append_array([Vector3(-80, 2.8, 63), Vector3(-126, 4.2, 42), Vector3(-68, 2.8, 87), Vector3(-34, 0.8, 92), Vector3(-126, 0.8, 90)])

# ---------------------------------------------------------------- the plaza
static func plaza(s, kit, crowd) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var d := D()
	var stone: StandardMaterial3D = d.paving(s, Color("a89880"))
	var trim: StandardMaterial3D = d.brick(s, Color("d99a7e"))
	var steel: StandardMaterial3D = d.iron(s, Color("a9b2bd"))
	var edge: StandardMaterial3D = s.m(Color("42c9bc"), 0.3, 0.5, 0.25)
	s.trim(29, 83, 28, 102, 0.01, 0.035, stone)
	for z in range(32, 100, 8):
		s.trim(29, 83, z, z + 0.25, 0.035, 0.045, trim)
	# The raised terrace: stairs on the north, banks to the west and east.
	s.box(44, 70, 76, 96, 0, 2.0, stone)
	s.flight("Terrace stairs", Vector3(57, 0, 68), Vector3(57, 2, 76), 10.0, stone)
	d.kicker(s, "West bank", Vector3(36, 0, 86), Vector3(44, 2, 86), 20.0, trim)
	d.kicker(s, "East bank", Vector3(78, 0, 86), Vector3(70, 2, 86), 20.0, trim)
	for x in [52.5, 59.5, 61.5]:
		d.rail(s, Vector3(x, 0.9, 68), Vector3(x, 2.9, 76), steel, 4, 0.0, 2.0)
	d.rail(s, Vector3(46, 2.6, 80), Vector3(68, 2.6, 80), steel, 6, 2.0, 2.0)
	for x in [47.0, 63.0]:
		s.box(x, x + 5.0, 75.6, 76.6, 2.0, 2.45, trim)
		s.trim(x, x + 5.0, 75.56, 75.68, 2.45, 2.49, edge)
	# Arcade along the south: columns, a roof and three fronts.
	for x in [46.0, 57.0, 68.0]:
		s.box(x - 0.3, x + 0.3, 91.6, 92.2, 2.0, 5.6, trim)
	s.box(44, 70, 91, 96, 5.6, 6.0, d.corrugated(s, Color("8d6cae")))
	s.box(44, 70, 96, 96.5, 2.0, 5.6, trim)
	for i in 3:
		var x := 49.0 + i * 8.5
		s.trim(x - 3, x + 3, 95.9, 96.0, 2.6, 4.6, s.m(Color("ffd9a0"), 0.0, 0.4, 1.3))
		say(s, ["SLICE HOUSE", "PHOTO BOOTH", "SODA STOP"][i], Vector3(x, 5.0, 95.85), PI, 0.6, Color("fff2d8"))
		kit.prop("tableRound", Vector3(x, 2.0, 89.0), 0.0)
		for side in [-1.0, 1.0]:
			kit.prop("chair", Vector3(x + side * 1.1, 2.0, 89.0), side * -PI * 0.5)
		crowd.sit(face(rng, i % 2 == 0, false), Vector3(x + 1.1, 2.53, 89.0), PI * 0.5, true, 0.53)
		kit.food("cup-coffee", Vector3(x - 0.2, 2.72, 89.0), 0.0, 0.5)
	# The fountain: a ring of stone ledge round water that no longer quite stays in.
	var centre := Vector3(44, 0, 46)
	for i in 16:
		var a := TAU * i / 16.0
		var piece := B.add_box(s.root, "Basin", centre + Vector3(sin(a), 0, cos(a)) * 6.0 + Vector3.UP * 0.3, Vector3(2.4, 0.6, 0.8), stone)
		piece.rotation.y = a
	B.add_detail_cylinder(s.root, "Water", centre + Vector3.UP * 0.34, 5.8, 5.8, 0.06, s.m(Color("2f7d86"), 0.4, 0.08, 0.2))
	B.add_detail_cylinder(s.root, "Spout", centre + Vector3.UP * 1.6, 0.35, 0.8, 3.2, stone)
	B.add_detail_cylinder(s.root, "Bowl", centre + Vector3.UP * 3.3, 1.8, 0.6, 0.45, stone)
	kit.solid(centre + Vector3.UP * 1.6, Vector3(1.4, 3.2, 1.4))
	# The sculpture: a bent steel wheel on a plinth, with the eye in it.
	s.box(64, 70, 40, 46, 0, 1.4, trim)
	s.trim(63.8, 70.2, 39.8, 46.2, 1.4, 1.5, edge)
	for ring in 2:
		for i in 24:
			var a := TAU * i / 24.0
			var r := 4.2 - ring * 0.9
			var piece := B.add_detail(s.root, "Hoop", Vector3(67 + sin(a) * r * (1.0 - ring), 6.2 + cos(a) * r, 43 + sin(a) * r * ring), Vector3(0.5, r * TAU / 24.0 + 0.1, 0.5), s.m(Color("e8684a") if ring == 0 else Color("f2c14e"), 0.7, 0.3, 0.2))
			piece.basis = Basis(Vector3.BACK if ring == 0 else Vector3.RIGHT, (-a if ring == 0 else a) + PI * 0.5)
	s.box(66.7, 67.3, 42.7, 43.3, 1.4, 3.2, steel)
	# Planters with trees, benches, ledges and a street artist at work.
	for spot in [Vector2(34, 34), Vector2(34, 72), Vector2(78, 34), Vector2(78, 70), Vector2(34, 98), Vector2(78, 98)]:
		s.box(spot.x - 1.4, spot.x + 1.4, spot.y - 1.4, spot.y + 1.4, 0, 0.8, trim)
		s.trim(spot.x - 1.45, spot.x + 1.45, spot.y - 1.45, spot.y + 1.45, 0.8, 0.86, stone)
		B.add_detail_cylinder(s.root, "Trunk", Vector3(spot.x, 2.6, spot.y), 0.18, 0.3, 3.6, s.m(Color("5b4133")))
		for k in 5:
			var leaf := MeshInstance3D.new()
			var ball := SphereMesh.new()
			ball.radius = rng.randf_range(1.0, 1.5)
			ball.height = ball.radius * 1.6
			ball.radial_segments = 8
			ball.rings = 5
			leaf.mesh = ball
			leaf.material_override = s.m([Color("6f8f45"), Color("8aa34e"), Color("c08a3e")][k % 3], 0.0, 0.9, 0.05)
			leaf.position = Vector3(spot.x + rng.randf_range(-1.0, 1.0), 4.6 + rng.randf_range(-0.4, 1.0), spot.y + rng.randf_range(-1.0, 1.0))
			s.root.add_child(leaf)
	for at in [Vector3(36, 0, 56), Vector3(52, 0, 33), Vector3(76, 0, 52)]:
		bench(s, kit, at, 0.0)
	for block in [[52.0, 62.0, 54.0, 55.6, 0.55], [34.0, 35.6, 40.0, 48.0, 0.7], [72.0, 82.0, 44.0, 45.6, 0.5]]:
		s.box(block[0], block[1], block[2], block[3], 0, block[4], stone)
		s.trim(block[0], block[1], block[2] - 0.04, block[2] + 0.1, block[4], block[4] + 0.04, edge)
	# Paint underfoot, a second ledge line, a kiosk and banners.
	for spot in [[40.0, 62.0, 9.0, 2], [68.0, 32.0, 10.0, 4], [50.0, 98.0, 8.0, 5]]:
		d.floor_art(s, "mural_%d" % spot[3], Vector3(spot[0], 0.035, spot[1]), spot[2])
	d.rail(s, Vector3(38.5, 0.6, 67), Vector3(38.5, 0.6, 74), steel, 3, 0.0, 0.0)
	s.box(38, 42, 30, 33, 0, 3.0, d.concrete(s, Color("4f9e98")))
	s.box(37.4, 42.6, 29.6, 34.0, 3.0, 3.25, d.corrugated(s, Color("c25a48")))
	s.trim(38.5, 41.5, 33.0, 33.08, 1.1, 2.4, s.m(Color("ffd9a0"), 0.0, 0.4, 1.3))
	say(s, "SHAVE ICE", Vector3(40, 2.75, 33.1), 0.0, 0.5, Color("fff2d8"))
	person(s, crowd, rng, "idle", Vector3(40.5, 0, 34.8), PI)
	for x in [46.0, 56.0, 66.0]:
		s.box(x - 0.08, x + 0.08, 28.6, 28.76, 0, 7.0, steel)
		d.art(s, "poster_%d" % (int(x) % POSTERS), Vector3(x + 0.95, 5.4, 28.7), 0.0, 1.8)
	# A free wall for the painters, with one of them at it.
	s.box(74, 82, 60, 60.6, 0, 4.2, d.concrete(s, Color("e4dccd")))
	d.art(s, "piece_skullfuck", Vector3(78, 2.1, 60.63), 0.0, 7.6, 3.9)
	d.art(s, "piece_gooch", Vector3(78, 2.1, 59.97), PI, 7.6, 3.9)
	for k in 6:
		kit.food("soda-can", Vector3(74.6 + k * 0.3, 0.0, 61.4 + (k % 2) * 0.25), 0.0, 0.7)
	person(s, crowd, rng, "work", Vector3(76.5, 0, 61.6), PI)
	for spot in [Vector3(47, 0, 56), Vector3(56, 0, 40), Vector3(60, 2, 84), Vector3(40, 0, 68)]:
		person(s, crowd, rng, "idle", spot, rng.randf() * TAU)
	for walk in [[Vector3(31, 0, 30), Vector3(31, 0, 100)], [Vector3(50, 0, 60), Vector3(80, 0, 56)], [Vector3(46, 2, 82), Vector3(68, 2, 84)]]:
		person(s, crowd, rng, "walk", walk[0], 0.0, {"b": walk[1], "speed": 0.9})
	d.path(s, [Vector3(25.6, 0.2, 27), Vector3(32, 0.2, 40), Vector3(32, 0.2, 63), Vector3(57, 0.2, 63), Vector3(57, 0.2, 67), Vector3(57, 2.2, 77), Vector3(57, 2.2, 86), Vector3(70, 2.2, 86), Vector3(79, 0.2, 86), Vector3(85, 0.2, 86), Vector3(88, 0.2, 63)])
	d.path(s, [Vector3(57, 0.2, 63), Vector3(57, 0.2, 32), Vector3(58, 0.2, 24)])
	s.pickups.append({"kind": "health", "pos": Vector3(57, 2.8, 86), "fixed": true})
	s.spots.append_array([Vector3(57, 2.8, 93), Vector3(52, 0.8, 46), Vector3(76, 0.8, 38), Vector3(37, 0.8, 94)])

# ---------------------------------------------------------------- the music hall
static func hall(s, kit, crowd) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var d := D()
	var wall: StandardMaterial3D = d.brick(s, Color("8c5f70"))
	var black: StandardMaterial3D = s.m(Color("23212c"), 0.1, 0.8)
	var steel: StandardMaterial3D = d.iron(s, Color("6a7280"))
	var pink: StandardMaterial3D = s.m(Color("ff4fa0"), 0.0, 0.4, 2.0)
	var cyan: StandardMaterial3D = s.m(Color("55e6ff"), 0.0, 0.4, 2.0)
	var lime: StandardMaterial3D = s.m(Color("c8f050"), 0.0, 0.4, 2.0)
	s.trim(88, 134, 34, 100, 0.01, 0.035, d.concrete(s, Color("55505a")))
	B.add_wall(s.root, "HallW", "x", 88.0, 88.8, 34.0, 100.0, 0.0, 10.0, [{"lo": 56.0, "hi": 70.0, "top": 5.5}], wall)
	B.add_wall(s.root, "HallE", "x", 133.2, 134.0, 34.0, 100.0, 0.0, 10.0, [{"lo": 56.0, "hi": 70.0, "top": 5.5}], wall)
	B.add_wall(s.root, "HallN", "z", 34.0, 34.8, 88.8, 133.2, 0.0, 10.0, [], wall)
	B.add_wall(s.root, "HallS", "z", 99.2, 100.0, 88.8, 133.2, 0.0, 10.0, [{"lo": 106.0, "hi": 116.0, "top": 4.5}], wall)
	Skate.slab(s, [88.0, 134.0, 34.0, 100.0], [], 10.0, 10.5, d.corrugated(s, Color("5d5663")))
	# Stage at the north end, stacks of speakers, a truss of lamps.
	s.box(94, 120, 34.8, 46, 0, 1.2, black)
	s.trim(94, 120, 45.9, 46.05, 1.0, 1.2, pink)
	s.flight("Stage steps", Vector3(92, 0, 50), Vector3(94, 1.2, 46), 3.0, black)
	s.flight("Stage steps east", Vector3(121.4, 0, 50), Vector3(119.4, 1.2, 46), 2.4, black)
	for x in [96.0, 118.0]:
		for level in 3:
			s.box(x - 1.4, x + 1.4, 43.0, 45.4, 1.2 + level * 1.5, 2.6 + level * 1.5, black)
			for side in [-0.6, 0.6]:
				B.add_detail_cylinder(s.root, "Cone", Vector3(x + side, 1.9 + level * 1.5, 45.45), 0.5, 0.5, 0.08, steel, Vector3(PI / 2, 0, 0))
	for i in 3:
		B.add_detail_cylinder(s.root, "Drum", Vector3(105.5 + i * 1.5, 1.75 + (i % 2) * 0.3, 39.5), 0.6, 0.6, 0.8, s.m(Color("e8684a"), 0.5, 0.3, 0.2))
	person(s, crowd, rng, "dance", Vector3(107, 1.2, 42.5), 0.0)
	person(s, crowd, rng, "work", Vector3(101, 1.2, 40), 0.3)
	person(s, crowd, rng, "work", Vector3(113, 1.2, 40), -0.3)
	d.art(s, "mural_7", Vector3(107, 5.6, 34.85), 0.0, 18.0)
	for z in [46.5, 62.0, 80.0]:
		s.trim(89, 133, z - 0.12, z + 0.12, 8.6, 8.9, steel)
		for i in 9:
			var x := 92.0 + i * 4.8
			s.trim(x - 0.3, x + 0.3, z - 0.3, z + 0.3, 8.2, 8.6, black)
			s.trim(x - 0.22, x + 0.22, z - 0.22, z + 0.22, 8.14, 8.2, [pink, cyan, lime][i % 3])
	# Dance floor tiles and the crowd on them.
	for i in 6:
		for j in 6:
			if (i + j) % 2 == 0:
				s.trim(96 + i * 3.6, 99.4 + i * 3.6, 50 + j * 3.6, 53.4 + j * 3.6, 0.035, 0.05, s.m([Color("6b2f66"), Color("2f5a70")][i % 2], 0.2, 0.3, 0.5))
	for i in 12:
		person(s, crowd, rng, "dance", Vector3(98.0 + (i % 4) * 5.2 + rng.randf(), 0, 51.0 + (i / 4) * 2.6 + rng.randf()), PI + rng.randf_range(-0.6, 0.6))
	# Bar on the west, backstage rooms north east, mixing desk and sofas at the back.
	s.box(90.6, 91.8, 76, 92, 0, 1.15, wall)
	s.trim(90.4, 92.0, 75.8, 92.2, 1.15, 1.22, steel)
	for k in 12:
		kit.food(["soda-bottle", "bottle-ketchup", "soda-can"][k % 3], Vector3(91.2, 1.22, 77.0 + k * 1.2), 0.0, 0.55)
		if k % 2 == 0:
			kit.prop("stoolBar", Vector3(93.0, 0, 77.0 + k * 1.2), 0.0, 0.8)
	for k in 6:
		kit.prop("bookcaseOpen", Vector3(89.3, 0, 78.0 + k * 0.92), PI * 0.5)
	person(s, crowd, rng, "work", Vector3(89.9, 0, 84), PI * 0.5)
	s.box(123, 123.3, 34.8, 52, 0, 4.5, black)
	s.box(123.3, 133.2, 51.7, 52, 0, 4.5, black)
	s.box(127, 133.2, 34.8, 52, 4.5, 4.8, black)
	say(s, "BAND ONLY", Vector3(122.95, 3.2, 44), -PI * 0.5, 0.6, Color("ff4fa0"))
	kit.prop("loungeSofa", Vector3(131.5, 0, 40), -PI * 0.5, 1.3)
	kit.prop("loungeSofa", Vector3(127, 0, 36), 0.0, 1.3)
	kit.prop("tableCoffee", Vector3(128.5, 0, 41), 0.0)
	kit.solid(Vector3(131.5, 0.45, 40), Vector3(1.0, 0.9, 3.0))
	s.box(105, 117, 90, 92, 0, 1.0, black)
	for i in 10:
		s.trim(105.6 + i * 1.1, 106.3 + i * 1.1, 90.2, 91.2, 1.0, 1.06, [pink, cyan, lime][i % 3])
	person(s, crowd, rng, "work", Vector3(111, 0, 93), PI)
	for k in 2:
		kit.prop("loungeSofa", Vector3(125 + 0.0, 0, 82.0 + k * 7.0), -PI * 0.5, 1.3)
		kit.solid(Vector3(125, 0.45, 82.0 + k * 7.0), Vector3(1.0, 0.9, 3.0))
	poster_run(s, Vector3(130, 2.4, 99.15), Vector3(118, 2.4, 99.15), PI, 7, 0)
	poster_run(s, Vector3(87.95, 2.4, 74), Vector3(87.95, 2.4, 96), -PI * 0.5, 12, 2)
	painted(s, Vector3(133.15, 4.4, 72), Vector3(133.15, 4.4, 98), -PI * 0.5, 2, 8.0)
	painted(s, Vector3(134.05, 4.4, 36), Vector3(134.05, 4.4, 54), PI * 0.5, 5, 8.0)
	painted(s, Vector3(134.05, 4.4, 74), Vector3(134.05, 4.4, 98), PI * 0.5, 3, 8.0)
	painted(s, Vector3(90, 5.0, 33.95), Vector3(132, 5.0, 33.95), PI, 4, 9.0)
	painted(s, Vector3(87.95, 5.0, 36), Vector3(87.95, 5.0, 54), -PI * 0.5, 0, 8.0)
	for x in range(90, 130, 12):
		kit.wall(Vector3(x, 6.6, 100.02), Vector3(x + 8.0, 6.6, 100.02), 1, 3, false)
	painted(s, Vector3(118, 3.2, 100.0), Vector3(133, 3.2, 100.0), 0.0, 5, 11.0)
	painted(s, Vector3(90, 3.2, 100.0), Vector3(104, 3.2, 100.0), 0.0, 7, 11.0)
	brickwork(s, 88.0, -1.0, 34.0, 100.0, 10.0, 6.9, [50.0, 76.0], Color("6d4756"))
	brickwork(s, 134.0, 1.0, 34.0, 100.0, 10.0, 6.9, [54.0, 72.0], Color("6d4756"))
	# The front: marquee over the door.
	s.box(86.2, 88, 55, 71, 6.0, 6.5, black)
	s.trim(86.1, 86.2, 55, 71, 6.0, 6.5, pink)
	say(s, "THE BASEMENT TAPES", Vector3(87.9, 7.8, 63), -PI * 0.5, 1.5, Color("ff7ab0"))
	say(s, "TONIGHT: THE BAILS", Vector3(86.05, 6.25, 63), -PI * 0.5, 0.45, Color("fff2d8"))
	for z in [48.0, 80.0]:
		B.add_arena_fill(s.root, Vector3(108, 6.5, z), Color(1.0, 0.45, 0.75) if z < 60.0 else Color(0.45, 0.75, 1.0), 20.0)
	# Up the back of the building to the roof.
	s.flight("Hall roof stairs", Vector3(93, 0, 101.6), Vector3(116, 10.5, 101.6), 2.8, d.concrete(s, Color("8d857e")))
	s.box(116, 120, 98, 103, 10.1, 10.5, steel)
	for k in 3:
		s.box(98 + k * 9.0, 101 + k * 9.0, 60, 64, 10.5, 11.6, steel)
	for i in 3:
		crate(s, kit, Vector3(128, 10.5, 90 - i * 2.0), 1.3)
	d.floor_art(s, "tag_2", Vector3(111, 10.5, 74), 9.0)
	# Routes: through from the plaza to the ring, up to the roof, onto the stage.
	d.path(s, [Vector3(57, 0.2, 63), Vector3(88, 0.2, 63), Vector3(111, 0.2, 63), Vector3(134, 0.2, 63), Vector3(143, 0.2, 63)], true)
	d.to_ring(s, Vector3(143, 0.2, 63))
	d.path(s, [Vector3(111, 0.2, 63), Vector3(111, 0.2, 94), Vector3(111, 0.2, 108)])
	d.path(s, [Vector3(85, 0.2, 86), Vector3(85, 0.2, 101.6), Vector3(93, 0.2, 101.6), Vector3(116.5, 10.7, 101.6), Vector3(118, 10.7, 96), Vector3(111, 10.7, 70)])
	d.path(s, [Vector3(111, 0.2, 63), Vector3(92, 0.2, 52), Vector3(92, 0.2, 49.5), Vector3(94.3, 1.4, 45), Vector3(94.3, 1.4, 41.5), Vector3(107, 1.4, 41.5)])
	s.pickups.append({"kind": "rail", "pos": Vector3(111, 11.2, 46), "fixed": true})
	s.spots.append_array([Vector3(107, 2.0, 37), Vector3(128, 0.8, 46), Vector3(108, 0.8, 80), Vector3(120, 11.3, 84)])

# ---------------------------------------------------------------- the far side of the ring road
static func frontage(s, kit, crowd) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3001
	var d := D()
	var tints := [Color("d9705c"), Color("4f9e98"), Color("e0ac55"), Color("8d6cae"), Color("6f8fc4"), Color("c9c0ae")]
	var names := ["PAWN & LOAN", "24HR LAUNDRY", "TATTOO", "VIDEO CLUB", "ARCADE", "PIZZA BY THE SLICE", "TYRES", "SURPLUS", "COMIX", "DINER"]
	var n := 0
	# Both long sides and both ends: warehouses turned to shops and flats.
	for row in [[Vector3(-168, 0, -138), Vector3(168, 0, -138), 0.0], [Vector3(168, 0, 144), Vector3(-168, 0, 144), PI],
			[Vector3(-168, 0, 138), Vector3(-168, 0, -138), PI * 0.5], [Vector3(168, 0, -138), Vector3(168, 0, 138), -PI * 0.5]]:
		var from: Vector3 = row[0]
		var to: Vector3 = row[1]
		var yaw: float = row[2]
		var along := (to - from).normalized()
		var out := Vector3(sin(yaw), 0, cos(yaw))
		var length := from.distance_to(to)
		var at := 0.0
		while at < length - 14.0:
			var w := minf(float(rng.randi_range(8, 14) * 2), length - at)
			var a := from + along * at
			var b := from + along * (at + w - 1.0)
			var storeys := rng.randi_range(2, 4)
			var paint: StandardMaterial3D = d.concrete(s, tints[n % tints.size()])
			var back_a := a - out * 12.0
			var back_b := b - out * 12.0
			s.box(minf(a.x, back_b.x), maxf(a.x, back_b.x), minf(a.z, back_b.z), maxf(a.z, back_b.z), 0, 4.0 + storeys * 3.0, paint)
			kit.wall(a + Vector3.UP * 4.0 + out * 0.02, b + Vector3.UP * 4.0 + out * 0.02, storeys, n % 5)
			var mid := (a + b) * 0.5 + out * 0.1
			# One front in three is shut for good behind a roller door, and that is where the paint goes.
			var shut := n % 3 == 1
			var glass: StandardMaterial3D = d.corrugated(s, Color("8b949c")) if shut else s.m(Color("ffd9a0") if n % 3 else Color("2a3448"), 0.2, 0.3, 0.9 if n % 3 else 0.0)
			var front := B.add_detail(s.root, "Front", mid + Vector3.UP * 1.6, Vector3(w - 4.0, 2.6, 0.1), glass)
			front.rotation.y = yaw
			for k in 0 if shut else int((w - 4.0) / 2.5):
				var bar := B.add_detail(s.root, "Mullion", mid + out * 0.1 + along * (k * 2.5 - (w - 4.0) * 0.5 + 1.2) + Vector3.UP * 1.6, Vector3(0.12, 2.6, 0.08), d.iron(s))
				bar.rotation.y = yaw
			var awning := B.add_detail(s.root, "Awning", mid + out * 0.8 + Vector3.UP * 3.2, Vector3(w - 3.0, 0.08, 1.7), s.m(tints[(n + 2) % tints.size()], 0.0, 0.8, 0.15))
			awning.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, 0.22)
			say(s, names[n % names.size()], mid + out * 0.08 + Vector3.UP * 3.65, yaw, 0.75, Color("fff2d8"))
			if shut:
				d.art(s, Graffiti.piece(n / 3 + 4), mid + out * 0.08 + Vector3.UP * 1.6, yaw, w - 4.4, 2.4)
			if n % 2 == 0:
				d.art(s, Graffiti.tag(n / 2), a + along * 0.75 + out * 0.03 + Vector3.UP * 1.5, yaw, 1.3)
			if n % 4 == 2:
				person(s, crowd, rng, "idle", mid + out * 2.4, yaw)
			at += w
			n += 1
