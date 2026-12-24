extends RefCounted
# The named places of Midnight Interchange, poured with the city kit in world coordinates: the service
# area on its deck, the expressway control centre, the railway and its station, the village and the
# settlement on the hill, the bridge, the overlooks, the shrine, the tuning garage under the city and
# the freight depot. Stairs go through s.flight, so tools/ramp_check.gd walks every one of them.

const Kit := preload("res://vault/city_kit.gd")
const B := preload("res://vault/midnight_blocks.gd")
const Jp := preload("res://vault/midnight_kit.gd")
const N := preload("res://vault/night_city.gd")
const Plan := preload("res://vault/midnight_plan.gd")

const CONC := Color(0.46, 0.45, 0.46)
const CAR_RED := Color(0.42, 0.05, 0.06)
const RAIL_Z := -40.0
const RAIL_H := 8.5
const STATION := [100.0, 180.0]

static func build(k: Kit, s, land) -> void:
	k.at(0, 0, 0)
	k.rng.seed = 4471
	railway(k, s)
	village(k, s)
	settlement(k, s)
	shrine(k, s)
	summit(k, s, land)
	overlook(k, s)
	bridge(k)
	underground(k, s)
	service_area(k, s)
	control(k, s)
	depot(k, s)
	k.at(0, 0, 0)

static func stairs(k: Kit, s, label: String, foot: Vector3, top: Vector3, wide: float, col := CONC) -> void:
	s.flight(label, foot, top, wide, s.m(col, 0.1, 0.9))
	var way := Vector3(top.x - foot.x, 0, top.z - foot.z).normalized()
	var across := way.cross(Vector3.UP) * (wide * 0.5 - 0.06)
	for e in [-1.0, 1.0]:
		for h in [0.55, 1.05]:
			k.tube("metal", foot + across * e + Vector3.UP * h, top + across * e + Vector3.UP * h, 0.035, Kit.STEEL, false, 5)
		for i in 7:
			var p: Vector3 = foot.lerp(top, i / 6.0) + across * e
			k.tube("metal", p, p + Vector3.UP * 1.05, 0.03, Kit.STEEL, false, 5)

# A concrete slab on posts, its top at y.
static func slab(k: Kit, x0: float, x1: float, z0: float, z1: float, y: float, thick := 0.6, col := CONC) -> void:
	k.box("concrete", Vector3((x0 + x1) * 0.5, y - thick * 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0, thick, z1 - z0), col)

static func telescope(k: Kit, where: Vector3, yaw := 0.0) -> void:
	var b := Basis(Vector3.UP, yaw)
	k.tube("metal", where, where + Vector3.UP * 1.25, 0.06, Kit.STEEL, true, 7)
	k.tube("paint", where + Vector3.UP * 1.3 + b * Vector3(0, 0, -0.35), where + Vector3.UP * 1.45 + b * Vector3(0, 0, 0.35), 0.13, Color(0.10, 0.26, 0.42), false, 9)

# ------------------------------------------------------------------ the railway

static func railway(k: Kit, s) -> void:
	var columns: Array = []
	for i in 25:
		var x := -480.0 + i * 40.0
		for road: float in [-430.0, -330.0, -200.0, 30.0, 390.0]:
			if absf(x - road) < 13.0:
				x = road + (14.0 if x >= road else -14.0)
		columns.append(x)
	N.viaduct(s, int(RAIL_Z), RAIL_H, 500, columns, s.m(Color("3f8f6a"), 0.2, 0.7))
	for side in [-1, 1]:
		N.portal(s, side, 500, RAIL_Z, RAIL_H, s.m(Color("4b4a55"), 0.0, 0.9), s.m(Color("6d6a70"), 0.0, 0.9))
	var x0: float = STATION[0]
	var x1: float = STATION[1]
	var top := RAIL_H + 0.9
	for row: Array in [[-50.0, -44.9, -1.0], [-35.1, -31.0, 1.0]]:
		slab(k, x0, x1, row[0], row[1], top, 0.7)
		var edge: float = row[1] if row[2] < 0 else row[0]
		var back: float = row[0] if row[2] < 0 else row[1]
		k.box("paint", Vector3((x0 + x1) * 0.5, top + 0.012, edge + row[2] * 0.9), Vector3(x1 - x0, 0.02, 0.34), Color(0.75, 0.56, 0.08), false)
		var mid: float = (row[0] + row[1]) * 0.5
		for i in 7:
			var x := x0 + 4.0 + i * 12.0
			for z in ([mid] if i % 2 else [mid]):
				k.box("concrete", Vector3(x, (top - 0.7) * 0.5, back - row[2] * 0.7), Vector3(0.8, top - 0.7, 0.8), CONC * 0.85)
				k.tube("metal", Vector3(x, top, back - row[2] * 1.0), Vector3(x, top + 3.6, back - row[2] * 1.0), 0.1, Color(0.24, 0.34, 0.30), true, 8)
				k.box("metal", Vector3(x, top + 3.6, mid), Vector3(0.18, 0.2, row[1] - row[0]), Color(0.24, 0.34, 0.30), false)
			if i < 6:
				k.lit(Vector3(x + 6.0, top + 3.45, mid), Vector3(5.0, 0.06, 0.18), B.WHITE, 0.8)
		k.box("metal", Vector3((x0 + x1) * 0.5, top + 3.8, mid), Vector3(x1 - x0, 0.14, row[1] - row[0] + 0.6), Color(0.40, 0.44, 0.43), true)
		# Back screens with posters, seats, name boards.
		for i in 6:
			var x := x0 + 10.0 + i * 12.0
			if row[2] < 0 and absf(x - 142.0) < 6.5:
				continue
			k.box("paint", Vector3(x, top + 1.0, back - row[2] * 0.25), Vector3(10.6, 2.0, 0.16), Color(0.56, 0.57, 0.54))
			k.lit(Vector3(x - 3.0, top + 1.3, back - row[2] * 0.36), Vector3(1.5, 1.1, 0.03), B.SIGNS[(i * 2 + 1) % 7], 0.35)
			for q in 4:
				k.box("paint", Vector3(x + 0.6 + q * 0.62, top + 0.44, back - row[2] * 0.75), Vector3(0.52, 0.08, 0.46), Color(0.12, 0.30, 0.42), false)
				k.box("paint", Vector3(x + 0.6 + q * 0.62, top + 0.75, back - row[2] * 0.52), Vector3(0.52, 0.55, 0.06), Color(0.12, 0.30, 0.42), false)
			k.box("metal", Vector3(x + 1.5, top + 0.2, back - row[2] * 0.75), Vector3(2.4, 0.4, 0.3), Kit.DARK)
			if i % 2 == 0:
				k.sitter(Vector3(x + 1.2, top + 0.48, back - row[2] * 0.75), 0.0 if row[2] > 0 else PI, 0.48, 0.23)
			elif i % 4 == 1:
				k.person("idle", Vector3(x, top + 0.02, mid + row[2] * 0.2), i * 1.3)
		for x in [x0 + 20.0, x1 - 20.0]:
			for e in [-1.0, 1.0]:
				k.box("paint", Vector3(x, top + 2.7, mid + e * 0.07), Vector3(3.6, 0.9, 0.1), Color(0.86, 0.87, 0.84), false)
				k.words("深夜 MIDNIGHT", Vector3(x, top + 2.78, mid + e * 0.13), 0.0 if e > 0 else PI, 0.42, Color(0.06, 0.09, 0.10))
				k.box("paint", Vector3(x, top + 2.36, mid + e * 0.13), Vector3(3.6, 0.13, 0.02), Color(0.10, 0.40, 0.26), false)
		k.vending(Vector3(x1 - 6.0, top, back - row[2] * 0.9), 0.0 if row[2] < 0 else PI)
		k.vending(Vector3(x1 - 7.1, top, back - row[2] * 0.9), 0.0 if row[2] < 0 else PI)
	k.light(Vector3(140, top + 3.4, -47.5), Vector3(140, top, -47.5), 14.0, 3.6, Color(0.92, 0.96, 1.0), 76.0)
	k.rail(Vector3(x0, top, -31.15), Vector3(x1, top, -31.15), Kit.STEEL)
	# Stairs at the ends, and the bridge from the north platform over the pass road to the village.
	stairs(k, s, "Station stairs north", Vector3(77.5, 0, -47.6), Vector3(100, top, -47.6), 3.2)
	stairs(k, s, "Station stairs south", Vector3(202.5, 0, -33.0), Vector3(180, top, -33.0), 3.2)
	k.board("深夜駅  MIDNIGHT STATION", Vector3(77.0, 3.2, -45.6), -PI / 2, 0.8, B.WHITE, Color(0.05, 0.16, 0.12))
	k.board("深夜駅", Vector3(203.0, 3.2, -31.0), PI / 2, 0.8, B.WHITE, Color(0.05, 0.16, 0.12))
	slab(k, 139.6, 144.4, -74.7, -49.9, top, 0.5, Color(0.42, 0.46, 0.44))
	for z in [-51.0, -72.4]:
		k.box("concrete", Vector3(142, (top - 0.5) * 0.5, z), Vector3(0.9, top - 0.5, 0.9), CONC * 0.85)
	for x in [139.7, 144.3]:
		var to := -74.6 if x < 142 else -72.0
		k.box("metal", Vector3(x, top + 0.6, (to - 50.0) * 0.5), Vector3(0.1, 1.2, -50.0 - to), Color(0.24, 0.40, 0.34))
		for i in 7:
			k.tube("metal", Vector3(x, top, -51.0 - i * 3.4), Vector3(x, top + 2.9, -51.0 - i * 3.4), 0.05, Color(0.24, 0.40, 0.34), false, 5)
	k.box("metal", Vector3(142, top + 0.6, -74.65), Vector3(4.8, 1.2, 0.1), Color(0.24, 0.40, 0.34))
	k.box("metal", Vector3(142, top + 2.95, -61.5), Vector3(5.2, 0.1, 22.5), Color(0.36, 0.40, 0.39), false)
	for i in 3:
		k.lit(Vector3(142, top + 2.85, -54.0 - i * 7.5), Vector3(0.2, 0.05, 2.4), B.WHITE, 0.9)
	k.words("峠口 TOUGE GATE", Vector3(139.6, top + 0.1, -60.5), -PI / 2, 0.9, Color(0.9, 0.92, 0.9))
	k.words("峠口 TOUGE GATE", Vector3(144.4, top + 0.1, -60.5), PI / 2, 0.9, Color(0.9, 0.92, 0.9))
	stairs(k, s, "Footbridge stairs", Vector3(166.8, 0, -73.3), Vector3(144.4, top, -73.3), 2.6)
	# Under the tracks: whatever will fit between the columns.
	var i := 0
	for a in range(columns.size() - 1):
		var mid: float = (columns[a] + columns[a + 1]) * 0.5
		i += 1
		if absf(mid - 30.0) < 22.0 or absf(mid + 200.0) < 22.0 or absf(mid + 330.0) < 22.0 or absf(mid - 390.0) < 22.0 or absf(mid + 430.0) < 24.0 or columns[a + 1] - columns[a] < 28.0:
			continue
		k.at(mid, 0, RAIL_Z)
		match i % 4:
			0: B.coin(k, 30.0, 9.0, i)
			1:
				k.bikes(Vector3(-9, 0, 0), 7)
				k.bikes(Vector3(-2, 0, 0), 7)
				k.vending(Vector3(9, 0, 3.0), 0.0)
				k.vending(Vector3(10.1, 0, 3.0), 0.0)
				k.pool(Vector3(9.5, 0, 4.2), false, 3.4)
			2:
				B.room(k, -11.0, -0.4, -4.0, 4.0, 3.4, ["izakaya", "noodle", "ramen"][(i / 4) % 3], i)
				B.room(k, 0.4, 11.0, -4.0, 4.0, 3.4, ["records", "parts", "cafe"][(i / 4) % 3], i + 1)
			3:
				k.fence(Vector3(-13, 0, -3.8), Vector3(13, 0, -3.8), 2.4)
				for q in 3:
					k.pallet(Vector3(-9.0 + q * 3.2, 0, -1.4), q)
				k.drums(Vector3(4, 0, -1.0), 5)
				k.skip(Vector3(10, 0, -0.6))
		k.at(0, 0, 0)
		if i % 3 == 1 and columns[a] > -300.0:
			k.spray(load("res://graffiti.gd").tag(i), Vector3(columns[a] + 1.82, 2.3, RAIL_Z), Vector3.RIGHT, Vector2(3.4, 1.8))

# ------------------------------------------------------------------ the village on the pass road

static func village(k: Kit, s) -> void:
	k.floor_(100, 318, -97.0, -90.5, Kit.PAVING, Color(0.34, 0.33, 0.33), 0.02)
	k.floor_(-64, 18, -97.0, -90.5, Kit.PAVING, Color(0.34, 0.33, 0.33), 0.02)
	var front := ["eatery", "house", "shops", "eatery", "house", "eatery", "shops", "house", "alley"]
	var n := 3
	for row in 2:
		var x := -262.0
		while x < 316.0:
			n += 1
			var w := k.rng.randf_range(10.5, 14.5)
			var hit := false
			for keep: Array in [[-212.0, -188.0], [-14.0, 6.0], [24.0, 102.0], [192.0, 200.0]]:
				if x < keep[1] and x + w > keep[0]:
					x = keep[1]
					hit = true
			if hit:
				continue
			var hamlet := x < -66.0
			if hamlet and (row == 1 or n % 3 == 0):     # fields come down to the road here
				x += w * 0.8
				continue
			k.at(x + w * 0.5, 0, -83.4 if row == 0 else -103.5)
			var kind: String = front[n % front.size()] if row == 0 else ("house" if n % 5 else "garden")
			if hamlet and kind == "shops":
				kind = "house"
			match kind:
				"eatery": B.eatery(k, w, 12.6, n)
				"shops": B.shops(k, w, 12.6, n)
				"house": B.house(k, w, 12.6, n)
				"garden": B.allotment(k, w, 12.6, n)
				_: B.alley(k, w, 12.6, n)
			x += w + (0.0 if row == 0 and not hamlet else k.rng.randf_range(1.6, 3.4))
	# Under the settlement's wall: gardens, a few more homes, a car park, trees.
	var x3 := 104.0
	for i in 15:
		var w := 13.6
		k.at(x3 + w * 0.5, 0, -121.0)
		if x3 + w < 192.0 or x3 > 200.0:
			match i % 5:
				0, 3: B.allotment(k, w - 1.6, 11.6, i + 30)
				1: B.house(k, w - 1.6, 11.6, i + 40)
				2: B.coin(k, w - 1.6, 11.6, i + 6)
				_: courtyard(k, w - 1.6, 11.6, i)
		x3 += w
	k.at(0, 0, 0)
	k.floor_(150, 318, -134.6, -128.0, Kit.PAVING, Color(0.36, 0.35, 0.34), 0.02)
	# Rice, in banked squares, and rows of tea behind the hamlet.
	for i in 6:
		for j in 2:
			var c := Vector3(-262.0 + i * 27.0, 0, -101.0 - j * 15.0)
			if absf(c.x + 200.0) < 0.0:
				continue
			for e: Array in [[Vector3(0, 0.18, -7), Vector3(25.6, 0.44, 0.9)], [Vector3(0, 0.18, 7), Vector3(25.6, 0.44, 0.9)], [Vector3(-12.6, 0.18, 0), Vector3(0.9, 0.44, 14)], [Vector3(12.6, 0.18, 0), Vector3(0.9, 0.44, 14)]]:
				k.box("rock", c + e[0], e[1], Color(0.26, 0.24, 0.14))
			if (i + j) % 3 != 2:
				k.box("water", c + Vector3.UP * 0.07, Vector3(24.6, 0.04, 13.4), Color(0.12, 0.19, 0.18), false)
				for a in 20:
					for q in 9:
						k.drum("leaf", c + Vector3(-11.4 + a * 1.2, 0.05, -5.9 + q * 1.45), 0.05, 0.16, 0.44, Color(0.24, 0.42, 0.11), false, 4)
			else:
				for q in 6:
					k.box("leaf", c + Vector3(0, 0.45, -5.6 + q * 2.2), Vector3(23.6, 0.9, 1.1), Color(0.11, 0.25, 0.08) * (0.9 + 0.06 * (q % 3)))
	for p: Vector3 in [Vector3(-226, 0.42, -108.6), Vector3(-172, 0.42, -108.6), Vector3(-118, 0.42, -94.2)]:
		k.person("work", p, k.rng.randf() * TAU)
	# Poles and wires, machines, lamps, the bus shelter, a mirror on the bends.
	var poles: Array = []
	var x := -252.0
	while x <= 316.0:
		if absf(x - 142.0) > 5.0 and absf(x - 156.0) > 14.0 and absf(x + 200.0) > 9.0 and absf(x - 63.0) > 6.0:
			poles.append(Vector3(x, 0, -71.4))
		x += 33.0
	for i in poles.size():
		var far: bool = i + 1 >= poles.size() or poles[i].distance_to(poles[i + 1]) > 70.0
		Jp.pole(s, poles[i], Vector3.INF if far else poles[i + 1])
	for i in 8:
		var vx: float = [-236.0, -150.0, -96.0, -40.0, 14.0, 112.0, 190.0, 268.0][i]
		k.vending(Vector3(vx, 0, -75.9), 0.0)
		k.pool(Vector3(vx, 0, -74.4), false, 3.0)
	for i in 14:
		var lx := 104.0 + i * 15.4
		B.lantern(k, Vector3(lx, 3.4, -93.8 + 0.8 * (i % 2)), 1.2, B.LANTERN if i % 3 else B.PAPER)
		k.pool(Vector3(lx, 0, -93.6), true, 3.6)
		if i:
			k.tube("paint", Vector3(lx - 15.4, 3.8, -93.8 + 0.8 * ((i + 1) % 2)), Vector3(lx, 3.8, -93.8 + 0.8 * (i % 2)), 0.02, Kit.DARK, false, 4)
	k.box("paint", Vector3(94, 2.75, -73.6), Vector3(7.0, 0.14, 2.4), Color(0.16, 0.28, 0.36), false)
	k.box("paint", Vector3(94, 1.3, -74.6), Vector3(6.8, 2.6, 0.12), Color(0.30, 0.36, 0.38))
	for e in [-3.3, 3.3]:
		k.tube("metal", Vector3(94 + e, 0, -72.7), Vector3(94 + e, 2.7, -72.7), 0.05, Kit.STEEL, true, 6)
	k.seat(Vector3(92.6, 0, -73.9), 0.0, 0)
	k.seat(Vector3(95.4, 0, -73.9), 0.0, 0)
	for e in 2:
		k.sitter(Vector3(92.2 + e * 3.0, 0.47, -73.9), PI, 0.47, 0.24)
	k.words("バス  YAMA LINE", Vector3(94, 2.2, -74.5), 0.0, 0.4, Color(0.9, 0.9, 0.85))
	k.lit(Vector3(94, 2.64, -73.6), Vector3(5.0, 0.05, 0.2), B.WHITE, 0.8)
	for m: Array in [[Vector3(-189.0, 0, -70.9), 0.6], [Vector3(19.8, 0, -70.9), 0.6], [Vector3(-257.0, 0, -71.0), -0.6]]:
		mirror(k, m[0], m[1])

# A convex mirror on an orange pole.
static func mirror(k: Kit, where: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	k.tube("paint", where, where + Vector3.UP * 3.0, 0.06, B.ORANGE, true, 7)
	k.tube("paint", where + Vector3.UP * 2.9, where + Vector3.UP * 2.9 + b * Vector3(0, 0, 0.12), 0.46, B.ORANGE, false, 16)
	k.tube("glass", where + Vector3.UP * 2.9 + b * Vector3(0, 0, 0.12), where + Vector3.UP * 2.9 + b * Vector3(0, 0, 0.17), 0.39, Color(0.62, 0.70, 0.76), false, 16)

# ------------------------------------------------------------------ the settlement on the hill

static func settlement(k: Kit, s) -> void:
	var x0 := 150.0
	var x1 := 320.0
	var stone := Color(0.40, 0.385, 0.37)
	var steps := [[0.0, 5.0, -135.0, -140.2], [5.0, 11.0, -155.0, -160.2], [11.0, 17.0, -175.0, -180.2]]
	for i in 3:
		var t: Array = steps[i]
		k.box("concrete", Vector3((x0 + x1) * 0.5, (t[0] + t[1]) * 0.5 - 1.0, (t[2] + t[3]) * 0.5), Vector3(x1 - x0 + 0.6, t[1] - t[0] + 2.0, t[2] - t[3]), stone * 0.8)
		# Fitted stone: courses set at a slant, each block its own shade.
		var rows := int((t[1] - t[0]) / 1.0)
		for r in rows:
			for q in int((x1 - x0) / 1.7):
				var c := stone * k.rng.randf_range(0.72, 1.16)
				k.box("rock", Vector3(x0 + 0.85 + q * 1.7 + 0.5 * (r % 2), t[0] + 0.5 + r, t[2] + 0.02), Vector3(1.62, 0.94, 0.16 + 0.08 * k.rng.randf()), c, false)
		k.box("concrete", Vector3((x0 + x1) * 0.5, t[1] + 0.06, t[2] - 0.2), Vector3(x1 - x0 + 0.6, 0.16, 0.6), CONC, false)
		for q in 9:     # weep holes and what grows from them
			k.box("leaf", Vector3(x0 + 9.0 + q * 19.0, t[0] + 1.2 + (q % 3), t[2] + 0.12), Vector3(1.2, 0.5, 0.2), Color(0.12, 0.22, 0.07), false)
	# Up from terrace to terrace: along the wall, then in at the top.
	for f: Array in [[Vector3(200, 0, -133.4), Vector3(212, 5, -133.4)], [Vector3(300, 0, -133.4), Vector3(288, 5, -133.4)], [Vector3(238, 5, -153.4), Vector3(252, 11, -153.4)], [Vector3(166, 5, -153.4), Vector3(180, 11, -153.4)],
			[Vector3(214, 11, -173.4), Vector3(200, 17, -173.4)], [Vector3(284, 11, -173.4), Vector3(298, 17, -173.4)]]:
		var foot: Vector3 = f[0]
		var top: Vector3 = f[1]
		var on := signf(top.x - foot.x)
		stairs(k, s, "Hill stairs", foot, top, 3.0, stone)
		slab(k, minf(top.x, top.x + on * 3.4), maxf(top.x, top.x + on * 3.4), top.z - 2.4, top.z + 1.5, top.y, 0.5, stone)
		k.box("concrete", Vector3(top.x + on * 2.9, (foot.y + top.y) * 0.5 - 0.3, top.z + 0.9), Vector3(0.7, top.y - foot.y - 0.4, 0.7), stone * 0.8)
	for r: Array in [[5.0, -135.3, [[212.0, 215.6], [284.4, 288.0]]], [11.0, -155.3, [[252.0, 255.6], [180.0, 183.6]]], [17.0, -175.3, [[196.4, 200.0], [298.0, 301.6]]]]:
		var at := x0
		var gaps: Array = r[2]
		gaps.sort_custom(func(a, b): return a[0] < b[0])
		for g: Array in gaps + [[x1, x1]]:
			if g[0] - at > 1.0:
				k.rail(Vector3(at, r[0], r[1]), Vector3(g[0], r[0], r[1]), Color(0.50, 0.52, 0.50))
			at = g[1]
	# What stands on them: homes, small shops, a café, a bath, courtyards between.
	var plan := [
		[5.0, -146.2, ["house", "grocer", "house", "court", "bath", "house", "alley", "ramen", "house", "house", "garden", "izakaya", "house"]],
		[11.0, -166.2, ["house", "house", "court", "cafe", "house", "alley", "house", "records", "house", "garden", "house", "house", "house"]],
		[17.0, -186.6, ["garden", "house", "house", "souvenir", "court", "house", "house", "cafe", "house", "alley", "house", "house", "house"]]]
	var n := 11
	for t: Array in plan:
		k.at(0, t[0], 0)
		k.floor_(x0 + 0.3, x1 - 0.3, t[1] + 6.2, t[1] + 10.8, Kit.PAVING, Color(0.36, 0.35, 0.34), 0.02)
		var kinds: Array = t[2]
		var w := (x1 - x0 - 2.0) / kinds.size()
		for i in kinds.size():
			n += 1
			var kind: String = kinds[i]
			k.at(x0 + 1.0 + (i + 0.5) * w, t[0], t[1])
			var wide := w - k.rng.randf_range(1.9, 2.7)
			match kind:
				"house": B.house(k, wide, 11.6, n)
				"garden": B.allotment(k, wide, 11.6, n)
				"alley": B.alley(k, wide, 11.6, n)
				"court": courtyard(k, wide, 11.6, n)
				_:
					B.pave(k, wide, 11.6)
					B.room(k, -wide * 0.5, wide * 0.5, -5.6, 4.2, 3.4, kind, n)
					B.tiled(k, -wide * 0.5, wide * 0.5, -5.6, 4.2, 3.7, 2.2, B.ROOFS[n % 5])
			if i % 3 == 1:
				k.lamp(Vector3(0, 0, 8.9), 1.1, PI, true, 4.2)
			if i % 4 == 2:
				k.vending(Vector3(wide * 0.5, 0, 6.6), 0.0)
			if i % 5 == 3:
				k.person("walk", Vector3(-6.0, 0.02, 7.8), 0.0, Vector3(12.0, 0.02, 7.8))
	k.at(0, 0, 0)

# A little square between houses: a tree, a bench, a well.
static func courtyard(k: Kit, w: float, d: float, n: int) -> void:
	k.floor_(-w * 0.5, w * 0.5, -d * 0.5, d * 0.5, Kit.PAVING, Color(0.40, 0.38, 0.35), 0.018)
	k.tree(Vector3(-w * 0.2, 0, -d * 0.2), 1.35, [Color(0.52, 0.13, 0.06), Color(0.58, 0.34, 0.07)][n % 2])
	k.drum("rock", Vector3(w * 0.24, 0, -d * 0.24), 0.75, 0.75, 0.8, Color(0.36, 0.35, 0.33), true, 14, Color(0.05, 0.07, 0.08))
	for e in [-0.8, 0.8]:
		k.box("paint", Vector3(w * 0.24 + e, 1.1, -d * 0.24), Vector3(0.12, 2.2, 0.12), B.TIMBER, false)
	B.tiled(k, w * 0.24 - 0.6, w * 0.24 + 0.6, -d * 0.24 - 0.4, -d * 0.24 + 0.4, 2.2, 0.5, B.ROOFS[n % 5], false, false)
	k.seat(Vector3(-w * 0.2, 0, d * 0.16), 0.0, 2)
	k.person("idle", Vector3(w * 0.2, 0.02, d * 0.2), 2.5)
	k.pool(Vector3(0, 0, 0), true, 4.4)
	B.lantern(k, Vector3(w * 0.3, 2.3, d * 0.36), 1.3)

# ------------------------------------------------------------------ the shrine

static func shrine(k: Kit, s) -> void:
	var stone: StandardMaterial3D = s.m(Color("6f6b74"), 0.0, 0.95)
	stairs(k, s, "Shrine stairs", Vector3(63, 0, -93), Vector3(63, 6.0, -108), 7.0, Color(0.42, 0.41, 0.42))
	s.box(36, 90, -136, -108, 5.2, 6.0, stone)
	k.floor_(36.2, 89.8, -135.8, -108.2, Kit.GRAVEL, Color(0.46, 0.44, 0.40), 6.02)
	k.floor_(60.4, 65.6, -124.0, -108.0, Kit.PAVING, Color(0.48, 0.47, 0.46), 6.03)
	k.floor_(58.0, 68.0, -93.0, -70.0, Kit.PAVING, Color(0.42, 0.41, 0.40), 0.02)
	for q in 32:      # the terrace's face, in fitted stone
		var x := 36.8 + q * 1.7
		if absf(x - 63.0) > 3.9:
			for r in 6:
				k.box("rock", Vector3(x + 0.4 * (r % 2), 0.5 + r, -107.95), Vector3(1.6, 0.94, 0.26), Color(0.36, 0.35, 0.33) * k.rng.randf_range(0.75, 1.15), false)
	for side: Array in [[36.0, 59.4], [66.6, 90.0]]:
		k.rail(Vector3(side[0], 6, -108.3), Vector3(side[1], 6, -108.3), Color(0.42, 0.10, 0.07))
	for i in 5:
		Jp.torii(s, Vector3(63, 0, -72.6 - i * 4.4), 0.0, 0.92)
	Jp.torii(s, Vector3(63, 6, -111), 0.0, 0.85)
	for i in 4:
		for side in [-4.6, 4.6]:
			Jp.stone_lantern(s, Vector3(63 + side, 6.0, -112.0 - i * 3.0))
			k.pool(Vector3(63 + side, 6.0, -112.0 - i * 3.0), true, 2.6)
	# The hall, open to the front, with the eye that watches the road from inside it.
	var red: StandardMaterial3D = s.m(Color("8c2a22"), 0.0, 0.7)
	s.box(52, 74, -135, -134.3, 6.0, 10.2, red)
	s.box(52, 52.7, -135, -124, 6.0, 10.2, red)
	s.box(73.3, 74, -135, -124, 6.0, 10.2, red)
	for x in [52.4, 57.5, 68.5, 73.6]:
		s.box(x - 0.3, x + 0.3, -124.3, -123.7, 6.0, 10.2, red)
	Jp.roof(s, 51, 75, -136, -122.5, 10.2, 3.6, 0, true)
	k.box("paint", Vector3(63, 6.05, -129.4), Vector3(20.4, 0.1, 9.6), Color(0.34, 0.24, 0.16), false)
	for x in [56.0, 63.0, 70.0]:
		B.lantern(k, Vector3(x, 9.2, -123.6), 1.7, B.PAPER)
	s.box(59, 67, -133.6, -131.6, 6.0, 7.0, Jp.wood(s))
	k.box("paint", Vector3(63, 6.45, -125.2), Vector3(2.6, 0.9, 1.0), B.TIMBER * 1.4)      # the offering box
	for q in 7:
		k.box("paint", Vector3(61.9 + q * 0.36, 6.92, -125.2), Vector3(0.12, 0.06, 0.9), B.TIMBER, false)
	k.tube("paint", Vector3(58, 9.7, -123.5), Vector3(68, 9.7, -123.5), 0.2, Color(0.62, 0.52, 0.32), false, 9)      # the straw rope
	for q in 5:
		k.box("paint", Vector3(59.0 + q * 2.0, 9.1, -123.4), Vector3(0.24, 0.9, 0.02), Color(0.86, 0.85, 0.80), false)
	k.words("見守神社", Vector3(63, 10.9, -122.0), 0.0, 0.8, Color(0.95, 0.78, 0.42))
	k.light(Vector3(63, 9.9, -126), Vector3(63, 6, -130), 14.0, 4.0, Color(1.0, 0.70, 0.42), 70.0)
	# Water to wash in, a rack of wishes, two stone foxes, maples.
	k.box("rock", Vector3(80, 6.4, -114), Vector3(2.8, 0.8, 1.4), Color(0.34, 0.34, 0.33))
	k.box("water", Vector3(80, 6.79, -114), Vector3(2.4, 0.04, 1.0), Color(0.10, 0.18, 0.18), false)
	for e in [Vector3(-1.8, 0, -1.2), Vector3(1.8, 0, -1.2), Vector3(-1.8, 0, 1.2), Vector3(1.8, 0, 1.2)]:
		k.box("paint", Vector3(80, 7.3, -114) + e, Vector3(0.16, 2.6, 0.16), B.TIMBER * 1.4)
	B.tiled(k, 78.2, 81.8, -115.2, -112.8, 8.6, 0.8, B.ROOFS[2], false, false)
	for x in [42.0, 48.0]:
		k.box("paint", Vector3(x, 7.0, -113), Vector3(0.14, 2.0, 0.14), B.TIMBER * 1.4)
	for r in 3:
		k.box("paint", Vector3(45, 6.7 + r * 0.55, -113), Vector3(6.2, 0.08, 0.08), B.TIMBER, false)
		for q in 14:
			k.box("paint", Vector3(42.4 + q * 0.4, 6.5 + r * 0.55, -112.93), Vector3(0.28, 0.2, 0.03), Color(0.66, 0.48, 0.28) * k.rng.randf_range(0.8, 1.15), false)
	for e in [-1.0, 1.0]:
		var f := Vector3(63 + e * 3.6, 6.0, -121.4)
		k.box("rock", f + Vector3.UP * 0.5, Vector3(0.9, 1.0, 1.2), Color(0.40, 0.39, 0.38))
		k.box("rock", f + Vector3(0, 1.3, -0.1), Vector3(0.34, 0.6, 0.6), Color(0.60, 0.59, 0.56), false)
		k.box("rock", f + Vector3(0, 1.75, 0.16), Vector3(0.3, 0.34, 0.44), Color(0.60, 0.59, 0.56), false)
		k.box("paint", f + Vector3(0, 1.5, 0.2), Vector3(0.36, 0.12, 0.3), Color(0.6, 0.08, 0.06), false)
	for p: Vector3 in [Vector3(40, 6, -124), Vector3(86, 6, -126), Vector3(84, 6, -119), Vector3(47, 0, -99), Vector3(80, 0, -100)]:
		k.tree(p, 1.7, Color(0.56, 0.12, 0.05) if int(p.x) % 2 else Color(0.60, 0.30, 0.06))
	k.person("idle", Vector3(58, 6.05, -118), 0.4)
	k.person("idle", Vector3(69.6, 6.05, -118), 5.2)
	k.person("work", Vector3(76, 6.05, -120), 1.0)

# ------------------------------------------------------------------ the summit and the overlook

static func summit(k: Kit, s, land) -> void:
	k.at(0, 56, 0)
	k.floor_(7, 73, -361, -309, Kit.ASPHALT, Color(0.30, 0.30, 0.31), 0.02)
	k.floor_(8, 72, -346.4, -343.4, Kit.PAVING, Color(0.40, 0.39, 0.38), 0.03)
	k.at(20, 56, -353.5)
	B.room(k, -11, 11, -6.5, 6.5, 3.8, "cafe", 0, "喫茶 ドリフト SUMMIT")
	B.tiled(k, -11, 11, -6.5, 6.5, 4.1, 3.0, B.ROOFS[2])
	k.at(60, 56, -353.5)
	B.room(k, -10, 10, -6.5, 6.5, 3.8, "souvenir", 0, "おみやげ 峠")
	B.tiled(k, -10, 10, -6.5, 6.5, 4.1, 3.0, B.ROOFS[0])
	k.at(0, 56, 0)
	for i in 3:
		k.vending(Vector3(34.0 + i * 1.1, 0, -346.6), 0.0)
	for row: Array in [[-338.5, 8.0, 7, 0.0], [-338.5, 44.0, 9, PI]]:
		for i in row[2] + 1:
			k.line(row[1] + i * 3.0 - 0.05, row[1] + i * 3.0 + 0.05, row[0] - 2.6, row[0] + 2.6)
	for c: Array in [[23.0, 4], [26.0, 8], [48.5, 4], [51.5, 8], [57.5, 0], [66.5, 11]]:
		k.car(Vector3(c[0], 0.02, -338.5), PI * float(int(c[0]) % 2), c[1])
	# The platform out over the drop: planks on a frame, a rail, coin telescopes.
	k.box("paint", Vector3(61, 0.75, -315.5), Vector3(22, 1.5, 13), B.TIMBER * 1.2)
	for i in 34:
		k.box("paint", Vector3(50.3 + i * 0.65, 1.53, -315.5), Vector3(0.58, 0.06, 13), Color(0.36, 0.26, 0.18) * k.rng.randf_range(0.85, 1.12), false)
	s.flight("Viewing steps", Vector3(45.6, 56, -318), Vector3(50, 57.5, -318), 4.0, Jp.wood(s))
	for r: Array in [[Vector3(50, 1.55, -309.1), Vector3(72, 1.55, -309.1)], [Vector3(71.9, 1.55, -309), Vector3(71.9, 1.55, -322)], [Vector3(50, 1.55, -321.9), Vector3(72, 1.55, -321.9)], [Vector3(50.1, 1.55, -309), Vector3(50.1, 1.55, -315.8)], [Vector3(7, 0, -309.2), Vector3(29.4, 0, -309.2)], [Vector3(34.6, 0, -309.2), Vector3(50, 0, -309.2)]]:
		k.rail(r[0], r[1], Color(0.42, 0.32, 0.22))
	for x in [54.0, 61.0, 68.0]:
		telescope(k, Vector3(x, 1.55, -310.4))
	k.seat(Vector3(57.5, 1.55, -317.5), PI, 2)
	k.seat(Vector3(64.5, 1.55, -317.5), PI, 1)
	k.person("idle", Vector3(55.0, 1.58, -311.6), 0.1)
	k.person("idle", Vector3(67.0, 1.58, -311.8), 6.1)
	k.seat(Vector3(14, 0, -313.6), PI, 2)
	k.seat(Vector3(21, 0, -313.6), PI, 0)
	k.board("峠  YAMA SUMMIT 1280 m", Vector3(24, 2.2, -309.6), PI, 0.8, B.WHITE, Color(0.12, 0.20, 0.14))
	for e in [-5.0, 5.0]:
		k.box("paint", Vector3(24 + e, 1.0, -309.7), Vector3(0.2, 2.2, 0.2), B.TIMBER)
	# A cairn, a radio mast behind the café, lamps.
	k.box("rock", Vector3(27, 1.2, -324), Vector3(1.5, 2.6, 0.6), Color(0.30, 0.30, 0.29))
	k.words("峠", Vector3(27, 1.5, -323.68), 0.0, 1.1, Color(0.85, 0.82, 0.74))
	for i in 7:
		k.drum("rock", Vector3(25.4 + i * 0.55, 0, -323.6 + 0.2 * (i % 2)), 0.3, 0.2, 0.3, Color(0.34, 0.33, 0.31), false, 6)
	for x in [12.0, 31.0, 66.0]:
		k.lamp(Vector3(x, 0, -328.0), 1.6, 0.0, true, 5.4)
	for i in 4:
		k.person("idle", Vector3([47.0, 53.6, 55.0, 25.0][i], 0.02, [-334.6, -334.4, -334.9, -334.6][i]), i * 1.7)
	k.at(0, 0, 0)
	k.tree(Vector3(9, land.ground(9, -327), -327), 1.8, Color(0.56, 0.13, 0.05))
	k.tree(Vector3(71, land.ground(71, -329), -329), 1.6, Color(0.60, 0.32, 0.06))
	# The path's two ends are marked.
	for p: Array in [[Vector3(34.4, 56, -312.2), "森の道  TRAIL v"], [Vector3(0.4, 0, -136.0), "森の道  SUMMIT ^"]]:
		k.box("paint", p[0] + Vector3.UP * 0.9, Vector3(0.14, 1.8, 0.14), B.TIMBER, false)
		k.box("paint", p[0] + Vector3(0, 1.6, 0.1), Vector3(2.0, 0.5, 0.08), Color(0.42, 0.31, 0.20), false)
		k.words(p[1], p[0] + Vector3(0, 1.6, 0.16), 0.0, 0.24, Color(0.9, 0.86, 0.74))
		k.words(p[1], p[0] + Vector3(0, 1.6, 0.04), PI, 0.24, Color(0.9, 0.86, 0.74))
		k.pool(p[0], true, 2.4)

static func overlook(k: Kit, s) -> void:
	k.at(0, 42, 0)
	k.floor_(-354.6, -334, -269.6, -235.4, Kit.ASPHALT, Color(0.30, 0.30, 0.31), 0.02)
	k.box("concrete", Vector3(-354.9, -4.0, -252.5), Vector3(0.8, 9.0, 35.6), CONC * 0.8)
	k.rail(Vector3(-354.6, 0, -269.6), Vector3(-354.6, 0, -235.4), Color(0.55, 0.55, 0.52))
	k.rail(Vector3(-354.6, 0, -269.6), Vector3(-340.0, 0, -269.6), Color(0.55, 0.55, 0.52))
	k.rail(Vector3(-354.6, 0, -235.4), Vector3(-340.0, 0, -235.4), Color(0.55, 0.55, 0.52))
	for i in 6:
		k.line(-350.4, -345.6, -260.0 + i * 3.0 - 0.05, -260.0 + i * 3.0 + 0.05)
	k.car(Vector3(-348, 0.02, -258.5), PI / 2, 4)
	k.car(Vector3(-348, 0.02, -252.5), PI / 2, 8)
	telescope(k, Vector3(-353.4, 0, -240.5), -PI / 2)
	telescope(k, Vector3(-353.4, 0, -264.5), -PI / 2)
	k.seat(Vector3(-351.6, 0, -243.0), PI / 2, 1)
	k.vending(Vector3(-343.0, 0, -237.0), PI)
	k.vending(Vector3(-344.1, 0, -237.0), PI)
	k.pool(Vector3(-343.5, 0, -238.6), false, 3.4)
	k.lamp(Vector3(-353.0, 0, -248.0), 1.6, PI / 2, true, 5.6)
	k.board("霧見台  KIRIMI LOOKOUT", Vector3(-353.8, 2.4, -254.0), PI / 2, 0.6, B.WHITE, Color(0.12, 0.20, 0.14))
	k.box("paint", Vector3(-354.0, 0.9, -254.0), Vector3(0.16, 2.0, 0.16), B.TIMBER)
	k.person("idle", Vector3(-350.0, 0.02, -247.6), 4.4)
	k.person("idle", Vector3(-346.6, 0.02, -248.4), 2.4)
	k.person("idle", Vector3(-352.6, 0.02, -262.6), 4.6)
	k.at(0, 0, 0)

# The red bridge: two arches carrying the pass road over the stream.
static func bridge(k: Kit) -> void:
	var red := Color(0.50, 0.07, 0.05)
	var road := Plan.line(Plan.TOUGE)
	var over: Array = []
	for p: Vector3 in road:
		if Plan.bridged(p):
			over.append(p)
	if over.size() < 3:
		return
	var a: Vector3 = over[0]
	var b: Vector3 = over[-1]
	var way := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	var across := way.cross(Vector3.UP)
	var n := 14
	var last: Array = []
	for i in n + 1:
		var t := float(i) / n
		var deck := a.lerp(b, t) + Vector3.DOWN * 1.0
		var low := deck + Vector3.DOWN * (13.0 * pow(absf(t * 2.0 - 1.0), 2.0) + 0.7)
		var here: Array = []
		for e in [-1.0, 1.0]:
			var side: Vector3 = across * e * 7.6
			here.append(low + side)
			k.tube("metal", low + side, deck + side, 0.22, red, false, 7)
			if not last.is_empty():
				k.tube("metal", last[0 if e < 0 else 1], low + side, 0.55, red, true, 9)
				k.tube("metal", last[2 if e < 0 else 3], deck + side, 0.28, red, false, 7)
				k.tube("metal", last[0 if e < 0 else 1], deck + side, 0.1, red * 0.9, false, 5)
		k.tube("metal", here[0], here[1], 0.2, red, false, 7)
		if not last.is_empty():
			k.tube("metal", last[0], here[1], 0.1, red * 0.9, false, 5)
		here.append(deck - across * 7.6)
		here.append(deck + across * 7.6)
		last = here
	for p: Vector3 in [a, b]:
		k.box("concrete", p + Vector3.DOWN * 9.0, Vector3(20.0, 16.0, 5.0), CONC * 0.8, true, Vector3(0, atan2(way.x, way.z), 0))

# ------------------------------------------------------------------ the garage under the city

const NAMES := ["SPEED LAB", "ROTARY WORKS", "DRIFT DEN", "NIGHT TUNE"]
static func underground(k: Kit, s) -> void:
	# Four workshops in a row, each open to the lane and through to the next.
	for i in 4:
		var x0 := -180.0 + i * 30.0
		var mid := x0 + 15.0
		var hue: Color = [Color(0.95, 0.25, 0.5), Color(0.2, 0.8, 0.95), Color(0.5, 0.95, 0.3), Color(1.0, 0.7, 0.2)][i]
		var gaps: Array = [["s", mid, 5.4, 4.0]]
		if i > 0:
			gaps.append(["w", 204.0, 1.6, 2.8])
		if i < 3:
			gaps.append(["e", 204.0, 1.6, 2.8])
		k.hall(x0, x0 + 30.0, 198, 220, 4.8, gaps, Kit.SHED, Color(0.34, 0.36, 0.40), Kit.PLAIN, [Color(0.44, 0.38, 0.40), Color(0.36, 0.42, 0.46), Color(0.38, 0.42, 0.36), Color(0.46, 0.41, 0.34)][i])
		k.floor_(x0 + 0.4, x0 + 29.6, 198.4, 220, Kit.SLAB, Color(0.32, 0.33, 0.35), 0.03)
		B.fascia(k, mid - 8.0, mid + 8.0, 4.7, 220.0, 1.1, NAMES[i], hue, i % 2 == 0)
		B.door(k, mid, 220.0, 0.0)
		workshop(k, x0, i, hue)
	showroom(k)
	# The food street along the south side, facing in.
	var trades := ["ramen", "parts", "izakaya", "noodle", "records", "sushi"]
	for i in 6:
		k.at(-166.0 + i * 30.4, 0, 321.5, PI)
		B.room(k, -12.4, 12.4, -5.5, 5.5, 4.0, trades[i], i)
		B.clutter(k, 2.6, 12.0, 6.6, i + 2)
		k.at(0, 0, 0)
	# Parking, on the grid between the columns.
	for row: Array in [[246.0, 0.0], [296.0, PI]]:
		var x := -178.0
		while x < 6.0:
			k.line(x - 0.05, x + 0.05, row[0] - 2.5, row[0] + 2.5)
			if k.rng.randf() < 0.55:
				k.car(Vector3(x + 1.5, 0.02, row[0]), row[1])
			x += 3.0
	# The meet: seven cars on lit ground, bonnets towards the lane, and everybody who came.
	for i in 13:
		var at := Vector3(-172.0 + i * 14.4, 0, 266.5 + (i % 2) * 11.0)
		if absf(at.x + 86.0) < 5.0 and at.z > 270.0:
			continue
		var hue: Color = [Color(1.0, 0.2, 0.5), Color(0.15, 0.8, 1.0), Color(0.6, 0.35, 1.0), Color(1.0, 0.6, 0.15)][i % 4]
		var yaw := 0.4 + i * 0.9
		k.car(at + Vector3.UP * 0.02, yaw, [4, 8, 1, 4, 3, 8, 4][i % 7], [3, 4, 9, 1, 10, 6, 0, 11][i % 8])
		var b := Basis(Vector3.UP, yaw)
		for e: Array in [[Vector3(1.15, 0.05, 0), Vector3(0.1, 0.05, 3.6)], [Vector3(-1.15, 0.05, 0), Vector3(0.1, 0.05, 3.6)], [Vector3(0, 0.05, 2.3), Vector3(2.2, 0.05, 0.1)], [Vector3(0, 0.05, -2.3), Vector3(2.2, 0.05, 0.1)]]:
			k.lit(at + b * e[0], e[1], hue, 1.0, Vector3(0, yaw, 0))
		for q in 3:
			var o := Vector3(cos(i * 2.1 + q * 1.9), 0, sin(i * 2.1 + q * 1.9)) * (3.5 + 0.4 * q)
			k.person("idle", at + o + Vector3.UP * 0.02, atan2(o.x, o.z))
		k.pool(at, i % 2 == 0, 5.0)
	# Lanes on the floor, ducts and pipes under the roof, what the regulars have built between columns.
	for z in [237.5, 254.6, 288.4]:
		var x := -182.0
		while x < 12.0:
			k.line(x, x + 5.0, z - 0.07, z + 0.07, Color(0.74, 0.54, 0.10), 0.03)
			x += 9.0
	for z in [233.0, 287.0, 309.0]:
		k.box("metal", Vector3(-85, 5.35, z), Vector3(196, 0.6, 1.1), Color(0.42, 0.44, 0.46), false)
		for q in 24:
			k.box("metal", Vector3(-179.0 + q * 8.2, 5.35, z), Vector3(0.16, 0.7, 1.2), Color(0.32, 0.34, 0.36), false)
			k.tube("metal", Vector3(-179.0 + q * 8.2, 5.6, z), Vector3(-179.0 + q * 8.2, 6.4, z), 0.03, Kit.DARK, false, 4)
	for z in [241.0, 259.8, 292.4]:
		for q in 3:
			k.tube("metal", Vector3(-186, 5.8, z + q * 0.3), Vector3(16, 5.8, z + q * 0.3), 0.08, [Color(0.46, 0.12, 0.08), Color(0.16, 0.30, 0.40), Color(0.5, 0.48, 0.42)][q], false, 6)
	for i in 6:
		var cx := -187.0 + i * 34.0
		var side := 1.0 if i < 5 else -1.0
		match i % 3:
			0:
				k.tyres(Vector3(cx + side * 1.6, 0, 265.0), 5)
				k.tyres(Vector3(cx + side * 2.8, 0, 265.2), 3)
				k.drums(Vector3(cx + side * 2.0, 0, 303.4), 4)
			1:
				k.vending(Vector3(cx + side * 1.4, 0, 301.6), PI)
				k.vending(Vector3(cx + side * 2.5, 0, 301.6), PI)
				k.seat(Vector3(cx + side * 2.4, 0, 266.2), 0.0, 2)
			2:
				k.box("paint", Vector3(cx + side * 2.4, 0.55, 302.4), Vector3(3.0, 1.1, 0.8), B.TIMBER * 1.4)
				B.fascia(k, cx + side * 2.4 - 1.6, cx + side * 2.4 + 1.6, 2.4, 301.9, 0.6, "たこ焼き", B.RED, true)
				for e in [-1.5, 1.5]:
					k.tube("metal", Vector3(cx + side * 2.4 + e, 0, 302.0), Vector3(cx + side * 2.4 + e, 2.4, 302.0), 0.05, Kit.STEEL, false, 6)
				k.person("work", Vector3(cx + side * 2.4, 0.02, 303.6), PI)
				k.person("idle", Vector3(cx + side * 2.0, 0.02, 300.8), 0.0)
	for x in [-124.0, -48.0]:      # the sound system and its table
		for q in 3:
			k.box("paint", Vector3(x, 0.5 + q * 0.98, 284.0), Vector3(1.5, 0.94, 0.9), Kit.DARK)
			k.tube("metal", Vector3(x, 0.5 + q * 0.98, 283.5), Vector3(x, 0.5 + q * 0.98, 283.42), 0.34, Color(0.22, 0.22, 0.24), false, 12)
	k.table(Vector3(-86, 0, 284), Vector2(3.4, 0.9), 0.0, Kit.DARK)
	for e in [-0.9, 0.9]:
		k.drum("metal", Vector3(-86 + e, 0.8, 284), 0.24, 0.24, 0.05, Kit.STEEL, false, 14)
	k.person("work", Vector3(-86, 0.02, 285), PI)
	k.box("paint", Vector3(-86, 4.6, 285.6), Vector3(18.0, 1.8, 0.12), Color(0.10, 0.04, 0.09), false)
	k.words("深夜集会  MIDNIGHT MEET", Vector3(-86, 4.6, 285.5), PI, 1.1, Color(1.0, 0.5, 0.75))
	k.words("深夜集会  MIDNIGHT MEET", Vector3(-86, 4.6, 285.7), 0.0, 1.1, Color(1.0, 0.5, 0.75))
	# Tags on the columns, facing the lanes.
	var tags = load("res://graffiti.gd")
	for i in 5:
		k.spray(tags.tag(i * 2 + 1), Vector3(-153.0 + i * 34.0, 2.6, 264.38), Vector3.FORWARD, Vector2(1.15, 1.0))
	for x in [-187.9, 17.9]:
		k.fence(Vector3(x, 0, 236), Vector3(x, 0, 258), 2.4)
	k.board("地下整備街  UNDERGROUND GARAGE", Vector3(-86, 5.6, 189.7), PI, 1.2, Color(1.0, 0.5, 0.75))
	k.board("地下整備街  UNDERGROUND GARAGE", Vector3(-86, 5.6, 340.3), 0.0, 1.2, Color(1.0, 0.5, 0.75))

static func workshop(k: Kit, x0: float, i: int, hue: Color) -> void:
	# A car up on a two-post lift, another with its engine out, benches, tyres, the wall of parts.
	var lx := x0 + 6.0 if i % 2 == 0 else x0 + 24.0
	var ox := x0 + 24.0 if i % 2 == 0 else x0 + 6.0
	for e in [-1.6, 1.6]:
		k.box("paint", Vector3(lx + e, 1.7, 209), Vector3(0.36, 3.4, 0.4), hue * 0.5)
		k.box("metal", Vector3(lx + e * 0.62, 1.62, 209), Vector3(1.1, 0.12, 0.3), Kit.STEEL, false)
	k.box("paint", Vector3(lx, 3.4, 209), Vector3(3.5, 0.2, 0.4), hue * 0.5, false)
	k.car(Vector3(lx, 1.7, 209), 0.0 if i % 3 else PI, [4, 8, 1, 3][i], [3, 4, 1, 9][i])
	k.car(Vector3(ox, 0.02, 207.6), PI, [8, 4, 4, 1][i], [10, 5, 7, 2][i])
	var ex := Vector3(ox, 0, 213.4)      # the engine crane
	k.box("paint", ex + Vector3(0, 0.1, 0), Vector3(1.2, 0.14, 1.8), Color(0.5, 0.07, 0.06), false)
	k.tube("paint", ex + Vector3(0, 0.1, 0.7), ex + Vector3(0, 2.0, 0.7), 0.08, Color(0.5, 0.07, 0.06), true, 7)
	k.tube("paint", ex + Vector3(0, 2.0, 0.7), ex + Vector3(0, 2.2, -0.9), 0.07, Color(0.5, 0.07, 0.06), false, 7)
	k.tube("metal", ex + Vector3(0, 2.2, -0.9), ex + Vector3(0, 1.5, -0.9), 0.02, Kit.STEEL, false, 4)
	k.box("metal", ex + Vector3(0, 1.2, -0.9), Vector3(0.6, 0.6, 0.8), Color(0.42, 0.42, 0.44), false)
	for q in 4:
		k.tube("metal", ex + Vector3(-0.35, 1.35, -1.2 + q * 0.2), ex + Vector3(-0.5, 1.05, -1.2 + q * 0.2), 0.04, Color(0.6, 0.35, 0.16), false, 5)
	k.workbench(Vector3(x0 + 11.0, 0.03, 199.4), 0.0)
	k.workbench(Vector3(x0 + 15.0, 0.03, 199.4), 0.0)
	k.box("paint", Vector3(x0 + 13.0, 2.4, 198.5), Vector3(7.4, 1.7, 0.08), Color(0.24, 0.26, 0.28), false)
	for q in 22:       # the shadow board
		k.box("metal", Vector3(x0 + 9.7 + (q % 11) * 0.66, 2.0 + 0.75 * float(q / 11), 198.58), Vector3(0.08 + 0.05 * (q % 3), 0.4 + 0.12 * (q % 2), 0.04), Kit.STEEL * 1.4, false)
	for q in 3:
		k.box("paint", Vector3(x0 + 18.6 + q * 0.9, 0.55, 199.2), Vector3(0.8, 1.1, 0.6), hue * 0.55)
		for r in 5:
			k.box("metal", Vector3(x0 + 18.6 + q * 0.9, 0.2 + r * 0.2, 199.52), Vector3(0.6, 0.04, 0.03), Kit.STEEL * 1.5, false)
	# Wheels on the wall, panels and exhausts in the rack, tyres by the door.
	for q in 6:
		var w := Vector3(x0 + 2.0 + q * 1.1, 3.6, 198.45)
		k.tube("paint", w, w + Vector3(0, 0, 0.22), 0.44, Kit.TYRE, false, 14)
		k.tube("metal", w + Vector3(0, 0, 0.2), w + Vector3(0, 0, 0.26), 0.31, [Color(0.8, 0.66, 0.2), Color(0.75, 0.75, 0.78), Color(0.6, 0.3, 0.12)][(q + i) % 3], false, 10)
	k.tyres(Vector3(x0 + 2.0, 0.03, 217.8), 5)
	k.tyres(Vector3(x0 + 3.4, 0.03, 218.0), 3)
	k.box("metal", Vector3(x0 + 28.6, 1.2, 214.0), Vector3(0.9, 0.08, 5.0), Kit.STEEL, false)
	for q in 5:
		k.tube("metal", Vector3(x0 + 28.6, 1.4, 212.0 + q), Vector3(x0 + 28.6, 1.4, 212.8 + q), 0.16, Color(0.6, 0.6, 0.62), false, 9)
		k.box("paint", Vector3(x0 + 28.7, 0.6, 212.0 + q), Vector3(0.5, 1.1, 0.12), B.SIGNS[(q + i) % 7] * 0.5, false)
	k._solid_box(Vector3(x0 + 28.6, 0.9, 214.0), Vector3(0.9, 1.8, 5.0))
	# The counter by the door: till, helmets, photographs and cups.
	var cx := x0 + 23.4
	k.box("paint", Vector3(cx, 0.55, 216.8), Vector3(3.4, 1.1, 0.7), hue * 0.4)
	k.box("metal", Vector3(cx - 1.0, 1.24, 216.8), Vector3(0.4, 0.3, 0.36), Kit.DARK, false)
	for q in 3:
		k.drum("paint", Vector3(cx - 0.1 + q * 0.5, 1.1, 216.8), 0.17, 0.12, 0.26, B.SIGNS[(q * 2 + i) % 7] * 0.7, false, 10)
	k.person("work", Vector3(cx, 0.03, 215.8), 0.0)
	k.person("idle", Vector3(cx + 0.6, 0.03, 218.2), PI)
	for q in 4:
		k.box("paint", Vector3(x0 + 18.4 + q * 1.3, 2.6, 198.5), Vector3(1.0, 0.75, 0.05), Color(0.1, 0.09, 0.08), false)
		k.box("paint", Vector3(x0 + 18.4 + q * 1.3, 2.6, 198.54), Vector3(0.86, 0.6, 0.03), B.SIGNS[(q + i * 2) % 7] * 0.45, false)
		k.drum("metal", Vector3(x0 + 18.4 + q * 1.3, 3.2, 198.62), 0.06, 0.15, 0.3, Color(0.8, 0.6, 0.2), false, 9)
	k.box("paint", Vector3(x0 + 20.4, 3.16, 198.6), Vector3(5.2, 0.05, 0.3), B.TIMBER, false)
	k.person("work", Vector3(lx - 0.2, 0.03, 206.4), 0.4 * i)
	k.person("work", Vector3(ox + (1.9 if i % 2 else -1.9), 0.03, 210.6), 2.0 + i)
	_speciality(k, x0, i, hue)
	for x in [x0 + 8.0, x0 + 22.0]:
		k.lit(Vector3(x, 4.6, 209), Vector3(0.3, 0.06, 14.0), B.WHITE, 0.9)
	k.light(Vector3(x0 + 15, 4.6, 209), Vector3(x0 + 15, 0, 209), 15.0, 4.4, Color(0.95, 0.96, 1.0), 76.0)

# What each of the four is known for, between the bays, and the racks that part the bays from the way through.
static func _speciality(k: Kit, x0: float, i: int, hue: Color) -> void:
	for z in 5:      # steel under the roof, and a hoist rail
		k.box("metal", Vector3(x0 + 15.0, 4.55, 200.5 + z * 4.4), Vector3(29.0, 0.36, 0.2), Kit.STEEL * 0.7, false)
	k.box("paint", Vector3(x0 + 19.8, 4.25, 211.0), Vector3(0.16, 0.24, 15.0), Color(0.72, 0.52, 0.08), false)
	for x in [x0 + 2.4, x0 + 9.4, x0 + 20.6, x0 + 27.6]:      # the bays, painted out
		k.line(x - 0.06, x + 0.06, 206.0, 215.0, Color(0.72, 0.52, 0.08), 0.045)
	# A rack of parts along the walkway, open to both sides.
	var rx := x0 + 11.4
	for y in [0.35, 1.15, 1.95, 2.7]:
		k.box("metal", Vector3(rx, y, 211.0), Vector3(0.8, 0.05, 7.6), Kit.STEEL, false)
	for q in 5:
		for e in [-0.36, 0.36]:
			k.box("metal", Vector3(rx + e, 1.4, 207.3 + q * 1.85), Vector3(0.07, 2.8, 0.07), Kit.STEEL * 0.8, false)
	for y in 3:
		for q in 9:
			if (q + y * 2 + i) % 5 != 4:
				var tall := 0.28 + 0.1 * ((q + y) % 3)
				k.box("paint", Vector3(rx, 0.38 + y * 0.8 + tall * 0.5, 207.7 + q * 0.82), Vector3(0.6, tall, 0.62), B.SIGNS[(q * 3 + y + i) % 7] * (0.3 + 0.1 * (q % 2)), false)
	k._solid_box(Vector3(rx, 1.4, 211.0), Vector3(0.8, 2.8, 7.6))
	var c := Vector3(x0 + 18.4, 0.03, 211.0)
	match i:
		0:      # bodywork: kits on stands, a bonnet on trestles
			for q in 3:
				var at := c + Vector3(0, 0, -3.0 + q * 3.0)
				for e in [-0.7, 0.7]:
					k.tube("metal", at + Vector3(e, 0, 0), at + Vector3(e, 0.95, 0), 0.04, Kit.STEEL, false, 5)
				k.box("paint", at + Vector3(0, 1.0, 0), Vector3(1.8, 0.09, 1.1), [hue * 0.6, Color(0.75, 0.75, 0.76), Color(0.09, 0.09, 0.1)][q], true, Vector3(0.08, 0, 0))
				k.box("paint", at + Vector3(0, 1.3, -0.3), Vector3(1.6, 0.05, 0.3), Color(0.1, 0.1, 0.11), false, Vector3(-0.2, 0, 0))
		1:      # engines on stands in a row, one on the bench under a lamp
			for q in 3:
				load("res://vault/redline_blocks.gd").engine(k, c + Vector3(0, 0, -3.0 + q * 3.0))
			k.box("metal", c + Vector3(0, 3.0, 0), Vector3(0.7, 0.12, 6.4), Kit.DARK, false)
			k.lit(c + Vector3(0, 2.92, 0), Vector3(0.5, 0.04, 6.0), Color(0.8, 0.95, 1.0), 0.9)
		2:      # the dyno: rollers in the floor, a fan, the screen with the curve on it
			k.box("metal", c + Vector3(0, 0.05, 0), Vector3(2.6, 0.1, 5.2), Color(0.2, 0.2, 0.22), false)
			for q in 3:
				k.tube("metal", c + Vector3(-1.1, 0.12, -1.6 + q * 0.5), c + Vector3(1.1, 0.12, -1.6 + q * 0.5), 0.16, Kit.STEEL * 1.4, false, 12)
			k.drum("paint", c + Vector3(0, 0, 3.4), 0.4, 0.4, 0.12, Kit.DARK, false, 12)
			k.tube("paint", c + Vector3(0, 0.9, 3.2), c + Vector3(0, 0.9, 3.6), 0.75, Color(0.62, 0.48, 0.06), true, 18)
			k.box("paint", c + Vector3(0, 1.0, -3.8), Vector3(1.7, 2.0, 0.4), Kit.DARK)
			k.lit(c + Vector3(0, 1.55, -3.59), Vector3(1.4, 0.7, 0.02), Color(0.04, 0.2, 0.12), 0.5)
			for q in 9:
				k.lit(c + Vector3(-0.6 + q * 0.15, 1.3 + 0.45 * sin(q * 0.26), -3.57), Vector3(0.14, 0.03, 0.02), hue, 1.0)
		3:      # wheels: stacks to choose from, and the machine that fits them
			for q in 4:
				k.tyres(c + Vector3(-0.6 + 1.3 * (q % 2), 0, -3.2 + 1.3 * floorf(q / 2.0)), 3 + q % 3)
			k.box("paint", c + Vector3(0, 0.45, 1.6), Vector3(0.9, 0.9, 1.1), hue * 0.5)
			k.tube("metal", c + Vector3(0.5, 0.9, 1.6), c + Vector3(0.5, 2.0, 1.6), 0.07, Kit.STEEL, false, 7)
			k.tube("paint", c + Vector3(-0.1, 0.94, 1.6), c + Vector3(-0.1, 1.14, 1.6), 0.38, Kit.TYRE, false, 14)
			k.drums(c + Vector3(0, 0, 3.4), 2)
	k.spray(load("res://graffiti.gd").piece(i * 3 + 2), Vector3(x0 + 0.42, 2.7, 212.5), Vector3.RIGHT, Vector2(6.0, 2.4))

# GT MOTORS: glass to the lane, turntables, a wall of racing history, desks and a lounge.
static func showroom(k: Kit) -> void:
	k.hall(-48, 12, 198, 236, 5.4, [["w", 217.0, 3.0, 3.6], ["s", -18.0, 2.0, 3.0]], Kit.GLASS, Color(0.36, 0.38, 0.42), Kit.PLAIN, Color(0.62, 0.61, 0.60))
	k.floor_(-47.6, 11.6, 198.4, 235.6, Kit.TILES, Color(0.50, 0.50, 0.52), 0.03)
	k.board("GT MOTORS", Vector3(-48.4, 4.7, 217), -PI / 2, 1.1, B.WHITE, Color(0.06, 0.07, 0.10))
	for i in 3:
		var at := Vector3(-34.0 + i * 17.0, 0, 217 if i % 2 else 210)
		k.drum("metal", at, 3.3, 3.2, 0.26, Color(0.16, 0.16, 0.19), true, 28)
		k.drum("glow", at + Vector3.UP * 0.02, 3.36, 3.36, 0.06, Color(1.0, 0.3, 0.4, 0.8), false, 28)
		k.car(at + Vector3.UP * 0.28, 0.7 + i * 1.3, [4, 8, 4][i], [3, 1, 4][i])
		k.light(at + Vector3.UP * 5.1, at, 9.0, 4.0, Color(1.0, 0.96, 0.9), 50.0)
		k.box("paint", at + Vector3(3.8, 0.55, 2.0), Vector3(0.5, 1.1, 0.1), Kit.DARK, false)
	# The history wall: photographs, cups, a car door with its number, tyres off the last lap.
	for q in 9:
		var x := -42.0 + q * 5.4
		k.box("paint", Vector3(x, 2.3, 198.48), Vector3(2.8, 1.6, 0.08), Color(0.08, 0.07, 0.07), false)
		k.box("paint", Vector3(x, 2.3, 198.54), Vector3(2.5, 1.3, 0.04), B.SIGNS[q % 7] * 0.4, false)
		k.words(["86", "FD", "32", "7", "180", "S13", "Z", "11", "95"][q], Vector3(x, 2.3, 198.58), 0.0, 0.8, Color(0.9, 0.88, 0.82))
		k.box("paint", Vector3(x, 0.95, 198.8), Vector3(2.4, 0.08, 0.5), B.TIMBER, false)
		for e in 3:
			k.drum("metal", Vector3(x - 0.7 + e * 0.7, 1.0, 198.8), 0.07, 0.18, 0.42, Color(0.82, 0.62, 0.2) if e % 2 == 0 else Color(0.7, 0.7, 0.74), false, 10)
	for i in 2:
		var x := -4.0 + i * 8.0
		k.table(Vector3(x, 0.03, 231.6), Vector2(2.2, 1.0), 0.0, Color(0.18, 0.17, 0.17))
		k.box("glow", Vector3(x - 0.5, 1.14, 231.5), Vector3(0.6, 0.4, 0.04), Color(0.4, 0.6, 0.8, 0.4), false)
		k.box("paint", Vector3(x, 0.24, 233.0), Vector3(0.6, 0.47, 0.6), Color(0.12, 0.12, 0.13))
		k.sitter(Vector3(x, 0.5, 233.0), 0.0, 0.47, 0.28)
		k.person("idle", Vector3(x + 0.4, 0.03, 230.0), PI)
	for i in 2:
		k.box("paint", Vector3(-36.0 + i * 5.0, 0.24, 232.8), Vector3(3.6, 0.48, 1.0), Color(0.34, 0.06, 0.07))
		k.box("paint", Vector3(-36.0 + i * 5.0, 0.72, 233.4), Vector3(3.6, 0.6, 0.24), Color(0.34, 0.06, 0.07), false)
		k.sitter(Vector3(-36.6 + i * 5.0, 0.48, 232.7), 0.0, 0.48, 0.46)
	k.table(Vector3(-33.5, 0.03, 230.8), Vector2(1.8, 0.9), 0.0, B.TIMBER * 1.6)
	k.planter(-46.8, -40.0, 234.0, 235.2)
	# The floor between: engines on plinths, wheels on a double-sided wall, cases of small things, a row of bikes.
	for x in [-25.5, -8.5]:
		k.box("paint", Vector3(x, 0.2, 206.0), Vector3(2.6, 0.4, 2.6), Color(0.86, 0.86, 0.85))
		load("res://vault/redline_blocks.gd").engine(k, Vector3(x, 0.4, 206.0))
	k.box("paint", Vector3(-31.0, 1.5, 224.0), Vector3(9.0, 3.0, 0.3), Color(0.12, 0.12, 0.14))
	for q in 12:
		var w := Vector3(-34.6 + (q % 6) * 1.44, 0.85 + 1.3 * float(q / 6), 224.0)
		for e in [-1.0, 1.0]:
			k.tube("paint", w + Vector3(0, 0, e * 0.15), w + Vector3(0, 0, e * 0.32), 0.52, Kit.TYRE, false, 14)
			k.tube("metal", w + Vector3(0, 0, e * 0.28), w + Vector3(0, 0, e * 0.36), 0.38, [Color(0.8, 0.66, 0.2), Color(0.78, 0.78, 0.8), Color(0.14, 0.14, 0.15), Color(0.5, 0.26, 0.1)][q % 4], false, 10)
	for q in 3:
		var at := Vector3(-21.0 + q * 4.2, 0, 226.0 - (q % 2) * 2.4)
		k.box("paint", at + Vector3.UP * 0.45, Vector3(2.8, 0.9, 1.0), Color(0.14, 0.14, 0.16))
		k.box("glass", at + Vector3.UP * 1.1, Vector3(2.7, 0.4, 0.9), Color(0.6, 0.75, 0.8), false)
		for e in 5:
			k.box("paint", at + Vector3(-1.0 + e * 0.5, 1.0, 0), Vector3(0.24, 0.16, 0.4), B.SIGNS[(e + q * 2) % 7] * 0.7, false)
	k.box("paint", Vector3(7.6, 0.1, 219.0), Vector3(3.4, 0.2, 9.0), Color(0.16, 0.16, 0.19))
	for q in 2:
		k.bikes(Vector3(7.0, 0.2, 216.4 + q * 4.6), 3)
	# The sales office behind glass, with the desks in it.
	for run: Array in [[-9.0, -2.0], [1.6, 11.6]]:
		k.box("glass", Vector3((run[0] + run[1]) * 0.5, 1.4, 227.8), Vector3(run[1] - run[0], 2.8, 0.08), Color(0.6, 0.75, 0.8))
		k.box("metal", Vector3((run[0] + run[1]) * 0.5, 2.85, 227.8), Vector3(run[1] - run[0], 0.1, 0.14), Kit.DARK, false)
	k.box("glass", Vector3(-9.0, 1.4, 231.6), Vector3(0.08, 2.8, 7.6), Color(0.6, 0.75, 0.8))
	for z in 6:
		k.box("metal", Vector3(-18, 5.1, 201.0 + z * 6.4), Vector3(59.0, 0.34, 0.2), Color(0.16, 0.16, 0.18), false)
	for q in 5:      # banners over the cars
		var x := -40.0 + q * 11.0
		k.box("paint", Vector3(x, 3.9, 221.0), Vector3(1.5, 2.0, 0.05), B.SIGNS[(q * 2) % 7] * 0.5, false)
		for e in [-1.0, 1.0]:
			k.words(["峠", "夜", "速", "魂", "道"][q], Vector3(x, 3.9, 221.0 + e * 0.04), 0.0 if e > 0 else PI, 1.0, Color(0.92, 0.9, 0.84))
	k.person("idle", Vector3(-31.0, 0.03, 221.6), 0.0)
	k.person("idle", Vector3(-16.6, 0.03, 225.4), 0.0)
	k.person("idle", Vector3(4.6, 0.03, 218.0), PI / 2)
	k.person("idle", Vector3(-29.0, 0.03, 211.5), 4.6)
	k.person("idle", Vector3(-20.6, 0.03, 213.0), 1.0)
	for x in [-34.0, -17.0, 0.0]:
		k.lit(Vector3(x, 5.2, 224.0), Vector3(8.0, 0.05, 0.24), B.WHITE, 0.9)
	k.s.set_meta("doors", k.s.get_meta("doors", []) + [[Vector3(-51, 0.2, 217), Vector3(-44, 0.2, 217)]])

# ------------------------------------------------------------------ the service area on the expressway

const SA := [-186.0, 0.0, 300.0, 371.2]
static func service_area(k: Kit, s) -> void:
	var y := 13.0
	slab(k, SA[0], SA[1], SA[2], SA[3], y - 0.01, 1.0, Color(0.42, 0.41, 0.42))
	# Beams both ways, on columns that carry on up from the garage's own.
	for z in [302.0, 339.0, 361.0]:
		k.box("concrete", Vector3(-93, 11.55, z), Vector3(186, 0.9, 1.2), CONC * 0.85, false)
		for i in 6:
			var x := -187.0 + i * 34.0 + (2.0 if i == 0 else 0.0)
			var from := 7.0 if z < 345.0 else 0.0
			k.box("concrete", Vector3(x, (from + 11.3) * 0.5, z), Vector3(1.4, 11.3 - from, 1.4), CONC * 0.85)
			k.box("concrete", Vector3(x, 10.8, z), Vector3(2.4, 0.7, 2.4), CONC * 0.85, false)
	for i in 6:
		k.box("concrete", Vector3(-187.0 + i * 34.0 + (2.0 if i == 0 else 0.0), 11.5, 335), Vector3(1.0, 1.0, 70), CONC * 0.8, false)
	k.at(0, y, 0)
	k.floor_(SA[0] + 0.3, SA[1] - 0.3, 324.0, 371.0, Kit.ASPHALT, Color(0.29, 0.29, 0.30), 0.004)
	k.floor_(SA[0] + 0.3, SA[1] - 0.3, 300.3, 329.0, Kit.PAVING, Color(0.44, 0.42, 0.41), 0.012)
	# Edges: a low wall and a rail, open where the stairs come up.
	for e: Array in [[SA[0], -136.0], [-131.0, SA[1]]]:
		k.box("concrete", Vector3((e[0] + e[1]) * 0.5, 0.35, 300.15), Vector3(e[1] - e[0], 0.7, 0.3), CONC)
		k.tube("metal", Vector3(e[0], 1.1, 300.15), Vector3(e[1], 1.1, 300.15), 0.05, Kit.STEEL, false, 6)
	k.box("concrete", Vector3(SA[0] + 0.15, 0.55, 335.6), Vector3(0.3, 1.1, 71), CONC)
	for e: Array in [[300.0, 354.0], [358.0, 371.0]]:
		k.box("concrete", Vector3(SA[1] - 0.15, 0.55, (e[0] + e[1]) * 0.5), Vector3(0.3, 1.1, e[1] - e[0]), CONC)
	# Lanes and bays.
	for q in 3:
		k.words(["入口 IN", "P", "出口 OUT"][q], Vector3([-160.0, -93.0, -28.0][q], 0.03, 358.0), 0.0, 0.01, Color(0.8, 0.8, 0.76))
	for row: Array in [[333.6, 0.0], [350.4, PI]]:
		var x := -150.0
		while x < -46.0:
			k.line(x - 0.06, x + 0.06, row[0] - 2.7, row[0] + 2.7)
			if x < -49.0 and k.rng.randf() < 0.5:
				k.car(Vector3(x + 1.55, 0.02, row[0]), row[1] + (PI if k.rng.randf() < 0.3 else 0.0))
			x += 3.1
	for i in 6:       # a planted island down the middle
		var ix := -142.0 + i * 17.0
		k.planter(ix, ix + 11.0, 341.2, 342.8)
		k.tree(Vector3(ix + 5.5, 0.5, 342.0), 0.75, [Color(0.54, 0.14, 0.06), Color(0.58, 0.32, 0.07), Color(0.16, 0.28, 0.10)][i % 3])
	for i in 5:       # and longer ones for the lorries, along the west end
		k.line(-183.0, -170.0, 330.0 + i * 5.0 - 0.06, 330.0 + i * 5.0 + 0.06)
	k.trailer(Vector3(-176.5, 0.02, 337.5), PI / 2, Color(0.60, 0.60, 0.57), false)
	k.car(Vector3(-176.0, 0.02, 347.5), PI / 2, 9)
	# The hall: four kitchens along the back, a room full of tables, the shop beside it.
	k.at(0, y, 2)
	food_hall(k)
	k.at(-88.0, y, 314.0)
	B.konbini(k, 26.0, 26.0, 1, "ミッドナイト マート 24")
	k.at(-24.0, y, 315.0)
	B.fuel(k, 34.0, 28.0, 3, "HOSHI 石油  24h")
	# Between them: conveniences, the road map, a covered walk.
	k.at(-58.0, y, 311.0)
	k.hall(-8, 8, -7, 5, 3.4, [["s", -4.0, 1.2, 2.5], ["s", 4.0, 1.2, 2.5]], Kit.PLAIN, Color(0.62, 0.61, 0.58), Kit.PLAIN, Color(0.66, 0.70, 0.72))
	k.floor_(-7.6, 7.6, -6.6, 5, Kit.TILES, Color(0.56, 0.60, 0.62), 0.03)
	k.box("paint", Vector3(0, 1.6, -1), Vector3(0.3, 3.2, 11.0), Color(0.62, 0.66, 0.68))
	for e in [-1.0, 1.0]:
		k.words("お手洗い", Vector3(e * 4.0, 2.95, 5.06), 0.0, 0.42, [Color(0.75, 0.1, 0.15), Color(0.1, 0.25, 0.6)][int(e > 0)])
		for q in 4:
			k.box("paint", Vector3(e * (1.4 + q * 1.6), 1.1, -5.4), Vector3(0.06, 2.0, 2.0), Color(0.44, 0.52, 0.55))
			k.box("paint", Vector3(e * (2.2 + q * 1.6), 1.1, -4.4), Vector3(1.3, 1.9, 0.05), Color(0.50, 0.58, 0.60))
		k.box("paint", Vector3(e * 7.2, 0.8, 0.5), Vector3(0.6, 0.14, 4.0), Color(0.75, 0.75, 0.74))
		k.lit(Vector3(e * 7.55, 1.9, 0.5), Vector3(0.03, 1.0, 3.8), Color(0.75, 0.85, 0.9), 0.3)
		k.lit(Vector3(e * 4.0, 3.3, 0.0), Vector3(3.0, 0.05, 0.3), B.WHITE, 0.9)
	k.at(0, y, 0)
	k.box("paint", Vector3(-58, 1.5, 320.6), Vector3(5.0, 2.0, 0.16), Color(0.08, 0.20, 0.14))
	k.lit(Vector3(-58, 1.5, 320.7), Vector3(4.7, 1.7, 0.02), Color(0.55, 0.75, 0.62), 0.28)
	for q: Array in [[Vector3(-59.6, 1.2, 320.73), Vector3(-56.4, 1.2, 320.73)], [Vector3(-56.4, 1.2, 320.73), Vector3(-56.4, 1.9, 320.73)], [Vector3(-56.4, 1.9, 320.73), Vector3(-59.6, 1.9, 320.73)], [Vector3(-59.6, 1.9, 320.73), Vector3(-59.6, 1.2, 320.73)], [Vector3(-59.6, 1.9, 320.73), Vector3(-58.0, 2.2, 320.73)], [Vector3(-58.0, 2.2, 320.73), Vector3(-56.4, 1.9, 320.73)]]:
		k.tube("paint", q[0], q[1], 0.04, Color(0.7, 0.08, 0.08), false, 4)
	for i in 6:
		k.vending(Vector3(-72.6 + i * 1.1, 0, 318.6), 0.0)
	k.pool(Vector3(-70.0, 0, 320.4), false, 5.0)
	# The terrace over the city, with the mountain across it.
	for i in 3:
		telescope(k, Vector3(-181.0 + i * 7.0, 0, 301.4), PI)
		k.seat(Vector3(-178.0 + i * 7.6, 0, 304.6), 0.0, [2, 0, 1][i])
		k.planter(-183.0 + i * 8.4, -178.0 + i * 8.4, 309.0, 310.4)
	k.person("idle", Vector3(-180.0, 0.02, 302.4), 3.1)
	k.person("idle", Vector3(-172.8, 0.02, 302.6), 3.4)
	k.tree(Vector3(-182.0, 0.0, 322.0), 1.0, Color(0.54, 0.14, 0.06))
	k.tree(Vector3(-158.0, 0.0, 322.0), 1.0, Color(0.58, 0.32, 0.07))
	for x in [-180.0, -144.0, -110.0, -59.0]:
		k.lamp(Vector3(x, 0, 342.0), 1.8, 0.0, int(x) % 40 == 0, 6.8)
	for i in 8:
		k.person("idle", Vector3(-146.0 + i * 12.6, 0.02, 327.0 + (i % 3) * 0.9), i * 2.3)
	k.person("walk", Vector3(-150, 0.02, 325.6), 0.0, Vector3(-60, 0.02, 325.6))
	k.person("walk", Vector3(-70, 0.02, 324.2), 0.0, Vector3(-118, 0.02, 324.2))
	# The pylon by the road.
	for e in [-1.6, 1.6]:
		k.tube("metal", Vector3(-108 + e, -1, 361.4), Vector3(-108 + e, 11.0, 361.4), 0.18, Color(0.3, 0.32, 0.34), true, 8)
	for e in [-1.0, 1.0]:
		k.lit(Vector3(-108, 8.6, 361.4 + e * 0.3), Vector3(7.0, 4.4, 0.04), Color(0.06, 0.24, 0.16), 0.6)
		k.words("深夜 SA", Vector3(-108, 9.6, 361.4 + e * 0.34), 0.0 if e > 0 else PI, 1.3, Color(1, 1, 1))
		k.words("MIDNIGHT SERVICE AREA", Vector3(-108, 7.7, 361.4 + e * 0.34), 0.0 if e > 0 else PI, 0.48, Color(1, 1, 1))
	k.at(0, 0, 0)
	# Down to the garage roof on the city side, and to the street at the east end.
	stairs(k, s, "Service area roof stairs", Vector3(-150.4, 7, 297.6), Vector3(-136, 13, 297.6), 3.0)
	slab(k, -136, -131, 296.0, 300.4, 13.0, 0.6)
	k.box("concrete", Vector3(-131.6, 9.7, 296.6), Vector3(0.8, 5.4, 0.8), CONC * 0.85)
	stairs(k, s, "Service area street stairs", Vector3(2.4, 0, 352.4), Vector3(17, 6.5, 352.4), 3.0)
	slab(k, 17, 21.4, 350.8, 357.8, 6.5, 0.5)
	for z in [351.4, 357.2]:
		k.box("concrete", Vector3(20.8, 3.0, z), Vector3(0.7, 6.0, 0.7), CONC * 0.85)
	stairs(k, s, "Service area upper stairs", Vector3(17, 6.5, 356.2), Vector3(2.4, 13, 356.2), 3.0)
	slab(k, -0.2, 2.5, 354.6, 357.8, 13.0, 0.6)
	# What is under the deck beside the street.
	for i in 5:
		k.at(-170.0 + i * 33.0, 0, 355.0)
		if i % 2:
			B.coin(k, 28.0, 14.0, i + 3)
		else:
			k.container(Vector3(-7, 0, 1), 0.0, [Color(0.44, 0.16, 0.12), Color(0.16, 0.32, 0.38), Color(0.45, 0.35, 0.12)][i / 2 % 3])
			k.pallet(Vector3(4, 0, 0), i)
			k.pallet(Vector3(7, 0, 2), i + 1)
			k.person("work", Vector3(1.4, 0.02, 2.0), 1.0)
	k.at(0, 0, 0)
	var tags = load("res://graffiti.gd")
	for i in 4:
		k.spray(tags.tag(i * 3 + 2), Vector3(-119.0 + i * 34.0, 2.4, 360.28), Vector3.FORWARD, Vector2(1.35, 1.2))

static func food_hall(k: Kit) -> void:
	var x0 := -152.0
	var x1 := -106.0
	var z0 := 302.0
	var z1 := 324.0
	k.hall(x0, x1, z0, z1, 5.0, [["s", -138.0, 2.0, 2.8], ["s", -118.0, 2.0, 2.8], ["e", 316.0, 1.5, 2.7]], Kit.GLASS, Color(0.46, 0.42, 0.38), Kit.PLAIN, Color(0.62, 0.54, 0.44))
	k.floor_(x0 + 0.4, x1 - 0.4, z0 + 0.4, z1, Kit.TILES, Color(0.44, 0.36, 0.28), 0.03)
	B.tiled(k, x0, x1, z0, z1, 5.3, 4.0, B.ROOFS[0])
	B.fascia(k, -136.0, -120.0, 4.4, z1, 1.1, "お食事処  FOOD HALL", B.RED, true)
	for x in [-138.0, -118.0]:
		B.noren(k, x, 2.8, z1 + 0.16, 3.6, Color(0.10, 0.17, 0.34))
		k.pool(Vector3(x, 0, z1 + 2.0), true, 5.0)
		var f := k.frame
		k.s.set_meta("doors", k.s.get_meta("doors", []) + [[f * Vector3(x, 0.2, z1 + 2.2), f * Vector3(x, 0.2, z1 - 2.4)]])
	var stalls := [["ラーメン", B.RED], ["そば・うどん", B.ORANGE], ["カレー", B.YELLOW], ["定食", B.GREEN], ["たこ焼き", B.RED]]
	for i in 5:
		var x := x0 + 5.0 + i * 9.0
		k.box("paint", Vector3(x, 0.55, 307.0), Vector3(7.6, 1.1, 0.8), B.TIMBER * 1.5)
		k.box("metal", Vector3(x, 1.13, 307.0), Vector3(7.7, 0.06, 0.9), Kit.STEEL * 1.4, false)
		k.box("metal", Vector3(x, 0.45, 303.0), Vector3(7.6, 0.9, 0.9), Kit.STEEL)
		k.box("metal", Vector3(x, 3.0, 303.2), Vector3(5.0, 0.7, 1.3), Kit.STEEL * 0.8, false)
		k.box("paint", Vector3(x + 4.4, 1.8, 304.6), Vector3(0.2, 3.6, 5.0), Color(0.44, 0.34, 0.26))
		B.fascia(k, x - 3.8, x + 3.8, 3.5, 306.8, 0.8, stalls[i][0], stalls[i][1], i % 2 == 0)
		for q in 5:
			k.lit(Vector3(x - 2.8 + q * 1.4, 2.75, 307.0), Vector3(1.2, 0.5, 0.04), Color(0.85, 0.72, 0.5), 0.3)
			if q < 3:
				k.drum("metal", Vector3(x - 2.0 + q * 1.8, 0.9, 303.0), 0.3, 0.3, 0.4, Kit.STEEL * 1.3, false, 10)
			k.drum("paint", Vector3(x - 2.6 + q * 1.2, 1.16, 307.0), 0.08, 0.15, 0.08, Color(0.8, 0.78, 0.72), false, 9)
		k.person("work", Vector3(x + 0.6, 0.03, 305.4), 0.0)
		if i % 2 == 0:
			k.person("idle", Vector3(x - 0.4, 0.03, 308.6), PI)
	for i in 6:
		for j in 3:
			var c := Vector3(x0 + 6.2 + i * 6.7, 0.03, 312.4 + j * 3.7)
			if j == 2 and (absf(c.x + 138.0) < 3.2 or absf(c.x + 118.0) < 3.2):
				continue
			k.table(c, Vector2(2.4, 0.9), 0.0, Color(0.56, 0.42, 0.28))
			for e in [-1.0, 1.0]:
				k.box("paint", c + Vector3(0, 0.23, e * 0.86), Vector3(2.4, 0.44, 0.36), Color(0.36, 0.12, 0.08))
				for q in 2:
					if (i * 5 + j * 3 + q + int(e)) % 3 == 0:
						k.sitter(c + Vector3(-0.6 + q * 1.2, 0.45, e * 0.86), 0.0 if e > 0 else PI, 0.45, 0.18)
						k.drum("paint", c + Vector3(-0.6 + q * 1.2, 0.8, e * 0.2), 0.07, 0.14, 0.07, Color(0.8, 0.78, 0.72), false, 9)
	for i in 3:
		k.box("paint", Vector3(x1 - 0.8, 0.95, 318.6 + i * 1.2), Vector3(0.7, 1.9, 1.0), B.SIGNS[i] * 0.6)
		k.lit(Vector3(x1 - 1.17, 1.3, 318.6 + i * 1.2), Vector3(0.02, 0.8, 0.8), B.WHITE, 0.35)
	for i in 5:
		for j in 2:
			B.lantern(k, Vector3(x0 + 6.0 + i * 8.6, 4.1, 312.0 + j * 6.0), 1.6, B.PAPER)
	for x in [-140.0, -118.0]:
		k.light(Vector3(x, 4.8, 313), Vector3(x, 0, 313), 14.0, 4.4, Color(1.0, 0.80, 0.56), 76.0)

# ------------------------------------------------------------------ the expressway control centre

static func control(k: Kit, s) -> void:
	var x0 := 244.0
	var x1 := 300.0
	var z0 := 10.0
	var z1 := 38.0
	var skin := Color(0.50, 0.51, 0.52)
	var white := Color(0.60, 0.61, 0.61)
	# Three floors: the garage, the service floor, and the control room level with the road.
	k.at(0, 0, 0)
	k.floor_(238, 308, -10, 50, Kit.ASPHALT, Color(0.30, 0.30, 0.31), 0.012)
	k.hall(x0, x1, z0, z1, 6.2, [["s", 256.0, 4.0, 4.6], ["s", 270.0, 4.0, 4.6], ["s", 291.0, 1.3, 2.6], ["w", 24.0, 1.5, 2.7]], Kit.PLAIN, skin * 0.8, Kit.PLAIN, white * 0.8)
	k.at(0, 6.5, 0)
	k.hall(x0, x1, z0, z1, 6.2, [["e", 18.0, 1.3, 2.6], ["w", 24.0, 1.3, 2.6]], Kit.RIBBON, skin, Kit.PLAIN, white)
	k.floor_(x0 + 0.4, x1 - 0.4, z0 + 0.4, z1 - 0.4, Kit.TILES, Color(0.42, 0.44, 0.44), 0.03)
	k.at(0, 13, 0)
	k.hall(x0, x1, z0, z1, 4.7, [["n", 286.0, 1.8, 2.8], ["n", 254.0, 1.5, 2.8], ["e", 36.2, 1.2, 2.6]], Kit.GLASS, skin, Kit.PLAIN, Color(0.40, 0.44, 0.48))
	k.floor_(x0 + 0.4, x1 - 0.4, z0 + 0.4, z1 - 0.4, Kit.TILES, Color(0.24, 0.26, 0.30), 0.03)
	k.at(0, 0, 0)
	for y in [6.35, 12.85, 17.85]:
		k.box("concrete", Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5), Vector3(x1 - x0 + 0.5, 0.36, z1 - z0 + 0.5), CONC * 1.1, false)
	k.board("首都道路 管制センター  EXPRESSWAY CONTROL", Vector3(272, 16.6, 38.3), 0.0, 1.0, B.WHITE, Color(0.05, 0.12, 0.20), 40.0)
	k.words("管制", Vector3(299.0, 15.6, 9.9), PI, 1.6, Color(0.9, 0.92, 0.9))
	B.services(k, x0, z0, z1, 17.0, 3)

	# Ground: the patrol vans, the workshop, a plant room behind a wall with two doors.
	k.box("paint", Vector3(279.5, 3.1, 30.0), Vector3(0.3, 6.2, 15.6), white * 0.7)
	k.box("paint", Vector3(279.5, 3.1, 14.4), Vector3(0.3, 6.2, 8.0), white * 0.7)
	for i in 2:
		k.car(Vector3(256.0 + i * 14.0, 0.02, 26.0), 0.0, 5, 9)
		k.lit(Vector3(256.0 + i * 14.0, 2.35, 26.4), Vector3(1.0, 0.16, 0.22), B.ORANGE, 1.0)
		for e in [-2.6, 2.6]:
			k.line(256.0 + i * 14.0 + e - 0.06, 256.0 + i * 14.0 + e + 0.06, 20.0, 34.0, Color(0.75, 0.56, 0.1), 0.03)
	k.workbench(Vector3(262.6, 0.02, 11.2), 0.0)
	k.workbench(Vector3(266.8, 0.02, 11.2), 0.0)
	for i in 9:
		k.drum("paint", Vector3(246.0 + (i % 3) * 0.7, 0.02, 12.0 + (i / 3) * 0.7), 0.26, 0.05, 0.75, B.ORANGE * 0.9, false, 9)
	for i in 4:
		k.barrier(Vector3(246.0, 0.02, 16.0 + i * 1.0), Vector3(249.4, 0.02, 16.0 + i * 1.0), Color(0.7, 0.42, 0.08))
	k.tyres(Vector3(271.0, 0.02, 11.4), 5)
	k.tyres(Vector3(272.4, 0.02, 11.6), 4)
	for q in 5:       # signs waiting to go out
		k.box("paint", Vector3(274.6, 1.0, 13.0 + q * 0.24), Vector3(2.6, 1.5, 0.06), [Color(0.05, 0.26, 0.17), Color(0.06, 0.16, 0.42)][q % 2], false, Vector3(0.12, 0, 0))
	k._solid_box(Vector3(274.6, 0.8, 13.4), Vector3(2.6, 1.6, 1.4))
	k.box("metal", Vector3(276.8, 1.2, 28.0), Vector3(1.0, 2.4, 9.0), Color(0.28, 0.30, 0.32))
	for q in 24:
		k.box("paint", Vector3(276.26, 0.4 + 0.75 * float(q % 3), 24.0 + float(q / 3) * 1.1), Vector3(0.1, 0.5, 0.8), [Color(0.5, 0.3, 0.1), Color(0.2, 0.34, 0.4), Color(0.44, 0.42, 0.38)][q % 3], false)
	k.line(249.6, 249.72, 12.0, 34.0, Color(0.75, 0.56, 0.1), 0.03)
	k.person("work", Vector3(264.6, 0.03, 12.6), PI)
	k.person("work", Vector3(259.4, 0.03, 23.0), 2.0)
	k.generator(Vector3(285, 0.02, 16.0), 0.0)
	k.generator(Vector3(293, 0.02, 16.0), 0.0, Color(0.42, 0.34, 0.14))
	k.tank(Vector3(296.4, 0.02, 24.6), 1.7, 3.6, Color(0.36, 0.44, 0.46))
	k.pipes(Vector3(288, 4.6, 24.0), 16.0, 3, 0.18, Color(0.42, 0.24, 0.12))
	for i in 5:
		k.box("paint", Vector3(281.0, 1.1, 20.6 + i * 1.3), Vector3(0.8, 2.2, 1.2), Color(0.34, 0.40, 0.38))
		k.lit(Vector3(281.42, 1.6, 20.6 + i * 1.3), Vector3(0.02, 0.12, 0.5), [B.GREEN, B.RED, B.YELLOW][i % 3], 0.9)
	for p: Vector3 in [Vector3(262, 5.9, 24), Vector3(290, 5.9, 22)]:
		k.lit(p, Vector3(10.0, 0.06, 0.3), B.WHITE, 0.9)
		k.light(p, p + Vector3.DOWN * 5.9, 15.0, 4.0, Color(0.9, 0.95, 1.0), 76.0)

	# The service floor: a corridor down the middle and rooms off it.
	k.at(0, 6.53, 0)
	for z in [21.6, 26.4]:
		var at := x0 + 0.4
		for d: float in [250.0, 264.0, 279.0, 293.0]:
			k.box("paint", Vector3((at + d - 1.25) * 0.5, 1.6, z), Vector3(d - 1.25 - at, 3.2, 0.24), white * 0.85)
			k.box("paint", Vector3(d, 2.85, z), Vector3(2.5, 0.7, 0.24), white * 0.85, false)
			at = d + 1.25
		k.box("paint", Vector3((at + x1 - 0.4) * 0.5, 1.6, z), Vector3(x1 - 0.4 - at, 3.2, 0.24), white * 0.85)
		k.box("paint", Vector3((x0 + x1) * 0.5, 1.1, z + (0.13 if z < 24 else -0.13)), Vector3(x1 - x0 - 0.8, 0.14, 0.02), Color(0.10, 0.34, 0.42), false)
	k.box("paint", Vector3((x0 + x1) * 0.5, 3.3, 24.0), Vector3(x1 - x0 - 0.8, 0.1, 5.0), white * 0.6, false)
	for x: float in [257.0, 272.0, 286.0]:
		k.box("paint", Vector3(x, 1.6, 16.0), Vector3(0.24, 3.2, 11.0), white * 0.85)
		k.box("paint", Vector3(x, 1.6, 32.0), Vector3(0.24, 3.2, 11.0), white * 0.85)
	for i in 5:
		k.lit(Vector3(249.0 + i * 11.5, 3.2, 24.0), Vector3(4.0, 0.06, 0.24), B.WHITE, 0.9)
	k.tube("metal", Vector3(x0 + 1, 3.0, 22.3), Vector3(x1 - 1, 3.0, 22.3), 0.09, Color(0.5, 0.2, 0.1), false, 7)
	k.tube("metal", Vector3(x0 + 1, 3.0, 22.7), Vector3(x1 - 1, 3.0, 22.7), 0.07, Color(0.2, 0.36, 0.44), false, 7)
	for r in 2:       # machine rooms: racks with their lights
		for q in 7:
			var c := Vector3(274.0 + q * 1.5, 1.05, 13.4 + r * 3.6)
			k.box("metal", c, Vector3(0.9, 2.1, 1.0), Color(0.10, 0.11, 0.13))
			for e in 6:
				k.lit(c + Vector3(-0.25 + 0.1 * ((e * 3 + q) % 5), -0.7 + e * 0.28, 0.52), Vector3(0.22, 0.03, 0.02), [B.GREEN, B.BLUE, B.GREEN, B.ORANGE][(e + q + r) % 4], 1.0)
	for q in 7:       # switchgear
		k.box("paint", Vector3(259.4 + q * 1.7, 1.1, 11.4), Vector3(1.6, 2.2, 0.9), Color(0.40, 0.44, 0.42))
		k.drum("metal", Vector3(259.4 + q * 1.7, 1.5, 11.9), 0.14, 0.14, 0.05, B.WHITE, false, 10)
		k.lit(Vector3(259.4 + q * 1.7, 1.95, 11.87), Vector3(0.5, 0.08, 0.02), B.RED if q % 3 == 0 else B.GREEN, 0.9)
	k.box("paint", Vector3(250.0, 0.4, 13.0), Vector3(3.6, 0.78, 1.0), Color(0.34, 0.24, 0.16))      # the night desk
	k.sitter(Vector3(250.0, 0.47, 12.0), PI, 0.47, 0.2)
	k.box("paint", Vector3(250.0, 0.23, 12.0), Vector3(0.6, 0.47, 0.5), Color(0.14, 0.14, 0.16))
	k.box("paint", Vector3(246.0, 1.2, 17.0), Vector3(1.0, 2.4, 6.0), Color(0.42, 0.34, 0.24))
	for q in 6:       # lockers, and the break room
		k.box("metal", Vector3(259.0 + q * 0.8, 1.0, 37.2), Vector3(0.76, 2.0, 0.6), Color(0.30, 0.42, 0.44))
	k.seat(Vector3(262.0, 0, 34.0), PI, 1)
	k.table(Vector3(278.0, 0, 32.0), Vector2(3.0, 1.0), 0.0, Color(0.56, 0.54, 0.50))
	for e in [-1.0, 1.0]:
		k.box("paint", Vector3(278.0, 0.23, 32.0 + e * 0.95), Vector3(3.0, 0.46, 0.4), Color(0.20, 0.26, 0.32))
		k.sitter(Vector3(277.4 + e * 0.8, 0.46, 32.0 + e * 0.95), 0.0 if e > 0 else PI, 0.46, 0.18)
	k.box("paint", Vector3(278.0, 0.5, 36.8), Vector3(4.6, 1.0, 0.8), Color(0.62, 0.62, 0.60))
	k.vending(Vector3(283.6, 0, 36.6), PI)
	for q in 4:
		k.crates(Vector3(247.0 + q * 2.4, 0, 35.0), 4)
	for q in 5:
		k.box("paint", Vector3(289.0 + q * 2.0, 1.0, 36.8), Vector3(1.7, 2.0, 0.9), [Color(0.42, 0.34, 0.24), Color(0.26, 0.34, 0.38)][q % 2])
	k.person("work", Vector3(276.0, 0.0, 15.2), 0.4)
	k.person("work", Vector3(265.0, 0.0, 12.9), PI)
	k.person("walk", Vector3(247.0, 0.0, 24.0), 0.0, Vector3(296.0, 0.0, 24.0))
	for p: Vector3 in [Vector3(251, 3.0, 16), Vector3(265, 3.0, 16), Vector3(279, 3.0, 32)]:
		k.light(p, p + Vector3.DOWN * 3.0, 10.0, 3.0, Color(0.9, 0.95, 1.0), 76.0)

	# The control room: a wall of pictures of the road, and the desks that watch it.
	k.at(0, 13.03, 0)
	k.box("paint", Vector3(268, 2.2, 36.6), Vector3(34.0, 4.0, 0.6), Color(0.06, 0.07, 0.09))
	for q in 10:
		for r in 2:
			var c := Vector3(252.7 + q * 3.4, 1.35 + r * 1.85, 36.27)
			k.lit(c, Vector3(3.2, 1.7, 0.03), [Color(0.10, 0.24, 0.34), Color(0.14, 0.20, 0.30), Color(0.20, 0.17, 0.12)][(q + r) % 3], 0.55)
			for e in 3:       # a road, seen by a camera
				k.lit(c + Vector3((e - 1) * 0.5, -0.2, -0.03), Vector3(0.05, 1.0, 0.02), Color(0.7, 0.8, 0.8), 0.6, Vector3(0, 0, (e - 1) * -0.5))
			k.lit(c + Vector3(-0.9 + 0.3 * ((q * 3 + r) % 5), -0.45, -0.03), Vector3(0.22, 0.12, 0.02), B.RED if (q + r) % 4 == 0 else B.YELLOW, 0.9)
	for r in 3:
		var z := 31.0 - r * 4.6
		for i in 4:
			var x := 255.0 + i * 8.6
			k.box("paint", Vector3(x, 0.4, z), Vector3(5.6, 0.76, 1.0), Color(0.20, 0.22, 0.26))
			k.box("paint", Vector3(x, 0.79, z), Vector3(5.8, 0.05, 1.2), Color(0.46, 0.42, 0.36), false)
			for q in 4:
				k.box("paint", Vector3(x - 2.0 + q * 1.35, 1.12, z + 0.3), Vector3(0.9, 0.52, 0.06), Kit.DARK, false)
				k.lit(Vector3(x - 2.0 + q * 1.35, 1.12, z + 0.26), Vector3(0.82, 0.44, 0.02), [Color(0.2, 0.5, 0.6), Color(0.3, 0.55, 0.35), Color(0.5, 0.42, 0.2)][(q + i + r) % 3], 0.4)
			for q in 2:
				k.box("paint", Vector3(x - 1.4 + q * 2.8, 0.23, z - 1.0), Vector3(0.56, 0.47, 0.5), Color(0.10, 0.10, 0.12))
				k.box("paint", Vector3(x - 1.4 + q * 2.8, 0.78, z - 1.28), Vector3(0.5, 0.56, 0.08), Color(0.10, 0.10, 0.12), false)
				if (i + r + q) % 3 != 1:
					k.sitter(Vector3(x - 1.4 + q * 2.8, 0.47, z - 0.98), PI, 0.47, 0.22)
	k.box("paint", Vector3(292.6, 0.5, 24.0), Vector3(3.6, 1.0, 6.0), Color(0.18, 0.20, 0.24))       # the plan of the whole line, lit
	k.lit(Vector3(292.6, 1.02, 24.0), Vector3(3.3, 0.03, 5.7), Color(0.10, 0.26, 0.30), 0.6)
	for e: Array in [[Vector3(-1.2, 0, -2.2), Vector3(-1.2, 0, 2.2)], [Vector3(-1.2, 0, 2.2), Vector3(1.2, 0, 2.2)], [Vector3(1.2, 0, 2.2), Vector3(1.2, 0, -2.2)], [Vector3(1.2, 0, -2.2), Vector3(-1.2, 0, -2.2)], [Vector3(0, 0, -2.2), Vector3(0.4, 0, 2.2)]]:
		k.tube("glow", Vector3(292.6, 1.06, 24.0) + e[0], Vector3(292.6, 1.06, 24.0) + e[1], 0.04, Color(1.0, 0.6, 0.2, 0.8), false, 5)
	# Behind the desks: a glass meeting room, the duty officers, records, the machines that never stop.
	for e: Array in [[Vector3(249.6, 1.4, 19.0), Vector3(9.6, 2.8, 0.12)], [Vector3(254.4, 1.4, 17.4), Vector3(0.12, 2.8, 3.2)]]:
		k.box("glass", e[0], e[1], Color(0.36, 0.48, 0.52))
		k.box("metal", e[0] + Vector3.UP * 1.45, Vector3(e[1].x + 0.05, 0.1, e[1].z + 0.05), Kit.DARK, false)
	k.table(Vector3(248.4, 0, 15.4), Vector2(4.4, 1.3), 0.0, Color(0.42, 0.33, 0.24))
	for q in 3:
		k.box("paint", Vector3(246.9 + q * 1.5, 0.23, 16.6), Vector3(0.52, 0.47, 0.5), Color(0.10, 0.10, 0.12))
		if q != 1:
			k.sitter(Vector3(246.9 + q * 1.5, 0.47, 16.6), 0.0, 0.47, 0.22)
	k.lit(Vector3(244.5, 1.9, 15.4), Vector3(0.04, 1.4, 2.6), Color(0.3, 0.5, 0.55), 0.4)
	for q in 9:
		var rx := 262.0 + q * 1.3
		k.box("metal", Vector3(rx, 1.05, 11.2), Vector3(1.2, 2.1, 0.9), Color(0.11, 0.12, 0.14))
		for e in 7:
			k.lit(Vector3(rx - 0.3 + 0.12 * ((e * 3 + q) % 6), 0.35 + e * 0.25, 11.67), Vector3(0.26, 0.03, 0.02), [B.GREEN, B.BLUE, B.ORANGE][(e + q) % 3], 1.0)
	for q in 3:
		k.box("paint", Vector3(262.0 + q * 5.0, 0.4, 16.6), Vector3(3.0, 0.78, 1.0), Color(0.34, 0.28, 0.22))
		k.box("paint", Vector3(261.4 + q * 5.0, 1.05, 16.4), Vector3(0.8, 0.5, 0.05), Kit.DARK, false)
		k.box("paint", Vector3(262.0 + q * 5.0, 0.23, 17.7), Vector3(0.55, 0.47, 0.5), Color(0.10, 0.10, 0.12))
		if q != 1:
			k.sitter(Vector3(262.0 + q * 5.0, 0.47, 17.7), 0.0, 0.47, 0.22)
	for q in 4:
		k.box("paint", Vector3(292.0 + q * 1.8, 1.0, 10.9), Vector3(1.7, 2.0, 0.8), Color(0.30, 0.36, 0.38))
	k.planter(280.0, 283.2, 10.6, 11.6)
	k.box("paint", Vector3(268, 0.02, 20.0), Vector3(48, 0.02, 0.2), B.YELLOW * 0.6, false)
	k.person("idle", Vector3(290.0, 0.0, 22.6), PI / 2)
	k.person("idle", Vector3(290.0, 0.0, 25.2), PI / 2)
	for x in [258.0, 286.0]:
		k.lit(Vector3(x, 4.5, 24), Vector3(0.3, 0.05, 20), Color(0.75, 0.88, 1.0), 0.6)
		k.light(Vector3(x, 4.5, 24), Vector3(x, 0, 24), 14.0, 3.0, Color(0.72, 0.86, 1.0), 76.0)

	# The yard at road level: an emergency bay, parked patrols, cones, the way up to the roof.
	k.at(0, 13, 0)
	k.box("concrete", Vector3(272, -0.52, -0.6), Vector3(56, 1.0, 21.6), CONC)
	k.floor_(244.2, 299.8, -11.2, 9.9, Kit.ASPHALT, Color(0.30, 0.30, 0.31), 0.0)
	for x in [246.0, 272.0, 298.0]:
		k.box("concrete", Vector3(x, -7.0, 1.5), Vector3(1.4, 12.0, 1.4), CONC * 0.85)
	for x in [244.15, 299.85]:
		k.box("concrete", Vector3(x, 0.5, -0.6), Vector3(0.3, 1.0, 20.6), CONC)
	for i in 5:
		k.line(247.0 + i * 3.4 - 0.05, 247.0 + i * 3.4 + 0.05, -8.4, -3.2)
	k.car(Vector3(248.8, 0.02, -5.6), 0.0, 5, 9)
	k.car(Vector3(255.6, 0.02, -5.6), 0.0, 9)
	k.board("SOS  非常駐車帯", Vector3(296.4, 3.4, 2.4), PI, 0.6, B.ORANGE, Color(0.10, 0.10, 0.12))
	k.tube("metal", Vector3(296.4, 0, 2.5), Vector3(296.4, 3.2, 2.5), 0.08, Kit.STEEL, true, 7)
	k.lamp(Vector3(270.0, 0, 1.6), 1.8, 0.0, false, 6.4)
	k.person("work", Vector3(259.0, 0.02, -2.4), 1.0)
	k.at(0, 0, 0)
	stairs(k, s, "Control roof stairs", Vector3(262.4, 13, 8.2), Vector3(274.8, 18, 8.2), 2.6)
	slab(k, 274.8, 279.0, 6.8, 10.1, 18.0, 0.4)
	k.tube("metal", Vector3(278.4, 13, 7.2), Vector3(278.4, 17.6, 7.2), 0.12, Kit.STEEL, true, 8)
	for r: Array in [[Vector3(x0, 18, z0), Vector3(274.8, 18, z0)], [Vector3(279, 18, z0), Vector3(x1, 18, z0)], [Vector3(x0, 18, z1), Vector3(x1, 18, z1)], [Vector3(x0, 18, z0), Vector3(x0, 18, z1)], [Vector3(x1, 18, z0), Vector3(x1, 18, z1)]]:
		k.rail(r[0], r[1], Kit.STEEL)
	k.at(0, 18, 0)
	k.water_tank(Vector3(250, 0, 32), 1.5)
	k.box("metal", Vector3(290, 0.9, 32), Vector3(5.0, 1.8, 3.0), Color(0.46, 0.48, 0.48))
	for e in 4:       # the mast
		var a := e * PI / 2 + PI / 4
		k.tube("metal", Vector3(290 + cos(a) * 1.6, 0, 18 + sin(a) * 1.6), Vector3(290 + cos(a) * 0.3, 20, 18 + sin(a) * 0.3), 0.08, B.RED * 0.6, e == 0, 6)
		for r in 7:
			var b := a + PI / 2
			var r0 := 1.6 - r * 0.186
			var r1 := 1.6 - (r + 1) * 0.186
			k.tube("metal", Vector3(290 + cos(a) * r0, r * 2.86, 18 + sin(a) * r0), Vector3(290 + cos(b) * r1, (r + 1) * 2.86, 18 + sin(b) * r1), 0.04, Color(0.8, 0.8, 0.78) if r % 2 else B.RED * 0.6, false, 5)
	k.lit(Vector3(290, 20.2, 18), Vector3(0.4, 0.4, 0.4), B.RED, 1.2)
	for i in 3:
		k.drum("paint", Vector3(262.0 + i * 5.0, 0, 30.0), 0.12, 0.12, 1.2, Kit.STEEL, true, 7)
		k.tube("paint", Vector3(262.0 + i * 5.0, 1.5, 30.0), Vector3(262.0 + i * 5.0, 1.9, 30.6), 1.1, Color(0.78, 0.78, 0.76), false, 16)
	k.at(0, 0, 0)
	# The outside stair, floor by floor.
	stairs(k, s, "Control stairs lower", Vector3(301.7, 0, 35), Vector3(301.7, 6.5, 20), 2.6)
	slab(k, 300, 306.4, 16.2, 20.1, 6.5, 0.4)
	stairs(k, s, "Control stairs upper", Vector3(304.8, 6.5, 20), Vector3(304.8, 13, 35), 2.6)
	slab(k, 300, 306.4, 34.9, 38.2, 13.0, 0.4)
	for p: Vector3 in [Vector3(306, 0, 16.6), Vector3(306, 0, 37.8)]:
		k.tube("metal", p, Vector3(p.x, 6.2 if p.z < 20 else 12.7, p.z), 0.14, Kit.STEEL, true, 8)
	k.rail(Vector3(300, 6.5, 16.3), Vector3(306.3, 6.5, 16.3), Kit.STEEL)
	k.rail(Vector3(306.3, 6.5, 16.3), Vector3(306.3, 6.5, 20), Kit.STEEL)
	k.rail(Vector3(300, 13, 38.1), Vector3(306.3, 13, 38.1), Kit.STEEL)
	s.set_meta("doors", s.get_meta("doors", []) + [[Vector3(291, 0.2, 41), Vector3(291, 0.2, 35)]])

# ------------------------------------------------------------------ the depot

static func depot(k: Kit, s) -> void:
	for pair: Array in [[270.0, 0], [330.0, 1]]:
		var x0: float = pair[0]
		var n: int = pair[1]
		k.hall(x0, x0 + 42.0, 228, 270, 6.7, [["s", x0 + 11.0, 4.5, 4.6], ["s", x0 + 31.0, 4.5, 4.6], ["n", x0 + 21.0, 2.0, 3.0]], Kit.SHED, [Color(0.36, 0.42, 0.48), Color(0.46, 0.34, 0.28)][n], Kit.PLAIN, Color(0.42, 0.42, 0.41))
		k.floor_(x0 + 0.4, x0 + 41.6, 228.4, 270, Kit.SLAB, Color(0.34, 0.34, 0.35), 0.03)
		k.board(["BAY A  深山運送", "BAY B  塩見倉庫"][n], Vector3(x0 + 21.0, 5.8, 270.3), 0.0, 1.1, B.YELLOW)
		for r in 3:       # racking, three shelves high
			var z := 233.0 + r * 8.0
			var long := 26.0
			k._solid_box(Vector3(x0 + 21.0, 2.3, z), Vector3(long, 4.6, 1.2))
			for q in 9:
				k.box("paint", Vector3(x0 + 8.0 + q * long / 8.0, 2.4, z), Vector3(0.12, 4.8, 1.2), Color(0.10, 0.24, 0.46), false)
			for h in 3:
				k.box("paint", Vector3(x0 + 21.0, 0.2 + h * 1.6, z), Vector3(long, 0.12, 1.2), Color(0.62, 0.30, 0.06), false)
				for q in 16:
					if (q * 5 + h * 3 + r + n) % 7:
						k.box("paint", Vector3(x0 + 8.9 + q * 1.61, 0.75 + h * 1.6, z), Vector3(1.3, 0.8 + 0.2 * (q % 3), 1.0), [Color(0.44, 0.32, 0.20), Color(0.38, 0.28, 0.18), Color(0.26, 0.34, 0.38), Color(0.50, 0.48, 0.44)][(q * 3 + h + r) % 4], false)
		k.forklift(Vector3(x0 + 12.0, 0.03, 258.0), 0.6)
		for q in 4:
			k.pallet(Vector3(x0 + 24.0 + q * 3.4, 0.03, 259.0), q)
		k.person("work", Vector3(x0 + 21.0, 0.03, 262.6), 0.6)
		k.person("work", Vector3(x0 + 6.0, 0.03, 241.0), PI / 2)
		for z in [240.0, 260.0]:
			k.lit(Vector3(x0 + 21.0, 6.3, z), Vector3(16.0, 0.08, 0.4), B.WHITE, 0.9)
		B.door(k, x0 + 11.0, 270.0, 0.0)
		B.door(k, x0 + 31.0, 270.0, 0.0)
		k.at(x0 + 21.0, 7.0, 249.0)
		k.roof_gear(-14, 14, -14, 14, 0.0, false)
		k.at(0, 0, 0)
	slab(k, 312, 330, 244, 250, 7.0, 0.4, Color(0.40, 0.42, 0.45))
	for z in [244.1, 249.9]:
		k.rail(Vector3(312, 7, z), Vector3(330, 7, z), Color(0.7, 0.52, 0.1))
	stairs(k, s, "Depot stairs A", Vector3(291, 0, 287), Vector3(291, 7.0, 270), 4.0)
	stairs(k, s, "Depot stairs B", Vector3(351, 0, 287), Vector3(351, 7.0, 270), 4.0)
	# The dock, boxes, the crane over them, lorries and an office.
	slab(k, 270, 372, 296, 306, 1.1, 1.3)
	k.box("paint", Vector3(321, 1.12, 296.2), Vector3(102, 0.04, 0.4), Color(0.75, 0.56, 0.1), false)
	s.flight("Dock steps", Vector3(266, 0, 301), Vector3(270, 1.1, 301), 4.0, s.m(CONC, 0.1, 0.9))
	var paints := [Color(0.42, 0.13, 0.10), Color(0.12, 0.30, 0.36), Color(0.46, 0.34, 0.10), Color(0.24, 0.34, 0.20), Color(0.44, 0.43, 0.41)]
	for i in 10:
		var at := Vector3(280.0 + (i % 5) * 20.5, 0, 322.0 + float(i / 5) * 14.0)
		k.container(at, 0.0, paints[i % 5], i == 3 or i == 6)
		if i % 2 == 0:
			k.container(at + Vector3.UP * 2.62, 0.0, paints[(i + 2) % 5])
	for x in [268.0, 374.0]:
		for z in [314.6, 344.6]:
			k.box("metal", Vector3(x, 7.5, z), Vector3(1.0, 15.0, 1.0), Color(0.60, 0.42, 0.06))
		k.box("metal", Vector3(x, 3.0, 329.6), Vector3(0.6, 0.6, 30.0), Color(0.60, 0.42, 0.06), false)
	for z in [314.6, 344.6]:
		k.box("metal", Vector3(321, 15.6, z), Vector3(107.4, 1.2, 1.2), Color(0.60, 0.42, 0.06))
	k.box("metal", Vector3(312, 16.4, 329.6), Vector3(3.0, 1.2, 31.6), Color(0.52, 0.36, 0.05))
	k.box("paint", Vector3(312, 15.0, 336.0), Vector3(2.4, 2.0, 2.4), Color(0.30, 0.34, 0.36), false)
	for e in [-0.8, 0.8]:
		k.tube("metal", Vector3(312 + e, 15.8, 326), Vector3(312 + e, 9.6, 326), 0.03, Kit.DARK, false, 4)
	k.container(Vector3(312, 7.0, 326), 0.0, paints[1])
	k.board("SHIOMI FREIGHT  塩見貨物", Vector3(321, 17.4, 345.4), 0.0, 1.5, B.YELLOW)
	for i in 4:
		k.pallet(Vector3(282.0 + i * 24.0, 1.1, 301.0 + (i % 2) * 1.6), i)
	k.forklift(Vector3(332, 1.1, 302), -1.2)
	k.person("work", Vector3(300, 1.12, 301), 1.0)
	k.person("work", Vector3(344, 1.12, 303), 3.0)
	k.cabin(Vector3(364, 0, 281), PI, Color(0.44, 0.46, 0.44), "事務所 OFFICE")
	k.car(Vector3(306, 0.02, 291), PI / 2, 9)
	k.car(Vector3(330, 0.02, 291), PI / 2, 5)
	k.flood(Vector3(268.6, 0, 292), 0.8)
	k.flood(Vector3(374.4, 0, 292), -0.8)

# ------------------------------------------------------------------ everybody else out of doors

static func people(k: Kit, roads_near: Dictionary) -> void:
	k.at(0, 0, 0)
	k.rng.seed = 6006
	for i in 26:
		var along := -310.0 + i * 25.0
		var z: float = [68.4, 51.6, 180.4, 163.6][i % 4]
		if along > (225.0 if z > 100.0 else 365.0):
			continue
		var a := Vector3(along, 0.02, z)
		var b := Vector3(along + 15.0, 0.02, z)
		if minf(Plan.Line.clearance(roads_near, a.x, a.z), Plan.Line.clearance(roads_near, b.x, b.z)) > 0.6:
			k.person("walk", a, 0.0, b)
	for i in 9:
		var x := 106.0 + i * 23.0
		k.person("walk", Vector3(x, 0.02, -92.6 - (i % 2)), 0.0, Vector3(x + 15.0, 0.02, -92.6 - (i % 2)))
	for i in 3:
		k.person("walk", Vector3(-60.0 + i * 13.0, 0.02, -93.0), 0.0, Vector3(-50.0 + i * 13.0, 0.02, -93.0))
