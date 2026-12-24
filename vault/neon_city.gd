extends RefCounted
# The last coat on Neon Shores, poured through the city kit once everything else stands: windows with
# rooms behind them, dressed back walls, street lamps and the light they throw, awninged shopfronts on
# the north row, the ferry's decks and the finish in the Mirage's bedrooms. Nothing here blocks a way.

const Kit := preload("res://vault/city_kit.gd")
const PINK := Color(1.0, 0.28, 0.58)
const CYAN := Color(0.25, 0.95, 0.88)
const AMBER := Color(1.0, 0.68, 0.25)
const NEONS := [PINK, CYAN, AMBER, Color(0.45, 0.6, 1.0)]
const CREAM := Color(0.72, 0.66, 0.60)

static func soft(hex: String, by := 0.74) -> Color:
	var c := Color(hex)
	return Color(c.r * by, c.g * by, c.b * by)

static func build(k: Kit, s) -> void:
	k.at(0, 0, 0)
	k.rng.seed = 1313
	for part: Callable in [streets, hotels, lobbies, club, coral, aquarium, ferry, bedrooms, garage, walkers]:
		k.at(0, 0, 0)
		part.call(k, s)

# ------------------------------------------------------------------ streets

static func streets(k: Kit, _s) -> void:
	# The lamps that stand on Flamingo Way and round the ring already; here is their light.
	for x in range(-204, 210, 24):
		for side in [-1.0, 1.0]:
			if absf(x) < 14 or absf(absf(x) - 125.0) < 12 or absf(absf(x) - 36.0) < 4 or absf(absf(x) - 91.0) < 4:
				continue
			k.pool(Vector3(x, 0, side * 7.6), true, 9.0)
	# The cross streets had none.
	for cx: float in [-125.0, 0.0, 125.0]:
		var half := 9.2 if cx == 0.0 else 7.0
		for z in [-72.0, -48.0, -24.0, 24.0, 40.0, 72.0]:
			for d in [-1.0, 1.0]:
				if (int(z) / 8 + int(d)) % 2 == 0:
					continue
				k.lamp(Vector3(cx + d * half, 0, z + 4.0), 1.8, -d * PI / 2, true, 6.4)
	for x in range(-216, 220, 24):
		if absf(x) < 14 or absf(absf(x) - 125.0) < 12:
			continue
		k.lamp(Vector3(x, 0, 91.6), 2.2, 0.0, true, 7.2)
		k.lamp(Vector3(x + 12.0, 0, -117.4) if absf(absf(x + 12.0) - 125.0) > 12 and absf(x + 12.0) > 12 else Vector3(x, 0, -117.4), 2.2, 0.0, true, 7.2)
	for z in range(-88, 92, 22):
		if absf(z) < 14:
			continue
		for d in [-1.0, 1.0]:
			k.lamp(Vector3(d * 217.4, 0, z), 2.2, d * PI / 2, true, 7.2)
	# Somewhere to wait.
	for x in [-160.0, -88.0, -32.0, 32.0, 88.0, 160.0]:
		if absf(absf(x) - 88.0) > 2:
			k.seat(Vector3(x, 0, -12.6), 0.0, 1 + int(absf(x)) % 2)
		k.bin(Vector3(x + 2.6, 0, 12.2))

# ------------------------------------------------------------------ hotels

static func hotels(k: Kit, _s) -> void:
	var tints := ["f4a6b0", "7fd6cc", "e8ecf6", "ffc27a"]
	for i in 4:
		var x0: float = [-115.0, -60.0, 12.0, 67.0][i]
		var x1 := x0 + 48.0
		var col := soft(tints[i], 0.70)
		# The podium's back and sides: a glazed ground floor between piers.
		k.front(Vector3(x1, 0, -84.06), Vector3(x0, 0, -84.06), 4.4, Kit.LOBBY, col, -1.0, 1)
		for run: Array in [[-83.6, -40.2], [-33.8, -20.8]]:
			k.front(Vector3(x1 + 0.05, 0, run[1]), Vector3(x1 + 0.05, 0, run[0]), 4.4, Kit.LOBBY, col, -1.0, 1)
			k.front(Vector3(x0 - 0.05, 0, run[0]), Vector3(x0 - 0.05, 0, run[1]), 4.4, Kit.LOBBY, col, -1.0, 1)
		for n in 7:
			var x := lerpf(x0 + 0.4, x1 - 0.4, n / 6.0)
			k.box("concrete", Vector3(x, 2.5, -84.3), Vector3(0.7, 5.0, 0.6), CREAM, false)
			k.lit(Vector3(x, 3.0, -84.63), Vector3(0.14, 2.6, 0.05), NEONS[i], 0.8)
		k.box("concrete", Vector3((x0 + x1) * 0.5, 4.7, -84.9), Vector3(48.4, 0.24, 1.9), CREAM, false)
		k.lit(Vector3((x0 + x1) * 0.5, 4.7, -85.87), Vector3(48.4, 0.14, 0.05), NEONS[i], 0.9)
		k.lit(Vector3((x0 + x1) * 0.5, 4.55, -84.9), Vector3(44, 0.04, 0.3), AMBER, 0.7)
		k.board(["MIRAGE", "FLAMINGO", "AZURE", "SOLARIS"][i] + "  -  DELIVERIES", Vector3((x0 + x1) * 0.5, 5.6, -84.2), PI, 0.6, NEONS[i])
		k.planter(x0 + 8.0, x0 + 14.0, -87.0, -86.0)
		k.planter(x1 - 14.0, x1 - 8.0, -87.0, -86.0)
		k.vending(Vector3(x0 + 20.0, 0, -84.9), PI)
		for z in [-83.0, -62.0, -42.0]:      # laundry vans' side: units and pipes
			k.aircon(Vector3(x1 + 0.1, 5.6, z), PI / 2)
	# The Mirage's bedroom floor, outside.
	var rose := soft("f4a6b0", 0.70)
	k.front(Vector3(-69, 5.0, -82.05), Vector3(-113, 5.0, -82.05), 3.2, Kit.BALCONY, rose, -1.0, 1)
	k.front(Vector3(-68.95, 5.0, -60), Vector3(-68.95, 5.0, -82), 3.2, Kit.BALCONY, rose, -1.0, 1)
	k.front(Vector3(-113.05, 5.0, -82), Vector3(-113.05, 5.0, -60), 3.2, Kit.BALCONY, rose, -1.0, 1)
	# Solaris: twenty flats a floor round the drum, a rail on every balcony.
	var gold := soft("ffc27a", 0.72)
	for n in 20:
		var a := TAU * n / 20.0
		var b := TAU * (n + 1) / 20.0
		var c := Vector3(91, 5, -71)
		k.front(c + Vector3(sin(a), 0, cos(a)) * 12.35, c + Vector3(sin(b), 0, cos(b)) * 12.35, 35.2, Kit.BALCONY, gold, -1.0, 11)
		for f in range(1, 11):
			var m := (a + b) * 0.5
			k.box("glass", c + Vector3(sin(m) * 13.0, f * 3.2 + 0.65, cos(m) * 13.0), Vector3(4.05, 0.9, 0.05), Color(0.55, 0.42, 0.26), false, Vector3(0, m, 0))
	# Dressed terraces: rows of planting along the glass.
	for i in 4:
		var x0: float = [-115.0, -60.0, 12.0, 67.0][i]
		for d in [6.5, 37.0]:
			k.planter(x0 + d, x0 + d + 4.5, -22.4, -21.3, 5.0)

# ------------------------------------------------------------------ aquarium

# Islands in the open middle of each lobby: a rug, a ring of sofas, a planter and people waiting. The carpet
# up the middle and the way across between the side doors (z -44..-30) stay clear.
static func lobbies(k: Kit, _s) -> void:
	for i in 4:
		var mid: float = [-115.0, -60.0, 12.0, 67.0][i] + 24.0
		var cloth: Color = [Color(0.52, 0.16, 0.26), Color(0.10, 0.38, 0.38), Color(0.18, 0.24, 0.48), Color(0.58, 0.32, 0.12)][i]
		for d in [-1.0, 1.0]:
			for z in [-52.0, -26.0]:
				var c := Vector3(mid + d * 9.0, 0, z)
				k.drum("paint", c, 3.1, 3.1, 0.035, cloth * 0.55, false, 32, cloth * 0.55)
				k.drum("paint", c, 2.8, 2.8, 0.042, CREAM * 0.8, false, 32, CREAM * 0.8)
				k.drum("paint", c, 2.6, 2.6, 0.05, cloth * 0.75, false, 32, cloth * 0.75)
				k.drum("concrete", c, 0.75, 0.9, 0.7, CREAM, true, 16, Color(0.14, 0.10, 0.08))
				k.drum("glow", c + Vector3.UP * 0.62, 0.92, 0.92, 0.05, NEONS[i], false, 20)
				for n in 9:
					var a := n * TAU / 9.0
					k._clump(c + Vector3(cos(a) * 0.35, 0.95 + 0.25 * (n % 3), sin(a) * 0.35), 0.34, Color(0.16, 0.36, 0.20))
				for side in [-1.0, 1.0]:
					var at_ := c + Vector3(0, 0, side * 1.95)
					k.box("paint", at_ + Vector3(0, 0.22, 0), Vector3(2.5, 0.44, 0.8), cloth)
					k.box("paint", at_ + Vector3(0, 0.6, -side * 0.42), Vector3(2.5, 0.76, 0.2), cloth * 0.85)
					for x in [-1.32, 1.32]:
						k.box("paint", at_ + Vector3(x, 0.34, 0), Vector3(0.16, 0.68, 0.9), cloth * 0.7, false)
					if (i + int(side + d) + int(z)) % 3 != 0:
						k.sitter(at_ + Vector3(-0.6, 0.44, side * 0.1), 0.0 if side > 0 else PI, 0.44, 0.25)
					if (i + int(side - d)) % 2 == 0:
						k.sitter(at_ + Vector3(0.6, 0.44, side * 0.1), 0.0 if side > 0 else PI, 0.44, 0.25)
				k.box("paint", c + Vector3(d * 2.2, 0.35, 0.2), Vector3(0.45, 0.7, 0.8), cloth * 0.5)
			# A brass inlay beside the carpet, and cases by the front door.
			k.box("metal", Vector3(mid + d * 4.4, 0.03, -42.0), Vector3(0.12, 0.02, 44.0), Color(0.80, 0.62, 0.30), false)

# Club Undertow's aisle: light let into the floor and rings of tube hung over it.
static func club(k: Kit, _s) -> void:
	for z in [47.6, 54.4]:
		for x in range(-166, -138, 4):
			k.lit(Vector3(x + 1.6, 0.05, z), Vector3(3.2, 0.03, 0.1), PINK if z < 50.0 else CYAN, 0.9)
	for i in 6:
		var c := Vector3(-141.5 - i * 4.6, 6.2, 51.0)
		var col: Color = NEONS[i % 4]
		for n in 20:
			var a := n * TAU / 20.0
			var b := (n + 1) * TAU / 20.0
			k.tube("glow", c + Vector3(cos(a), 0, sin(a)) * 1.7, c + Vector3(cos(b), 0, sin(b)) * 1.7, 0.045, col, false, 5)
		for a in [0.5, 2.6, 4.7]:
			k.tube("paint", c + Vector3(cos(a), 0, sin(a)) * 1.7, c + Vector3(cos(a) * 1.7, 2.4, sin(a) * 1.7), 0.012, Kit.DARK, false, 4)

# Coral Drive: Palm Court's back wall and the flank of its stairs, and lamps along the road.
static func coral(k: Kit, _s) -> void:
	for i in 5:
		var x0 := 14.2 + i * 17.4
		var x1 := minf(x0 + 17.0, 102.0)
		k.front(Vector3(x1, 0, -190.06), Vector3(x0, 0, -190.06), 4.4, Kit.SHOP, soft(["f4a6b0", "7fd6cc", "ffc27a", "b9a6e8", "f4a6b0"][i], 0.7), -1.0, 1)
		k.board(["PALM COURT", "RECORDS", "OPEN LATE", "COCONUT", "PALM COURT"][i], Vector3((x0 + x1) * 0.5, 4.1, -190.2), PI, 0.7, NEONS[i % 4])
		k.box("concrete", Vector3(x1 + 0.2, 2.3, -190.2), Vector3(0.5, 4.6, 0.4), CREAM, false)
	k.spray("piece_chimi", Vector3(107.02, 1.5, -184.6), Vector3.RIGHT, Vector2(5.6, 2.2))
	for i in 5:      # planters under the stairs' flank
		_shrub(k, Vector3(107.9, 0, -176.6 - i * 2.6))
	for x in range(-240, 250, 30):
		if absf(x) < 14 or absf(absf(x) - 125.0) < 12:
			continue
		k.lamp(Vector3(x, 0, -191.6), 2.2, PI, true, 7.2)

static func _shrub(k: Kit, at_: Vector3) -> void:
	k.drum("concrete", at_, 0.55, 0.42, 0.6, CREAM, false, 12, Color(0.14, 0.10, 0.08))
	for n in 4:
		k._clump(at_ + Vector3(cos(n * 1.6) * 0.22, 0.85 + 0.12 * (n % 2), sin(n * 1.6) * 0.22), 0.32, Color(0.18, 0.40, 0.22))

static func _stroke(k: Kit, at_: Vector3, a: Vector2, b: Vector2, col: Color) -> void:
	var mid := (a + b) * 0.5
	k.lit(at_ + Vector3(mid.x, mid.y, 0), Vector3(a.distance_to(b) + 0.06, 0.1, 0.08), col, 0.95, Vector3(0, 0, (b - a).angle()))

static func aquarium(k: Kit, s) -> void:
	var white := Color(0.70, 0.72, 0.78)
	var n := load("res://vault/neon_shores.gd")
	# The wall on Flamingo Way answers the front: the same wave of fins, a reef in lights between.
	for i in 25:
		var x := 16.0 + i * 4.0
		if x > 112.6:
			break
		var h := 8.6 + sin(i * 0.7 + 1.0) * 2.4
		if x > 47 and x < 81:
			continue
		k.box("paint", Vector3(x, h * 0.5, 13.55), Vector3(0.5, h, 0.9), white, false)
		k.lit(Vector3(x, h - 0.3, 13.05), Vector3(0.5, 0.5, 0.08), CYAN, 0.95)
	k.box("paint", Vector3(64, 5.4, 13.8), Vector3(32.0, 8.4, 0.3), Color(0.05, 0.13, 0.24), false)
	for e: Array in [[64.0, 9.7, 32.4, 0.16], [64.0, 1.1, 32.4, 0.16], [47.8, 5.4, 0.16, 8.8], [80.2, 5.4, 0.16, 8.8]]:
		k.lit(Vector3(e[0], e[1], 13.6), Vector3(e[2], e[3], 0.1), CYAN, 0.95)
	k.words("MANTA AQUARIUM", Vector3(64, 7.9, 13.6), PI, 2.3, Color(0.7, 1.0, 0.95))
	k.words("OPEN TILL THE TIDE TURNS", Vector3(64, 6.3, 13.6), PI, 0.8, Color(1.0, 0.8, 0.5))
	# Mantas, a shoal and weed, in tubes of light.
	for m: Array in [[52.0, 4.6, 1.0], [64.0, 3.6, 1.35], [76.0, 4.7, 1.0]]:
		var at_ := Vector3(m[0], m[1], 13.58)
		for d in [-1.0, 1.0]:
			var outline := [Vector2(0.0, 0.62), Vector2(0.5, 0.75), Vector2(0.62, 0.42), Vector2(2.7, -0.35), Vector2(1.2, -0.28), Vector2(0.28, -0.95), Vector2(0.0, -1.0)]
			for i in outline.size() - 1:
				_stroke(k, at_, outline[i] * Vector2(d, 1) * m[2], outline[i + 1] * Vector2(d, 1) * m[2], PINK)
			_stroke(k, at_, Vector2(d * 0.3, 0.3) * m[2], Vector2(d * 0.42, 0.18) * m[2], AMBER)
		_stroke(k, at_, Vector2(0, -1.0) * m[2], Vector2(0.35, -1.75) * m[2], PINK)
	for i in 22:
		var x := 49.5 + i * 1.38
		k.lit(Vector3(x, 2.4 + 0.5 * sin(i * 1.1), 13.58), Vector3(0.5, 0.1, 0.06), [CYAN, AMBER][i % 2], 0.9, Vector3(0, 0, 0.2 * sin(i)))
		k.lit(Vector3(x, 1.55, 13.58), Vector3(0.07, 0.4 + 0.35 * (i % 3), 0.06), Color(0.3, 0.9, 0.45), 0.7)
	for x in [30.0, 98.0]:
		n.board(s, 1, Vector3(x, 4.2, 12.95), PI, 10.0)
		k.box("metal", Vector3(x, 4.2, 13.4), Vector3(10.4, 5.4, 0.7), Kit.DARK, false)
	k.seat(Vector3(56, 0, 12.5), PI, 2)
	k.seat(Vector3(72, 0, 12.5), PI, 1)
	k.planter(40.0, 46.0, 12.1, 13.1)
	k.planter(82.0, 88.0, 12.1, 13.1)
	for x in [56.0, 72.0]:
		k.pool(Vector3(x, 0, 11.4), false, 6.0)

# ------------------------------------------------------------------ the ferry

static func ferry(k: Kit, _s) -> void:
	var cream := Color(0.74, 0.70, 0.64)
	k.mass(-50.06, -37.94, 179.94, 194.06, 2.0, 3.62, Kit.LOBBY, cream, Color(0.42, 0.30, 0.22), false)
	k.mass(-48.06, -39.94, 181.94, 192.06, 5.6, 2.42, Kit.BALCONY, cream, Color(0.42, 0.30, 0.22), false)
	k.floor_(-71.6, -50.2, 178.5, 195.5, Kit.SLAB, Color(0.34, 0.27, 0.22), 2.012)
	k.box("paint", Vector3(-44, 5.7, 187), Vector3(13.4, 0.2, 15.4), Color(0.66, 0.24, 0.20), false)
	k.box("paint", Vector3(-44, 8.15, 187), Vector3(9.6, 0.24, 11.6), Color(0.80, 0.76, 0.70), false)
	k.box("glass", Vector3(-48.3, 9.1, 187), Vector3(0.1, 1.5, 9.0), Color(0.2, 0.3, 0.36), false)
	k.box("paint", Vector3(-46.4, 9.95, 187), Vector3(4.4, 0.16, 9.8), cream, false)
	# Rails, boats on their davits, rings, benches for the crossing.
	for z in [178.2, 195.8]:
		for h in [3.5, 3.95]:
			k.tube("metal", Vector3(-71.8, h, z), Vector3(-36.2, h, z), 0.035, cream, false, 5)
		for i in 19:
			k.tube("metal", Vector3(-71.8 + i * 1.97, 3.0, z), Vector3(-71.8 + i * 1.97, 3.95, z), 0.03, cream, false, 5)
		var side := -1.0 if z < 187 else 1.0
		for x in [-47.5, -40.5]:
			k.box("paint", Vector3(x, 6.6, 187 + side * 6.5), Vector3(4.4, 0.8, 1.3), Color(0.82, 0.36, 0.12), false)
			k.box("paint", Vector3(x, 7.05, 187 + side * 6.5), Vector3(4.0, 0.14, 1.1), cream, false)
			for d in [-1.7, 1.7]:
				k.tube("metal", Vector3(x + d, 5.8, 187 + side * 7.2), Vector3(x + d, 7.7, 187 + side * 6.5), 0.05, cream, false, 5)
		for i in 9:      # portholes down the hull
			var p := Vector3(-68.0 + i * 3.6, 0.55, z + side * 0.22)
			if side > 0 or absf(p.x + 54.0) > 9.0:
				k.tube("metal", p, p + Vector3(0, 0, side * 0.06), 0.42, Color(0.55, 0.48, 0.30), false, 14)
				k.tube("glow", p, p + Vector3(0, 0, side * 0.09), 0.3, Color(AMBER, 0.7), false, 14)
	k.lit(Vector3(-44, 10.9, 187), Vector3(2.5, 0.2, 2.5), PINK, 0.7)
	for z in [181.6, 192.4]:
		for x in [-66.0, -61.0, -56.0]:
			k.seat(Vector3(x, 2.0, z), 0.0 if z < 187 else PI, 1 if int(x) % 2 else 2)
	for i in 24:
		var f := i / 23.0
		k.lit(Vector3(lerpf(-71, -49, f), 7.6 - sin(f * PI) * 1.8, 187), Vector3(0.16, 0.2, 0.16), NEONS[i % 4], 0.95)
	for d in [-1.0, 1.0]:      # the lights hang from a gate, clear of the gangway
		k.tube("metal", Vector3(-71.3, 2.0, 187 + d * 7.6), Vector3(-71.3, 7.7, 187 + d * 7.6), 0.09, cream, true, 7)
	k.tube("metal", Vector3(-71.3, 7.7, 179.4), Vector3(-71.3, 7.7, 194.6), 0.07, cream, false, 6)
	k.light(Vector3(-60, 8.0, 187), Vector3(-60, 2, 187), 13.0, 4.0, Color(1.0, 0.82, 0.6), 70.0)

# ------------------------------------------------------------------ bedrooms

static func bedrooms(k: Kit, _s) -> void:
	var y := 5.0
	var papers := [Color(0.30, 0.50, 0.58), Color(0.60, 0.34, 0.46), Color(0.40, 0.45, 0.66), Color(0.66, 0.48, 0.30), Color(0.36, 0.56, 0.46)]
	for i in 5:
		var x0 := -112.6 + i * 8.64
		var x1 := x0 + 8.64
		var left := x0 + (0.13 if i else 0.01)
		var right := x1 - (0.13 if i < 4 else 0.01)
		var paper: Color = papers[i]
		# Papered walls over a white dado, a cornice, a plaster ceiling with a rose and a lamp.
		for w: Array in [[left + 0.012, 1.0], [right - 0.012, -1.0]]:
			k.box("paint", Vector3(w[0], y + 1.95, -73.95), Vector3(0.02, 1.9, 15.2), paper, false)
			k.box("paint", Vector3(w[0], y + 0.48, -73.95), Vector3(0.03, 0.96, 15.2), CREAM, false)
			k.box("paint", Vector3(w[0] + w[1] * 0.02, y + 0.99, -73.95), Vector3(0.06, 0.07, 15.2), CREAM * 1.15, false)
			k.box("paint", Vector3(w[0] + w[1] * 0.05, y + 3.02, -73.95), Vector3(0.14, 0.18, 15.2), CREAM * 1.15, false)
			for z in 10:      # a fine stripe in the paper
				k.box("paint", Vector3(w[0] + w[1] * 0.006, y + 1.95, -80.8 + z * 1.52), Vector3(0.02, 1.86, 0.05), paper * 1.25, false)
		var mid := (left + right) * 0.5
		k.box("paint", Vector3(mid, y + 1.95, -81.58), Vector3(right - left, 1.9, 0.02), paper, false)
		k.box("paint", Vector3(mid, y + 0.48, -81.57), Vector3(right - left, 0.96, 0.03), CREAM, false)
		k.box("paint", Vector3(mid, y + 3.14, -73.95), Vector3(right - left, 0.06, 15.2), CREAM * 1.1, false)
		k.drum("paint", Vector3(mid, y + 3.04, -74), 0.7, 0.8, 0.07, CREAM * 1.2, false, 20)
		k.drum("glow", Vector3(mid, y + 2.78, -74), 0.34, 0.24, 0.24, Color(1.0, 0.82, 0.55, 0.85), false, 16)
		# The window: night or day behind glass, a sill, curtains in the room's colour.
		k.front(Vector3(mid - 1.7, y + 0.9, -81.54), Vector3(mid + 1.7, y + 0.9, -81.54), 1.8, Kit.GLASS, Color(0.3, 0.3, 0.34), -1.0, 1)
		for d in [-1.0, 1.0]:
			for f in 5:
				k.box("paint", Vector3(mid + d * (1.45 + f * 0.17), y + 1.62, -81.36 + 0.04 * (f % 2)), Vector3(0.18, 2.5, 0.08), paper.lerp(Color(0.8, 0.7, 0.6), 0.4) * (0.9 + 0.2 * (f % 2)), false)
		k.tube("metal", Vector3(mid - 2.6, y + 2.92, -81.34), Vector3(mid + 2.6, y + 2.92, -81.34), 0.035, Color(0.62, 0.48, 0.26), false, 7)
		k.box("paint", Vector3(mid, y + 0.86, -81.4), Vector3(3.6, 0.07, 0.34), CREAM * 1.2, false)
		# Pictures over the bed's far side, a full-length mirror.
		for n in 2:
			var z := -72.0 + n * 2.2
			k.box("paint", Vector3(right - 0.05, y + 1.95, z), Vector3(0.05, 0.9, 1.3), Color(0.42, 0.32, 0.18), false)
			k.box("paint", Vector3(right - 0.08, y + 1.95, z), Vector3(0.03, 0.74, 1.12), [Color(0.75, 0.45, 0.35), Color(0.25, 0.48, 0.6), Color(0.72, 0.62, 0.35)][(i + n) % 3], false)
			k.box("paint", Vector3(right - 0.1, y + 1.78, z), Vector3(0.02, 0.36, 1.1), [Color(0.2, 0.32, 0.45), Color(0.8, 0.7, 0.5), Color(0.3, 0.2, 0.32)][(i + n) % 3], false)

# ------------------------------------------------------------------ the multistorey

static func garage(k: Kit, _s) -> void:
	# Blades of colour up its three street faces, clear of the ways in at the foot.
	var shades := [Color(0.62, 0.42, 0.62), Color(0.36, 0.60, 0.62), Color(0.72, 0.52, 0.36)]
	for face: Array in [["z", -11.6, 136.0, 212.0], ["z", -90.4, 136.0, 212.0], ["x", 213.5, -89.0, -13.0]]:
		var from: float = face[2]
		var i := 0
		while from < face[3]:
			if i % 11 < 7:
				var h: float = 6.0 + 1.4 * sin(i * 0.45)
				var at_ := Vector3(from, 4.6 + h * 0.5, face[1]) if face[0] == "z" else Vector3(face[1], 4.6 + h * 0.5, from)
				k.box("metal", at_, Vector3(0.12, h, 0.55) if face[0] == "z" else Vector3(0.55, h, 0.12), shades[(i / 11) % 3], false, Vector3(0, 0.45, 0))
			from += 1.25
			i += 1

static func walkers(k: Kit, _s) -> void:
	for run: Array in [[-112, 11.8, -72], [-60, 12.0, -22], [22, 12.0, 58], [70, 11.4, 110], [140, 12.0, 182], [-208, 12.0, -150], [-110, -12.0, -66], [40, -12.0, 86]]:
		k.person("walk", Vector3(run[0], 0.02, run[1]), 0.0, Vector3(run[2], 0.02, run[1]))
	for z in [[24.0, 60.0], [-76.0, -44.0], [30.0, 70.0]]:
		k.person("walk", Vector3(-133.6, 0.02, z[0]), 0.0, Vector3(-133.6, 0.02, z[1]))
		k.person("walk", Vector3(10.6, 0.02, z[0]), 0.0, Vector3(10.6, 0.02, z[1]))
