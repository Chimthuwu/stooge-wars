extends RefCounted
# Hobb County before the hogs: the Hogpocalypse's own town as an ordinary part of the big city, east of
# East Drive. Its avenues, its yards and the places people know (the church, the hospital, the fair, the
# drive-in, the foundry, the mill) stand where they stand there, drawn from the same pieces through the
# same kit with the horror switched off (vault/hog_kit.gd, `calm`). Fogbound and the bayou are districts
# of their own (metro/plan.gd); what grows and who walks in them is dressed here.
const Fabric = preload("res://metro/fabric.gd")
const Hog := preload("res://vault/hog_kit.gd")
const Yards := preload("res://vault/hog_places.gd")
const Night := preload("res://vault/midnight_blocks.gd")
const Red := preload("res://vault/redline_blocks.gd")
const Places := preload("res://metro/places.gd")
const Life := preload("res://metro/life.gd")

const WEST := [1110.0, 1210.0, 1310.0, 1410.0]
const EAST := [2030.0, 1930.0, 1830.0, 1730.0]      # from the outside in, like the west
const ROWS := [-616.0, -496.0, -376.0, -286.0, -236.0, -186.0, -116.0, -6.0, 88.0, 180.0]
const MIDDLE := [1410.0, 1490.0, 1570.0, 1650.0, 1730.0]
# The yards north of town, outer column first: [kind, whose piece it is].
const YARDS := {
	"w0": ["tanks", "furnace", "sidings"], "w1": ["containers", "silos", "pens"], "w2": ["boneyard", "park", "tannery"],
	"e0": ["pens", "graveyard", "fair"], "e1": ["containers", "cold", "cars"], "e2": ["boneyard", "market", "square"]}
const HEARTS := ["market", "play", "yokocho", "garden", "court", "park", "backyard", "plaza"]

static func build(k, hog) -> void:
	for side in 2:
		var xs: Array = EAST if side else WEST
		for col in 3:
			for r in ROWS.size() - 1:
				var xa: float = minf(xs[col], xs[col + 1])
				var xb: float = maxf(xs[col], xs[col + 1])
				_block(k, hog, Fabric.block(xa, xb, ROWS[r], ROWS[r + 1]), side, col, r)
	# Hobb's own main streets, between the two halves.
	for i in 4:
		for r in [3, 4]: _twin(k, Fabric.block(MIDDLE[i], MIDDLE[i + 1], ROWS[r], ROWS[r + 1]), "hobb", 1200 + i * 10 + r)
	# The ground between East Drive and the county line: one thin block all the way down.
	for r in ROWS.size() - 1:
		var b: Rect2 = Fabric.block(1050.0, 1110.0, ROWS[r], ROWS[r + 1])
		if b.size.y < 34.0: _twin(k, b, "hobb", 1300 + r)
		else:
			Fabric.row(k, Rect2(b.position.x, b.position.y, b.size.x * 0.5 - 0.6, b.size.y), -PI / 2, "eastside", 1320 + r)
			Fabric.row(k, Rect2(b.get_center().x + 0.6, b.position.y, b.size.x * 0.5 - 0.6, b.size.y), PI / 2, "hobb_homes" if r > 5 else "eastside", 1340 + r)
	_fogbound(k)
	_lakefront(k)
	_greens(k)
	k.at(0, 0, 0)

# Two rows back to back.
static func _twin(k, b: Rect2, quarter: String, salt: int) -> void:
	var half := b.size.y * 0.5 - 0.3
	Fabric.row(k, Rect2(b.position.x, b.position.y, b.size.x, half), PI, quarter, salt)
	Fabric.row(k, Rect2(b.position.x, b.position.y + half + 0.6, b.size.x, half), 0.0, quarter, salt + 1)

static func _block(k, hog, b: Rect2, side: int, col: int, r: int) -> void:
	var salt := 1000 + side * 100 + col * 20 + r
	var c := b.get_center()
	match r:
		0, 1, 2:
			var deep := 24.0 if r < 2 else 17.0
			Fabric.row(k, Rect2(b.position.x, b.end.y - deep, b.size.x, deep), 0.0, "works" if r < 2 else "eastside", salt)
			var d := b.size.y - deep - 1.5
			_yard(k, hog, YARDS[("e" if side else "w") + str(r)][col], Vector3(c.x, 0.04, b.position.y + d * 0.5), b.size.x, d, salt)
		3, 4: _twin(k, b, "hobb", salt)
		5: Fabric.fill(k, b, "eastside", HEARTS[(col * 3 + side) % 8], salt, 17.0)
		6:
			if col == 1:
				hog.rng.seed = salt
				hog.at(c.x, 0.04, c.y)
				if side: Yards.hospital(hog, minf(b.size.x, 74.0), 78.0, 0.0)
				else:
					Yards.church(hog, minf(b.size.x, 74.0), 78.0, 0.0)
					# The spire it had.
					hog.drum("paint", Vector3(-12.5, 20.0, 17.0), 4.7, 0.05, 15.0, Color(0.24, 0.27, 0.32), false, 8)
					hog.box("concrete", Vector3(-12.5, 20.1, 17.0), Vector3(7.2, 0.6, 7.2), Color(0.52, 0.50, 0.47), false)
					hog.tube("metal", Vector3(-12.5, 34.5, 17.0), Vector3(-12.5, 37.4, 17.0), 0.09, Color(0.75, 0.6, 0.25), false, 6)
					hog.tube("metal", Vector3(-13.4, 36.4, 17.0), Vector3(-11.6, 36.4, 17.0), 0.09, Color(0.75, 0.6, 0.25), false, 6)
				Fabric.row(k, Rect2(b.position.x, b.position.y, b.size.x, 9.6), PI, "avenue", salt)
			else: Fabric.fill(k, b, "oldtown" if side == 0 else "west", HEARTS[(col * 2 + 1 + side * 3) % 8], salt, 17.0)
		7: Fabric.fill(k, b, "hobb_homes" if col < 2 else "oldtown", HEARTS[(col * 3 + side * 2 + 1) % 8], salt, 17.0)
		8:
			if col == 2 and side == 0:
				hog.rng.seed = salt
				hog.at(c.x, 0.04, c.y, PI)
				Yards.drivein(hog, minf(b.size.x, 72.0), b.size.y - 1.0, 20.0)
				_picture(hog, -(b.size.y - 1.0) * 0.5 + 3.0)
			elif col == 2:
				k.rng.seed = salt
				k.at(c.x - 18.0, 0.03, b.position.y + 13.0, PI)
				Fabric.put(k, "red_motel", 34.0, 24.0, salt)
				k.at(c.x + 18.0, 0.03, b.position.y + 13.0, PI)
				Fabric.put(k, "fuel", 32.0, 24.0, salt)
				k.at(c.x, 0.03, b.end.y - 17.0)
				Fabric.put(k, "cars", minf(62.0, b.size.x), 30.0, salt)
			else: Fabric.fill(k, b, "hobb_homes", ["garden", "play"][col], salt, 18.0)

static func _yard(k, hog, kind: String, at: Vector3, w: float, d: float, n: int) -> void:
	hog.rng.seed = 7000 + n * 13
	k.rng.seed = 7000 + n * 13
	hog.at(at.x, at.y, at.z, PI)
	k.at(at.x, at.y, at.z, PI)
	var pw := minf(w, 74.0)
	match kind:
		"sidings": Yards.sidings(hog, pw, d, -20.0)
		"furnace": Yards.furnace(hog, pw, d, 0.0)
		"silos": Yards.silos(hog, pw, d, 0.0)
		"pens": Yards.pens(hog, pw, d, 0.0)
		"tannery": Yards.tannery(hog, pw, d, -20.0)
		"boneyard": Yards.boneyard(hog, pw, d, 0.0)
		"fair": Yards.fair(hog, pw, d, -20.0)
		"graveyard": Yards.graveyard(hog, pw, d, 0.0)
		"cold": Yards.cold(hog, pw, d, 0.0)
		"square": Yards.square(hog, pw, d, 0.0, "TANNERY MARKET")
		_: Fabric.put(k, kind, minf(w, 60.0) if kind in ["tanks", "containers"] else w, d, n)

# Tonight at the Starvue: a road, some mountains and the sun going down.
static func _picture(hog, z: float) -> void:
	for i in 10: hog.lit(Vector3(0, 4.3 + i * 1.18, z), Vector3(28.6, 1.19, 0.1), Color(0.95, 0.42, 0.22).lerp(Color(0.16, 0.14, 0.40), i / 9.0), 0.7)
	hog.drum("glow", Vector3(4.0, 9.0, z + 0.02), 0.1, 0.1, 0.01, Color(1, 0.9, 0.6, 0.0), false, 6)
	hog.blob("glow", Vector3(4.0, 9.0, z + 0.03), Vector3(5.4, 5.4, 0.1), Color(1.0, 0.82, 0.42, 1.0))
	for i in 9: hog.box("paint", Vector3(-12.4 + i * 3.1, 5.6, z + 0.1), Vector3(3.6, 3.6 + (i * 5 % 4) * 0.5, 0.06), Color(0.05, 0.035, 0.09), false, Vector3(0, 0, 0.785))
	hog.box("paint", Vector3(0, 4.5, z + 0.14), Vector3(28.6, 1.7, 0.06), Color(0.05, 0.035, 0.09), false)
	for i in 5: hog.lit(Vector3(0.4 - i * 0.16, 3.8 + i * 0.36, z + 0.19), Vector3(0.7 - i * 0.12, 0.2, 0.03), Color(1.0, 0.9, 0.6), 0.8)

# Who is about in Fogbound: its high street, the arcade's forecourt, the terminal.
static func _fogbound(k) -> void:
	k.at(0, 0, 0)
	k.rng.seed = 620
	for i in 26:
		var x := 1452.0 + i * 9.2
		var z: float = [3.5, -15.5, 5.0, -17.0][i % 4]
		k.person("walk", Vector3(x, 0.05, z), 0.0, Vector3(x + (34.0 if i % 2 else -34.0), 0.05, z))
	for x: float in [1462.0, 1476.0, 1497.0, 1541.0, 1558.0, 1626.0, 1644.0, 1672.0]: k.car(Vector3(x, 0.03, 1.4 if int(x) % 2 else -13.4), PI / 2)
	for x: float in [1470.0, 1510.0, 1550.0, 1610.0, 1636.0, 1664.0]: k.planter(x - 1.6, x + 1.6, -19.6, -18.2, 0.03)
	Life.plaza(k, Rect2(1532, -30, 34, 9), ["tables", "cart", "ring"], 11.0, 21)
	Life.plaza(k, Rect2(1448, -96, 26, 22), ["truck", "tables", "stall"], 11.0, 22)
	Life.plaza(k, Rect2(1606, -160, 80, 26), ["picnic", "ring", "picnic", "easel"], 15.0, 23)
	for i in 44:
		var p := Vector3(k.rng.randf_range(1436, 1704), 0, k.rng.randf_range(-168, -116))
		if absf(p.x - 1570.0) < 14.0 or absf(p.z + 158.0) < 7.0 or (p.x > 1534 and p.x < 1560) or p.x > 1604 and p.x < 1688 and p.z < -132: continue
		_grow(k, p, i)

# Between Fogbound and Lake Road: lawns, a walk to the ferry, somewhere to sit and look at the water.
static func _lakefront(k) -> void:
	k.at(0, 0, 0)
	k.rng.seed = 1701
	k.floor_(1430, 1710, 106, 166, k.GRASS, Color(0.27, 0.42, 0.20), 0.022)
	for z in [112.0, 158.0]: k.floor_(1430, 1710, z - 2.0, z + 2.0, k.PAVING, Fabric.WALK, 0.03)
	for x in [1445.0, 1500.0, 1555.0, 1650.0, 1695.0]: k.floor_(x - 1.6, x + 1.6, 114, 156, k.PAVING, Fabric.WALK, 0.032)
	for r: Rect2 in [Rect2(1449, 116, 48, 38), Rect2(1504, 116, 48, 38), Rect2(1612, 116, 36, 38), Rect2(1655, 116, 37, 38)]:
		Life.plaza(k, r, ["picnic", "ring", "tables", "easel", "sculpture", "picnic", "chess", "cart"], 13.0, int(r.position.x) % 40)
	for i in 20:
		var x := 1434.0 + i * 14.3
		if absf(x - 1597.0) < 13.0: continue
		k.tree(Vector3(x, 0, 163.0), k.rng.randf_range(1.0, 1.5), [Color(0.19, 0.37, 0.16), Color(0.44, 0.34, 0.12), Color(0.24, 0.40, 0.15)][i % 3])
		if i % 2: k.seat(Vector3(x + 6.0, 0.03, 109.0), 0.0, i % 3)
	# The bay: a promenade below Lake Road, then sand.
	k.at(0, 0, 0)
	for x in range(1140, 2050, 24):
		if x % 72 == 0: Life.plaza(k, Rect2(x, 196, 22, 14), ["cart", "tables", "stall", "ring", "truck", "show"], 9.0, x % 37)
		else: k.lamp(Vector3(x, 0, 210.0), 1.6, PI, x % 48 != 0, 5.4)
	Places.beach(k, 1130.0, 2056.0, 214.0, 3)

# Trees in leaf round Fogbound and the bayou, and along the edge of town, where the map had cones.
static func _greens(k) -> void:
	k.at(0, 0, 0)
	k.rng.seed = 8721
	for i in 150:
		var side := -1.0 if i % 2 else 1.0
		var x: float = 1570.0 + side * k.rng.randf_range(129.5, 143.0)
		var z: float = k.rng.randf_range(-100.0, 88.0)
		if absf(z + 6.0) < 17.0 or absf(z - 62.0) < 14.0: continue
		_grow(k, Vector3(x, 0, z), i)
	for i in 70: _grow(k, Vector3(k.rng.randf_range(1424, 1716), 0, k.rng.randf_range(-314, -299)), i)
	for i in 60:
		var x: float = k.rng.randf_range(1424, 1716)
		if absf(x - 1570.0) > 14.0: _grow(k, Vector3(x, 0, k.rng.randf_range(-604, -565)), i)
	for i in 240:
		var p := Vector3(k.rng.randf_range(2046, 2126), 0, k.rng.randf_range(-700, 205)) if i % 2 else Vector3(k.rng.randf_range(1064, 2126), 0, k.rng.randf_range(-720, -632))
		_grow(k, p, i)

static func _grow(k, p: Vector3, i: int) -> void:
	if i % 3 == 0: Night.pine(k, p, k.rng.randf_range(0.9, 1.7))
	else: k.tree(p, k.rng.randf_range(1.0, 1.9), [Color(0.17, 0.32, 0.13), Color(0.23, 0.38, 0.15), Color(0.40, 0.33, 0.12)][i % 7 % 3])
