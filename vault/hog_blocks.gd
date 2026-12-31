extends RefCounted
# Every block of the Hogpocalypse county: what stands on its lots. Streets, pavements, depots and the
# walking graph are hog_county.gd's; the railways are hog_lines.gd's; the open places are hog_places.gd's.
# The buildings are Redline City's and Midnight Interchange's own lots, drawn through the dead town's kit.

const County := preload("res://vault/hog_county.gd")
const Kit := preload("res://vault/hog_kit.gd")
const Places := preload("res://vault/hog_places.gd")
const Red := preload("res://vault/redline_blocks.gd")
const Night := preload("res://vault/midnight_blocks.gd")
const Lines := preload("res://vault/hog_lines.gd")

# Which building stands where: a district keeps to its own few kinds, so each street has a character.
const STREET := {
	"downtown_w": ["red_shops", "zakkyo", "red_brick", "red_tower", "pachinko", "night_shops"],
	"downtown_e": ["red_tower", "red_office", "red_shops", "red_brick", "zakkyo", "red_capsule"],
	"dock": ["red_brick", "red_shed", "red_shops", "red_unit", "red_brick", "night_shops"],
	"mercy": ["red_brick", "mansion", "red_shops", "red_brick", "konbini", "red_office"],
	"lake": ["house", "house", "red_unit", "mansion", "house", "konbini"],
}
# The open middle of a block, or its whole yard: [side, column, avenue row] -> place.
const YARDS := {
	[-1, 0, 0]: "sidings", [-1, 1, 0]: "furnace", [-1, 2, 0]: "tanks",
	[1, 0, 0]: "fair", [1, 1, 0]: "graveyard", [1, 2, 0]: "pens",
	[-1, 0, 1]: "pens", [-1, 1, 1]: "silos", [-1, 2, 1]: "furnace_yard",
	[1, 0, 1]: "camp", [1, 1, 1]: "cold", [1, 2, 1]: "containers",
	[-1, 0, 2]: "tannery", [-1, 1, 2]: "shrine", [-1, 2, 2]: "boneyard",
	[1, 0, 2]: "market", [1, 1, 2]: "holdouts", [1, 2, 2]: "boneyard",
}
const LOOKS := {
	"sidings": [Vector3(-184, 2.2, -600), Vector3(-215, 5, -560)],
	"furnace": [Vector3(-300, 2.2, -590), Vector3(-312, 9, -540)],
	"fair": [Vector3(232, 2.4, -602), Vector3(205, 11, -545)],
	"graveyard": [Vector3(312, 2.4, -600), Vector3(308, 4, -545)],
	"pens": [Vector3(-190, 2.4, -482), Vector3(-210, 3, -440)],
	"silos": [Vector3(-296, 2.4, -478), Vector3(-318, 15, -415)],
	"camp": [Vector3(226, 2.4, -480), Vector3(214, 3, -440)],
	"cold": [Vector3(309, 2.2, -470), Vector3(312, 3.6, -430)],
	"tannery": [Vector3(-186, 2.4, -356), Vector3(-206, 3, -325)],
	"shrine": [Vector3(-306, 2.4, -356), Vector3(-311, 7, -318)],
	"holdouts": [Vector3(313, 2.4, -360), Vector3(308, 3.4, -330)],
	"church": [Vector3(-290, 2.0, -4), Vector3(-316, 14, -50)],
	"nave": [Vector3(-310, 2.4, -30), Vector3(-310, 3.6, -62)],
	"hospital": [Vector3(292, 2.4, -4), Vector3(314, 11, -40)],
	"ward": [Vector3(312, 1.9, -31), Vector3(322, 1.8, -48)],
	"drivein": [Vector3(-190, 2.4, 108), Vector3(-212, 8, 170)],
	"st_jude": [Vector3(-190, 2.0, -122), Vector3(-226, 9, -168)],
	"interchange": [Vector3(-226, 11.8, -171), Vector3(-262, 17, -160)],
	"high_line": [Vector3(-255.4, 18.8, -128), Vector3(-262, 17.4, -172)],
	"levee": [Vector3(3, 1.9, -338), Vector3(-20, 11, -372)],
	"avenue": [Vector3(-280, 1.9, -270), Vector3(-200, 7, -262)],
	"dock_street": [Vector3(-346, 1.9, -100), Vector3(-430, 8, -106)],
	"mercy_row": [Vector3(268, 1.9, -30), Vector3(262, 9, -110)],
	"lake_road": [Vector3(262, 1.9, 60), Vector3(256, 12, 130)],
	"court": [Vector3(-206, 1.9, -36), Vector3(-214, 6, -66)],
	"over": [Vector3(-90, 95, -60), Vector3(-300, 0, -330)],
	"over_e": [Vector3(120, 95, -330), Vector3(330, 0, -560)],
}

static func build(s) -> void:
	var whole: Node3D = s.root
	var built := Node3D.new()
	built.name = "DeadTown"
	whole.add_child(built)
	s.root = built
	var models = preload("res://vault/neon_kit.gd").new(built)
	var nobody = preload("res://civilians.gd").new()
	nobody.name = "Nobody"
	built.add_child(nobody)
	var k: Kit = Kit.new(built, 6661)
	k.setup(s, models, nobody)
	for side in [-1, 1]:
		for col in 3:
			for row in County.AVENUES.size() - 1:
				_block(k, side, col, row)
	Lines.dress(k)
	_centre(k)
	k.at(0, 0, 0)
	k.commit()
	models.commit()
	County.tile_boxes(k.cars_root)
	s.join_static(k.cars_root, 240.0, false)
	built.set_meta("neon", k.neon)
	preload("res://vault/redline_city.gd")._pools(s, k.pools)
	for node in built.find_children("*", "MeshInstance3D", true, false):
		if str(node.name).begins_with("Yard_") and not str(node.name).begins_with("Yard_concrete"):
			node.visibility_range_end = 330.0
	s.root = whole

static func _put(k: Kit, kind: String, w: float, d: float, n: int) -> void:
	k.foreign = true
	match kind:
		"red_shops": Red.shops(k, w, d, n)
		"red_brick": Red.brick(k, w, d, n)
		"red_tower": Red.tower(k, w, d, n)
		"red_office": Red.office(k, w, d, n)
		"red_capsule": Red.capsule(k, w, d, n)
		"red_shed": Red.shed(k, w, d, n)
		"red_unit": Red.unit(k, w, d, n)
		"zakkyo": Night.zakkyo(k, w, d, n)
		"night_shops": Night.shops(k, w, d, n)
		"pachinko": Night.pachinko(k, w, d, n)
		"konbini": Night.konbini(k, w, d, n)
		"mansion": Night.mansion(k, w, d, n)
		"house": Night.house(k, w, d, n)
		"danchi": Night.danchi(k, w, d, n)
		"play": Night.playground(k, w, d, n)
		"garden": Night.allotment(k, w, d, n)
		"yokocho": Night.yokocho(k, w, d, n)
		"backyard": Red.backyard(k, w, d, n)
		"court": Red.court(k, w, d, n)
		"cars": Red.cars(k, w, d, n)
		"containers": Red.yard(k, w, d, n)
		"tanks": Red.tanks(k, w, d, n)
		"motel": Red.motel(k, w, d)
		"fuel": Red.fuel(k, w, d)
		"alley": Red.alley(k, w, d, n)
	k.foreign = false

# A frontage of three lots, `z` its middle, looking along `yaw`; the gaps between them are lanes through.
static func _front(k: Kit, x: float, z: float, deep: float, yaw: float, kinds: Array, n: int) -> void:
	for i in 3:
		k.rng.seed = 7000 + n * 17 + i
		k.at(x + (i - 1) * 24.5, 0.08, z, yaw)
		_put(k, kinds[(n + i * 2) % kinds.size()], 20.0, deep, n * 3 + i)
		if (n + i) % 3 == 0:
			k.boarded(Vector3(k.rng.randf_range(-5, 5), 1.7, deep * 0.5 - 0.35), 3.0, 2.6)
		if (n * 5 + i) % 4 < 2:
			k.shine(Vector3(k.rng.randf_range(-5, 5), 0.0, deep * 0.5 + 1.6), [Kit.SICK, Kit.HELL, Kit.SICK, Kit.PALE][(n + i) % 4], 6.5, 0.32)
		if i < 2:
			k.at(x + (i - 0.5) * 24.5, 0.08, z)
			var over := Vector3(0, 5.5 + (n + i) % 3, 0)
			k.wire(over + Vector3(-2.4, 0, 0), over + Vector3(2.4, 0.6, 0), 0.4)
			if (n + i) % 2: k.side_of_meat(over + Vector3(0, -0.4, 0), 0.9, n)
			k.lit(over + Vector3(-2.0, -1.4, 0), Vector3(0.12, 0.24, 0.3), Kit.HELL if (n + i) % 3 else Kit.SICK, 1.1)

static func _block(k: Kit, side: int, col: int, row: int) -> void:
	var x: float = side * (210.0 + 100.0 * col)
	var lo: float = County.AVENUES[row]
	var hi: float = County.AVENUES[row + 1]
	var n := row * 6 + col * 2 + (1 if side > 0 else 0)
	k.rng.seed = 7000 + n * 331
	var gx := 20.0 if col == 0 else 0.0
	if [side, col, row] == [-1, 2, 2]: gx = -5.5      # beside the stair to the line, not into it
	match row:
		0, 1, 2:       # yards and works, entered from the south; a depot stands along their north side
			var z0 := lo + 13.0
			var z1 := hi - 38.0
			k.at(x, 0.08, (z0 + z1) * 0.5, PI)
			_yard(k, YARDS[[side, col, row]], 70.0, z1 - z0, -gx, n)
		3, 4:          # downtown: one deep row, fronts to either avenue
			_front(k, x, (lo + hi) * 0.5, 17.5, 0.0 if (row + col) % 2 else PI, STREET["downtown_w" if side < 0 else "downtown_e"], n)
		5:             # the railway behind, a square before the station, shops on the street
			_front(k, x, -121.0, 19.0, 0.0, STREET["dock" if side < 0 else "mercy"], n)
			k.at(x, 0.08, -147.5, PI)
			if col == 1:
				k.at(x, 0.08, -147.5)
				_put(k, "yokocho", 44.0, 27.0, n)
			else: Places.square(k, 74.0, 28.0, 0.0, "%s SQUARE" % County.STOPS[_stop(x)])
		6:             # two frontages and a court between; St Jude's and Mercy General have a block each
			if col == 1:
				k.at(x, 0.08, -50.0)
				if side < 0: Places.church(k, 74.0, 78.0, 0.0)
				else: Places.hospital(k, 74.0, 78.0, 0.0)
				return
			_front(k, x, -21.0, 19.0, 0.0, STREET["dock" if side < 0 else "mercy"], n)
			_front(k, x, -79.0, 19.0, PI, STREET["dock" if side < 0 else "mercy"], n + 3)
			_court(k, x, -50.0, 34.0, n)
		7:
			_front(k, x, 21.0, 19.0, PI, STREET["lake" if col else "dock"], n)
			_front(k, x, 73.0, 19.0, 0.0, STREET["lake"], n + 2)
			_court(k, x, 47.0, 28.0, n)
		8:
			if col == 0 and side < 0:
				k.at(x, 0.08, 139.0, PI)
				Places.drivein(k, 70.0, 68.0, -gx)
			elif col == 0:
				k.at(x - 17.0, 0.08, 118.0, PI)
				_put(k, "motel", 32.0, 24.0, n)
				k.at(x + 17.0, 0.08, 118.0, PI)
				_put(k, "fuel", 32.0, 24.0, n)
				k.at(x, 0.08, 150.0)
				_put(k, "cars", 60.0, 30.0, n)
				k.at(x - 24.0, 0.08, 150.0, PI)
				k.diner(Vector3.ZERO, "THE LAST SUPPER")
			else:
				_front(k, x, 115.0, 19.0, PI, STREET["lake"], n)
				k.at(x, 0.08, 138.0)
				_put(k, "garden", 66.0, 20.0, n)

static func _stop(x: float) -> int:
	var best := 0
	var gap := INF
	for at in County.STOPS:
		if absf(x - at) < gap:
			gap = absf(x - at)
			best = at
	return best

static func _yard(k: Kit, kind: String, w: float, d: float, gx: float, n: int) -> void:
	match kind:
		"sidings": Places.sidings(k, w, d, gx)
		"furnace": Places.furnace(k, w, d, gx)
		"boneyard": Places.boneyard(k, w, d, gx)
		"fair": Places.fair(k, w, d, gx)
		"graveyard": Places.graveyard(k, w, d, gx)
		"pens": Places.pens(k, w, d, gx)
		"silos": Places.silos(k, w, d, gx)
		"camp": Places.camp(k, w, d, gx)
		"cold": Places.cold(k, w, d, gx)
		"tannery": Places.tannery(k, w, d, gx)
		"shrine": Places.shrine(k, w, d, gx)
		"holdouts": Places.holdouts(k, w, d, gx)
		"market": Places.square(k, w, d, gx, "TANNERY MARKET")
		"furnace_yard":
			_put(k, "tanks", 48.0, 40.0, n)
			k.bones(Vector3(-28, 0, -20), 5.0, 26)
			k.bones(Vector3(28, 0, -18), 4.0, 20)
		_: _put(k, kind, 48.0, minf(d, 46.0), n)

# The middle of a block: washing nobody took in, a playground, flats round a yard, a pit of candles.
static func _court(k: Kit, x: float, z: float, d: float, n: int) -> void:
	k.at(x, 0.08, z)
	Places.ground(k, 78.0, d, Kit.SLAB, Color(0.36, 0.34, 0.34))
	k.at(x - 24.0, 0.08, z)
	_put(k, ["danchi", "play", "backyard", "garden"][n % 4], 24.0, d - 8.0, n)
	k.at(x + 24.0, 0.08, z, PI)
	_put(k, ["backyard", "danchi", "garden", "play"][n % 4], 24.0, d - 8.0, n + 1)
	k.at(x, 0.08, z)
	k.rng.seed = 7700 + n
	match n % 3:
		0:
			k.candles(Vector3(0, 0, -4), 3.0, 34)
			Places.hog(k, Vector3(0, 1.4, -4), 0.0, 1.4, Color(0.34, 0.29, 0.25), "concrete")
			k.light(Vector3(0, 6, 0), Vector3(0, 0, -4), 12, 5.0, Kit.HELL, 60)
		1:
			k.cage(Vector3(-4, 0, -4))
			k.cage(Vector3(4, 0, -5), Vector3(2.4, 2.2, 2.4), 0.3, false)
			k.brazier(Vector3(0, 0, -6))
		2:
			k.meat_rail(Vector3(-6, 0, -5), Vector3(6, 0, -5))
			k.trough(Vector3(0, 0, -7), 5.0)
			k.light(Vector3(0, 6, -3), Vector3(0, 0, -5), 12, 4.0, Kit.SICK, 60)

# Downtown, where everybody wakes: poles and wires, tram-stop litter, a checkpoint nobody mans, and a
# gibbet of sides at each end of Main Street.
static func _centre(k: Kit) -> void:
	k.rng.seed = 6012
	k.at(0, 0, 0)
	for z: float in [-198.0, -222.0, -238.0, -262.0]:
		var last := Vector3.INF
		for x in range(-88, 89, 22):
			if absf(x) < 5 or absf(absf(x) - 27) < 5 or absf(absf(x) - 80) < 5: continue
			var at := Vector3(x, 0, z + (4.6 if z in [-198.0, -238.0] else -4.6))
			k.pole(at, PI / 2, 8.0)
			if last != Vector3.INF:
				for off in [-0.85, 0.85]: k.wire(last + Vector3(0, 7.6, off), at + Vector3(0, 7.6, off), 0.9)
			last = at
	for s in [-1.0, 1.0]:
		k.sandbags(Vector3(s * 92, 0, -236), Vector3(s * 92, 0, -242), 4)
		k.sandbags(Vector3(s * 92, 0, -218), Vector3(s * 92, 0, -224), 4)
		k.car(Vector3(s * 86, 0, -215), 0.6 * s)
		k.candles(Vector3(s * 24.0, 0.02, -235.0), 1.0, 12)
		k.meat_rail(Vector3(s * 31.5, 0, -293), Vector3(s * 46, 0, -293))
		k.meat_rail(Vector3(s * 31.5, 0, -286), Vector3(s * 46, 0, -286))
		for i in 3: k.cage(Vector3(s * (54 + i * 4), 0, -290), Vector3(2.4, 2.2, 2.4), 0.1 * i, i != 1)
		k.bones(Vector3(s * 60, 0, -298), 3.4, 24)
		k.tree(Vector3(s * 88, 0, -300), 1.7)
		k.tree(Vector3(s * 34, 0, -302), 1.4)
	k.board("DOWNTOWN  /  ALL TRAINS", Vector3(-17, 5.0, -183.0), 0, 0.7, Kit.SICK, Color(0.10, 0.08, 0.06), 12)
