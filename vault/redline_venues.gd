extends RefCounted
# Redline City's own places: the tachometer, the car park, the charging station, the dealership, the
# tuning garages, AFTERBURN, the meet, the works, the tunnel and what goes on under the expressway.
# All of it is poured through the city kit in world coordinates; `k` is the kit, `s` the arena site.

const Kit := preload("res://vault/city_kit.gd")
const Blocks := preload("res://vault/redline_blocks.gd")
const Plan := preload("res://vault/redline_plan.gd")
const Club := preload("res://vault/neon_club.gd")
const Graffiti := preload("res://graffiti.gd")
const D := preload("res://vault/kickflip_district.gd")

const PINK := Blocks.PINK
const CYAN := Blocks.CYAN
const AMBER := Blocks.AMBER
const LIME := Blocks.LIME
const VIOLET := Blocks.VIOLET
const RED := Blocks.RED
const NEONS := Blocks.NEONS
const WHITE := Color(1.0, 0.95, 0.86)
const STONE := Color(0.50, 0.48, 0.52)

static func build(k: Kit, s) -> void:
	k.at(0, 0, 0)
	k.rng.seed = 90
	for place: Callable in [tachometer, car_park, charging, dealership, workshops, club, meet, works, tunnel, undercroft]:
		k.at(0, 0, 0)
		place.call(k, s)

# ------------------------------------------------------------------ the tachometer

static func tachometer(k: Kit, s) -> void:
	var c := Vector3(15, 0, 100)
	k.floor_(-10, 40, 78, 122, Kit.TILES, Color(0.44, 0.41, 0.47), 0.012)
	# A plinth with steps on its south side.
	k.box("concrete", c + Vector3(0, 1.5, 0), Vector3(18, 3.0, 18), STONE)
	k.floor_(6, 24, 91, 109, Kit.PAVING, Color(0.52, 0.48, 0.54), 3.012)
	k.box("concrete", c + Vector3(0, 2.9, 0), Vector3(18.6, 0.24, 18.6), STONE * 1.25, false)
	s.root = k.root
	s.flight("Tower steps", Vector3(c.x, 0, c.z + 16), Vector3(c.x, 3.0, c.z + 9), 6.0, D.concrete(s, Color("5a5670")))
	for d in [-1.0, 1.0]:
		k.lit(c + Vector3(0, 0.3 if d < 0 else 2.6, 9.03), Vector3(18, 0.08, 0.06), PINK if d < 0 else CYAN, 0.8)
		k.lit(c + Vector3(d * 9.03, 2.6, 0), Vector3(0.06, 0.08, 18), CYAN, 0.8)
		k.planter(c.x + d * 6.0 - 2.2, c.x + d * 6.0 + 2.2, c.z + 9.8, c.z + 11.0)
	# Two braced legs carry the dial.
	for side in [-6.0, 6.0]:
		k.box("metal", c + Vector3(side, 14.5, 0), Vector3(2.2, 23.0, 2.6), Color(0.26, 0.27, 0.36))
		for d in [-1.0, 1.0]:
			k.lit(c + Vector3(side, 14.0, d * 1.33), Vector3(0.3, 21.0, 0.06), CYAN if side < 0 else PINK, 0.85)
	for i in 4:
		var y := 5.0 + i * 5.0
		k.tube("metal", c + Vector3(-6, y, 0), c + Vector3(6, y + 5.0, 0), 0.22, Kit.STEEL, false, 7)
		k.tube("metal", c + Vector3(6, y, 0), c + Vector3(-6, y + 5.0, 0), 0.22, Kit.STEEL, false, 7)
		k.box("metal", c + Vector3(0, y + 5.0, 0), Vector3(12, 0.4, 0.8), Kit.STEEL, false)
	# A round dial, both ways: bezel, ticks, figures, the needle in the red.
	var hub := c + Vector3(0, 38, 0)
	k.tube("metal", hub - Vector3(0, 0, 1.3), hub + Vector3(0, 0, 1.3), 14.6, Color(0.30, 0.31, 0.38), true, 48)
	for face in [-1.0, 1.0]:
		var out := Vector3(0, 0, face)
		k.tube("paint", hub, hub + out * 1.42, 13.7, Color(0.045, 0.04, 0.075), false, 48)
		for i in 48:
			var a := TAU * i / 48.0
			k.lit(hub + Vector3(cos(a), sin(a), 0) * 14.15 + out * 1.34, Vector3(1.9, 0.26, 0.12), CYAN, 0.8, Vector3(0, 0, a + PI / 2))
		var flip: float = face        # left to right for whoever is looking
		for i in 49:
			var t := i / 48.0
			var a := lerpf(PI * 1.2, -PI * 0.2, t)
			var way := Vector3(cos(a) * flip, sin(a), 0)
			var red := t > 0.77
			var major := i % 6 == 0
			k.lit(hub + way * (12.4 if not major else 11.9) + out * 1.5, Vector3(1.0 if not major else 2.1, 0.2 if not major else 0.42, 0.1), RED if red else WHITE, 0.9 if major or red else 0.5, Vector3(0, 0, a if flip > 0 else PI - a))
			if major:
				k.words(str(i / 6), hub + way * 9.4 + out * 1.5, 0.0 if face > 0 else PI, 2.3, Color(1.0, 0.45, 0.4) if red else Color(0.95, 0.97, 1.0))
		var a := lerpf(PI * 1.2, -PI * 0.2, 0.84)
		k.lit(hub + Vector3(cos(a) * flip, sin(a), 0) * 4.6 + out * 1.7, Vector3(12.0, 0.6, 0.16), AMBER, 1.0, Vector3(0, 0, a if flip > 0 else PI - a))
		k.tube("metal", hub, hub + out * 2.0, 1.3, Kit.STEEL * 1.3, false, 20)
		k.words("REDLINE", hub + Vector3(0, -5.2, 0) + out * 1.5, 0.0 if face > 0 else PI, 2.5, Color(1.0, 0.45, 0.62))
		k.words("x1000", hub + Vector3(0, 4.4, 0) + out * 1.5, 0.0 if face > 0 else PI, 1.0, Color(0.6, 0.8, 0.9))
	# The square round it.
	for x in [-6.0, 36.0]:
		for z in [84.0, 100.0, 116.0]:
			k.tree(Vector3(x, 0, z), 1.0, Color(0.50, 0.28, 0.36))
			k.floor_(x - 1.0, x + 1.0, z - 1.0, z + 1.0, Kit.GRAVEL, Color(0.30, 0.24, 0.20), 0.02)
		k.seat(Vector3(x + (2.6 if x < 0 else -2.6), 0, 92), PI / 2 if x < 0 else -PI / 2, 2)
		k.seat(Vector3(x + (2.6 if x < 0 else -2.6), 0, 108), PI / 2 if x < 0 else -PI / 2, 1)
	for p: Array in [[0.0, 120.0, PI], [30.0, 120.0, PI], [0.0, 80.0, 0.0], [30.0, 80.0, 0.0]]:
		k.lamp(Vector3(p[0], 0, p[1]), 0.9, p[2], true, 4.8)
	k.vending(Vector3(8.0, 0, 112.4), 0.0)
	k.vending(Vector3(22.0, 0, 112.4), 0.0)
	for i in 5:
		k.person("idle", Vector3(6.0 + i * 1.2 + (6.0 if i > 2 else 0.0), 0.02, 115.0 + (i % 2)), i * 1.9)
	k.person("walk", Vector3(-4.0, 0.02, 119.0), 0.0, Vector3(34.0, 0.02, 119.0))
	k.person("walk", Vector3(33.0, 0.02, 81.0), 0.0, Vector3(-3.0, 0.02, 81.0))

# ------------------------------------------------------------------ park + charge

static func car_park(k: Kit, s) -> void:
	var x0 := 190.0
	var x1 := 274.0
	var z0 := -100.0
	var z1 := 58.0
	var deck := Color(0.50, 0.49, 0.53)
	k.floor_(172, 292, -112, 70, Kit.SLAB, Color(0.44, 0.43, 0.45), 0.008)
	k.floor_(x0, x1, z0, z1, Kit.ASPHALT, Color(0.34, 0.33, 0.35), 0.014)
	for level in [1, 2]:
		var y: float = level * 5.0
		# Each deck leaves the ramp's slot open: the east side for the first, the west for the second.
		var slot_x := x1 - 12.0 if level == 1 else x0
		var slabs := [[x0, x1, z0, z0 + 48.0], [x0, x1, z0 + 112.0, z1]]
		slabs.append([x0, slot_x, z0 + 48.0, z0 + 112.0] if level == 1 else [x0 + 12.0, x1, z0 + 48.0, z0 + 112.0])
		for b: Array in slabs:
			k.box("concrete", Vector3((b[0] + b[1]) * 0.5, y - 0.2, (b[2] + b[3]) * 0.5), Vector3(b[1] - b[0], 0.4, b[3] - b[2]), deck)
			k.floor_(b[0], b[1], b[2], b[3], Kit.SLAB, Color(0.42, 0.41, 0.44), y + 0.008)
			for x in range(int(b[0]) + 6, int(b[1]) - 2, 14):
				k.box("concrete", Vector3(x, y - 0.6, (b[2] + b[3]) * 0.5), Vector3(0.5, 0.5, b[3] - b[2]), deck * 0.85, false)
		var glow: Color = CYAN if level == 1 else PINK
		for e: Array in [[x0 + 0.15, (z0 + z1) * 0.5, 0.3, z1 - z0], [x1 - 0.15, (z0 + z1) * 0.5, 0.3, z1 - z0], [(x0 + x1) * 0.5, z0 + 0.15, x1 - x0, 0.3], [(x0 + x1) * 0.5, z1 - 0.15, x1 - x0, 0.3]]:
			k.box("concrete", Vector3(e[0], y + 0.4, e[1]), Vector3(e[2], 1.2, e[3]), deck * 1.2)
			k.lit(Vector3(e[0], y + 1.04, e[1]), Vector3(e[2] + 0.1, 0.09, e[3] + 0.1), glow, 0.9)
			k.lit(Vector3(e[0], y - 0.55, e[1]), Vector3(e[2] + 0.1, 0.05, e[3] + 0.1), glow, 0.45)
	# Louvred screens on the outside: the building reads as a building.
	for i in int((x1 - x0) / 1.4):
		if i % 10 < 7:
			var h: float = 9.6 + 1.2 * sin(i * 0.5)
			for z in [z0 - 0.35, z1 + 0.35]:
				k.box("metal", Vector3(x0 + 0.7 + i * 1.4, 3.2 + h * 0.5, z), Vector3(0.12, h - 0.6, 0.5), [Color(0.42, 0.44, 0.52), Color(0.52, 0.34, 0.42)][int(i / 10) % 2], false, Vector3(0, 0.5, 0))
	for i in int((z1 - z0) / 1.4):
		if i % 12 < 9:
			var h: float = 9.6 + 1.2 * sin(i * 0.4)
			for x in [x0 - 0.35, x1 + 0.35]:
				k.box("metal", Vector3(x, 3.2 + h * 0.5, z0 + 0.7 + i * 1.4), Vector3(0.5, h - 0.6, 0.12), [Color(0.42, 0.44, 0.52), Color(0.34, 0.46, 0.50)][int(i / 12) % 2], false, Vector3(0, 0.5, 0))
	for x in [x0 + 0.8, x0 + 28.0, x1 - 28.0, x1 - 0.8]:
		for z in [z0 + 0.8, z0 + 24.0, z0 + 46.0, z0 + 80.0, z0 + 114.0, z0 + 136.0, z1 - 0.8]:
			if (x < x0 + 14.0 or x > x1 - 14.0) and z > z0 + 47.0 and z < z0 + 113.0 and (x == x0 + 0.8 or x == x1 - 0.8):
				continue
			k.box("concrete", Vector3(x, 4.8, z), Vector3(1.0, 9.6, 1.0), deck)
			for y in [0.0, 5.0]:
				k.box("paint", Vector3(x, y + 0.75, z), Vector3(1.06, 1.0, 1.06), Kit.YELLOW * 0.9, false)
				k.box("paint", Vector3(x, y + 0.75, z), Vector3(1.08, 0.3, 1.08), Kit.DARK, false)
	var B := preload("res://arena_builder.gd")
	var stone: StandardMaterial3D = D.concrete(s, Color("716d80"))
	s.root = k.root
	B.add_ramp(k.root, "Park ramp 1", Vector3(x1 - 6.0, 0, z0 + 100.0), Vector3(x1 - 6.0, 5.0, z0 + 48.0), 11.0, stone)
	s.ramps.append({"entry": Vector3(x1 - 6.0, 0, z0 + 100.0), "landing": Vector3(x1 - 6.0, 5.0, z0 + 48.0)})
	B.add_ramp(k.root, "Park ramp 2", Vector3(x0 + 6.0, 5.0, z0 + 60.0), Vector3(x0 + 6.0, 10.0, z0 + 112.0), 11.0, stone)
	s.ramps.append({"entry": Vector3(x0 + 6.0, 5.0, z0 + 60.0), "landing": Vector3(x0 + 6.0, 10.0, z0 + 112.0)})
	# Bays, numbers, lights; the way up kept clear.
	for level in 3:
		var y := level * 5.0
		for block: Array in [[z0 + 9.0, 0], [z0 + 30.0, 1], [z0 + 125.0, 2], [z1 - 7.0, 3]]:
			for i in 25:
				var x := x0 + 16.0 + i * 2.8
				if x > x1 - 14.0:
					break
				k.line(x - 0.06, x + 0.06, block[0] - 2.6, block[0] + 2.6, Color(0.82, 0.80, 0.74), y + 0.022)
				if k.rng.randf() < [0.74, 0.58, 0.30][level] and x + 2.8 < x1 - 14.0 and absf(x + 1.4 - (x0 + 28.0)) > 1.6 and absf(x + 1.4 - (x1 - 28.0)) > 1.6 and absf(x + 1.4 - 232.0) > 5.0:
					k.car(Vector3(x + 1.4, y + 0.015, block[0]), 0.0 if i % 3 else PI)
		for z in [z0 + 24.0, z0 + 62.0, z0 + 98.0, z0 + 136.0]:
			for x in [x0 + 18.0, (x0 + x1) * 0.5, x1 - 18.0]:
				if level < 2:
					k.box("metal", Vector3(x, y + 4.42, z), Vector3(3.2, 0.1, 0.4), Kit.DARK, false)
					k.lit(Vector3(x, y + 4.35, z), Vector3(3.0, 0.05, 0.24), Color(0.92, 0.95, 1.0), 0.9)
					k.pool(Vector3(x, y, z), false, 6.0)
			if level < 2:
				k.words(["A", "B", "C", "D"][int((z - z0) / 36.0) % 4] + str(level + 1), Vector3(x0 + 28.0, y + 2.4, z0 + 45.45 if z < z0 + 60 else z0 + 113.45), PI, 1.1, Color(0.95, 0.92, 0.86))
		for z in range(int(z0) + 20, int(z1) - 16, 26):       # arrows down the aisle
			k.box("paint", Vector3(232, y + 0.024, z), Vector3(0.24, 0.012, 3.0), Color(0.82, 0.80, 0.74), false)
			for d in [-1.0, 1.0]:
				k.box("paint", Vector3(232 + d * 0.42, y + 0.024, z - 1.1), Vector3(0.2, 0.012, 1.2), Color(0.82, 0.80, 0.74), false, Vector3(0, d * 0.7, 0))
	# On the roof: chargers, a van selling coffee, people with nowhere to be.
	for i in 6:
		var p := Vector3(206.0 + i * 8.0, 10.0, z1 - 3.2)
		k.box("paint", p + Vector3.UP * 0.9, Vector3(0.6, 1.8, 0.4), Color(0.85, 0.85, 0.88))
		k.lit(p + Vector3(0, 1.3, -0.22), Vector3(0.4, 0.4, 0.04), LIME, 0.9)
	# A ring to slide round, solar roofs over the edge bays, a wall of light with somebody's film on it.
	for r in [9.0, 13.0]:
		for i in 40:
			var a := TAU * i / 40.0
			k.box("paint", Vector3(232 + cos(a) * r, 10.02, 5 + sin(a) * r), Vector3(r * 0.13, 0.012, 0.22), Kit.YELLOW if r < 10 else Color(0.8, 0.8, 0.76), false, Vector3(0, -a + PI / 2, 0))
	for i in 12:
		k.tyres(Vector3(232 + cos(TAU * i / 12.0) * 15.5, 10.0, 5 + sin(TAU * i / 12.0) * 15.5), 2 + i % 2)
	for z in [-89.0, -72.0, -55.0]:
		for x in [218.0, 246.0]:
			for d in [-9.0, 9.0]:
				k.tube("metal", Vector3(x + d, 10.0, z), Vector3(x + d, 13.0, z), 0.12, Kit.STEEL, true, 8)
			k.box("paint", Vector3(x, 13.2, z), Vector3(22, 0.12, 6.4), Color(0.06, 0.09, 0.18), true, Vector3(0.12, 0, 0))
			for n in 10:
				k.box("metal", Vector3(x - 9.9 + n * 2.2, 13.27, z), Vector3(0.06, 0.04, 6.3), Kit.STEEL * 1.5, false, Vector3(0.12, 0, 0))
			k.lit(Vector3(x, 12.7, z), Vector3(14, 0.06, 0.16), WHITE, 0.9)
			k.pool(Vector3(x, 10.0, z), false, 7.0)
			if x < 230 or z < -80:
				k.car(Vector3(x - 5.0, 10.02, z), 0.0)
				k.car(Vector3(x + 3.0, 10.02, z), PI)
	Blocks.stall(k, Vector3(242, 10.0, 34.0), "RECORDS", VIOLET, 5)
	for i in 5:
		k.seat(Vector3(214.0 + i * 5.0, 10.0, 24.0), PI, 1 + i % 2)
	for n in 30:
		var f := (n + 0.5) / 30.0
		k.lit(Vector3(lerpf(204, 260, f), 14.4 - absf(sin(f * PI * 2.0)) * 0.9, 30.0), Vector3(0.16, 0.2, 0.16), [AMBER, PINK, CYAN][n % 3], 0.9)
	Blocks.stall(k, Vector3(250, 10.0, 34.0), "COFFEE", AMBER, 2)
	for i in 6:
		k.person("idle", Vector3(247.0 + i * 1.3, 10.02, 37.6 + (i % 2) * 0.8), PI + 0.3 * i)
	for x in [204.0, 232.0, 260.0]:
		k.lamp(Vector3(x, 10.0, -20.0), 1.4, 0.0, false, 5.0)
	for p: Vector3 in [Vector3(214, 0.02, -86), Vector3(246, 0.02, 40), Vector3(220, 5.02, -40), Vector3(254, 5.02, 44), Vector3(226, 10.02, -70)]:
		k.person("idle", p, k.rng.randf() * TAU)
	k.board("PARK + CHARGE", Vector3((x0 + x1) * 0.5, 12.6, z1 + 0.1), 0.0, 2.4, CYAN)
	k.board("PARK + CHARGE", Vector3(x0 - 0.1, 12.6, (z0 + z1) * 0.5), -PI / 2, 2.4, CYAN)
	for x in [-1.0, 1.0]:
		k.tube("metal", Vector3((x0 + x1) * 0.5 + x * 8.0, 10.0, z1 - 0.3), Vector3((x0 + x1) * 0.5 + x * 8.0, 12.6, z1 - 0.1), 0.1, Kit.DARK, false, 6)
		k.tube("metal", Vector3(x0 + 0.3, 10.0, (z0 + z1) * 0.5 + x * 8.0), Vector3(x0 + 0.1, 12.6, (z0 + z1) * 0.5 + x * 8.0), 0.1, Kit.DARK, false, 6)
	# Its garden side and pay booths.
	for z in range(-104, 66, 17):
		k.tree(Vector3(182.0, 0, z), 1.05)
		k.planter(180.8, 183.2, z + 5.0, z + 11.0)
		k.tree(Vector3(283.0, 0, z + 4), 0.95, Color(0.24, 0.38, 0.16))
	for z in [64.0]:
		for i in 3:
			k.box("paint", Vector3(214 + i * 8.0, 1.2, z), Vector3(1.4, 2.4, 1.8), Color(0.24, 0.34, 0.46))
			k.lit(Vector3(214 + i * 8.0, 1.6, z + 0.92), Vector3(0.9, 0.7, 0.05), WHITE, 0.6)
			k.box("paint", Vector3(217 + i * 8.0, 1.0, z), Vector3(4.6, 0.12, 0.12), Color(0.86, 0.24, 0.18), false, Vector3(0, 0, 0.5))
	for p in [[200.0, 64.0], [264.0, 64.0], [200.0, -106.0], [264.0, -106.0]]:
		k.lamp(Vector3(p[0], 0, p[1]), 1.4, 0.0 if p[1] > 0 else PI)

static func charging(k: Kit, _s) -> void:
	k.floor_(180, 292, 130, 260, Kit.SLAB, Color(0.48, 0.47, 0.49), 0.008)
	k.floor_(186, 268, 146, 246, Kit.ASPHALT, Color(0.32, 0.32, 0.35), 0.014)
	var white := Color(0.80, 0.80, 0.84)
	# Three leaf-shaped canopies on forked columns.
	for i in 3:
		var z := 160.0 + i * 36.0
		for t in 9:
			var f := (t + 0.5) / 9.0
			var y := 5.6 + 1.5 * pow(absf(f - 0.5) * 2.0, 1.7)
			var tilt := -1.0 * signf(f - 0.5) * absf(f - 0.5) * 0.42
			k.box("paint", Vector3(188 + 76.0 * f, y, z), Vector3(76.0 / 9.0 + 0.3, 0.3, 16.0), white, true, Vector3(0, 0, -tilt))
			k.box("paint", Vector3(188 + 76.0 * f, y - 0.17, z), Vector3(76.0 / 9.0 - 0.8, 0.04, 15.0), Color(0.46, 0.34, 0.24), false, Vector3(0, 0, -tilt))
			k.lit(Vector3(188 + 76.0 * f, y - 0.21, z), Vector3(5.0, 0.04, 0.5), WHITE, 0.85, Vector3(0, 0, -tilt))
			for d in [-1.0, 1.0]:
				k.lit(Vector3(188 + 76.0 * f, y, z + d * 8.02), Vector3(76.0 / 9.0 + 0.3, 0.12, 0.06), LIME, 0.9, Vector3(0, 0, -tilt))
		for x in [204.0, 226.0, 248.0]:
			k.tube("metal", Vector3(x, 0, z), Vector3(x, 3.4, z), 0.28, white, true, 10)
			for d in [-1.0, 1.0]:
				k.tube("metal", Vector3(x, 3.3, z), Vector3(x + d * 2.4, 5.8, z), 0.16, white, false, 8)
			k.pool(Vector3(x, 0, z), false, 9.0)
		for j in 8:
			var x := 194.0 + j * 9.2
			for d in [-1.0, 1.0]:
				k.box("concrete", Vector3(x, 0.1, z + d * 1.2), Vector3(3.6, 0.2, 0.7), STONE)
				k.box("paint", Vector3(x, 1.15, z + d * 1.2), Vector3(0.7, 2.1, 0.45), Color(0.14, 0.17, 0.22))
				k.lit(Vector3(x, 1.75, z + d * 1.45), Vector3(0.5, 0.55, 0.04), LIME if (j + i) % 3 else CYAN, 0.8)
				k.lit(Vector3(x, 0.35, z + d * 1.45), Vector3(0.6, 0.06, 0.04), LIME, 0.9)
				k.tube("paint", Vector3(x + 0.4, 1.3, z + d * 1.3), Vector3(x + 0.7, 0.4, z + d * 1.6), 0.03, Kit.TYRE, false, 5)
				for e in [-1.7, 1.7]:
					k.line(x + e - 0.06, x + e + 0.06, z + d * 1.8 if d > 0 else z - 7.4, z + 7.4 if d > 0 else z - 1.8, Color(0.44, 0.78, 0.34))
				if (j * 5 + i * 3 + int(d)) % 4 == 0 and absf(x - 226.0) > 6.0:
					k.car(Vector3(x, 0.02, z + d * 4.6), 0.0 if d > 0 else PI)
	# The lounge at the east end: glass front, seats, somebody behind the counter.
	k.at(279, 0, 196, -PI / 2)
	k.floor_(-20, 20, -5.6, 5.6, Kit.TILES, Color(0.62, 0.60, 0.58), 0.02)
	k.hall(-20, 20, -5.6, 5.6, 4.6, [["s", 0.0, 2.4, 3.2]], Kit.LOBBY, Color(0.60, 0.60, 0.64), Kit.PLAIN, Color(0.62, 0.52, 0.42))
	k.parapet(-20, 20, -5.6, 5.6, 4.9, white, 0.6)
	k.board("VOLTLINE", Vector3(0, 5.7, 5.7), 0.0, 1.3, LIME)
	k.box("paint", Vector3(-11, 0.55, -3.0), Vector3(9.0, 1.1, 0.8), Color(0.34, 0.24, 0.18))
	k.box("paint", Vector3(-11, 1.13, -3.0), Vector3(9.3, 0.07, 1.0), white, false)
	k.lit(Vector3(-11, 2.9, -5.15), Vector3(8.4, 1.0, 0.05), AMBER, 0.45)
	k.words("COFFEE  SODA  HOT FOOD", Vector3(-11, 2.9, -5.1), 0.0, 0.5, Color(0.2, 0.1, 0.05))
	k.person("work", Vector3(-11, 0.02, -4.1), PI)
	for i in 4:
		var x := 4.0 + i * 4.0
		k.table(Vector3(x, 0.02, -2.0), Vector2(1.2, 0.8))
		for d in [-1.0, 1.0]:
			k.box("paint", Vector3(x, 0.24, -2.0 + d * 1.0), Vector3(1.5, 0.48, 0.55), Color(0.26, 0.44, 0.40))
			k.box("paint", Vector3(x, 0.72, -2.0 + d * 1.35), Vector3(1.5, 0.6, 0.16), Color(0.26, 0.44, 0.40), false)
		k.sitter(Vector3(x - 0.3, 0.48, -3.0), PI, 0.46, 0.24)
		if i % 2:
			k.sitter(Vector3(x + 0.3, 0.48, -1.0), 0.0, 0.46, 0.24)
	for x in [-15.0, -5.0, 5.0, 15.0]:
		k.lit(Vector3(x, 4.5, 0), Vector3(4.0, 0.05, 0.4), WHITE, 0.9)
	k.light(Vector3(-8, 4.3, 0), Vector3(-8, 0, -1), 11.0, 4.0, Color(1.0, 0.86, 0.66), 74.0)
	k.light(Vector3(9, 4.3, 0), Vector3(9, 0, -1), 11.0, 4.0, Color(1.0, 0.86, 0.66), 74.0)
	k.at(0, 0, 0)
	for p in [[184.0, 136.0], [184.0, 254.0], [268.0, 136.0], [268.0, 254.0]]:
		k.lamp(Vector3(p[0], 0, p[1]), 1.2, 0.0 if p[1] < 200 else PI)
		k.planter(p[0] + 2.0, p[0] + 9.0, p[1] - 0.8, p[1] + 0.8)
	k.tube("metal", Vector3(186, 0, 250), Vector3(186, 13.0, 250), 0.3, white, true, 10)
	k.board("VOLTLINE", Vector3(186, 12.4, 250.4), 0.0, 1.7, LIME)
	k.board("CHARGE  +  COFFEE", Vector3(186, 9.9, 250.4), 0.0, 0.8, CYAN)
	k.board("VOLTLINE", Vector3(186, 12.4, 249.6), PI, 1.7, LIME)
	for i in 5:
		k.person("idle", Vector3(198.0 + i * 12.0, 0.02, 178.0 + (i % 2) * 34.0), i * 2.0)

# ------------------------------------------------------------------ cars for sale, cars in bits

static func dealership(k: Kit, _s) -> void:
	k.floor_(-206, -94, 214, 288, Kit.PAVING, Color(0.52, 0.50, 0.54), 0.008)
	k.floor_(-195, -105, 220, 280, Kit.TILES, Color(0.60, 0.58, 0.62), 0.02)
	k.hall(-195, -105, 220, 280, 8.0, [["n", -150.0, 7.0, 4.4]], Kit.PLAIN, Color(0.62, 0.60, 0.66), Kit.PLAIN, Color(0.66, 0.64, 0.68))
	# The show window: tall panes between fins, either side of the way in.
	for side: Array in [[-157.6, -194.4], [-105.6, -142.4]]:
		k.front(Vector3(side[0], 0.2, 219.94), Vector3(side[1], 0.2, 219.94), 3.6, Kit.LOBBY, Color(0.30, 0.30, 0.36))
		k.front(Vector3(side[0], 3.9, 219.94), Vector3(side[1], 3.9, 219.94), 3.6, Kit.GLASS, Color(0.24, 0.28, 0.36))
		for i in 9:
			var x: float = lerpf(side[0], side[1], i / 8.0)
			k.box("paint", Vector3(x, 3.9, 219.7), Vector3(0.22, 7.8, 0.7), Color(0.80, 0.78, 0.84), false)
	k.box("concrete", Vector3(-150, 5.0, 217.6), Vector3(18, 0.4, 5.4), Color(0.80, 0.78, 0.84), false)
	k.lit(Vector3(-150, 4.76, 217.6), Vector3(14, 0.05, 0.5), WHITE, 0.9)
	k.lit(Vector3(-150, 7.75, 219.5), Vector3(91, 0.14, 0.14), PINK, 0.95)
	k.parapet(-195, -105, 220, 280, 8.3, Color(0.70, 0.68, 0.74), 0.9)
	k.board("APEX MOTORS", Vector3(-150, 10.4, 220.2), PI, 2.4, PINK)
	for x in [-158.0, -142.0]:
		k.tube("metal", Vector3(x, 8.2, 221.0), Vector3(x, 10.4, 220.4), 0.12, Kit.DARK, false, 6)
	k.roof_gear(-190, -110, 240, 278, 8.3)
	# On the floor: turntables under rings of light.
	var stand := 0
	for x in [-182.0, -164.0, -136.0, -118.0]:
		for z in [236.0, 256.0]:
			k.drum("paint", Vector3(x, 0.02, z), 3.9, 3.9, 0.34, Color(0.13, 0.12, 0.17), true, 28, Color(0.20, 0.19, 0.25))
			k.drum("glow", Vector3(x, 0.30, z), 3.95, 3.95, 0.05, Color(NEONS[stand % 6], 0.8), false, 28)
			k.car(Vector3(x, 0.36, z), 0.6 + stand * 0.8, [4, 8, 0, 3, 8, 4, 6, 2][stand])
			for i in 20:
				var a := TAU * i / 20.0
				k.lit(Vector3(x + cos(a) * 3.0, 7.0, z + sin(a) * 3.0), Vector3(0.96, 0.08, 0.16), WHITE, 1.0, Vector3(0, -a + PI / 2, 0))
			for d in [-1.0, 1.0]:
				k.tube("metal", Vector3(x + d * 3.0, 7.0, z), Vector3(x + d * 3.0, 8.0, z), 0.03, Kit.DARK, false, 4)
			k.box("paint", Vector3(x + 3.6, 0.6, z - 3.4), Vector3(0.7, 1.1, 0.08), Color(0.10, 0.10, 0.13), false, Vector3(-0.3, 0.4, 0))
			stand += 1
	# Reception, sofas, offices along the back.
	k.box("paint", Vector3(-150, 0.55, 262), Vector3(9.0, 1.1, 1.2), Color(0.18, 0.16, 0.24))
	k.box("paint", Vector3(-150, 1.13, 262), Vector3(9.4, 0.07, 1.5), Color(0.78, 0.74, 0.70), false)
	k.lit(Vector3(-150, 0.3, 261.36), Vector3(8.6, 0.06, 0.05), PINK, 0.9)
	k.person("work", Vector3(-152, 0.02, 263.2), 0.0)
	k.person("work", Vector3(-147.6, 0.02, 263.2), 0.0)
	for x0 in [-194.6, -176.0, -138.0, -120.6]:
		var x1: float = x0 + 15.0
		for x in [x0, x1]:
			k.box("glass", Vector3(x, 1.6, 274.5), Vector3(0.1, 3.2, 10.4), Color(0.34, 0.42, 0.46))
		k.box("glass", Vector3((x0 + x1) * 0.5 + 1.2, 1.6, 269.3), Vector3(x1 - x0 - 2.4, 3.2, 0.1), Color(0.34, 0.42, 0.46))
		k.box("metal", Vector3((x0 + x1) * 0.5, 3.24, 269.3), Vector3(x1 - x0, 0.12, 0.16), Kit.DARK, false)
		k.table(Vector3((x0 + x1) * 0.5 + 1.0, 0.02, 274.6), Vector2(2.6, 1.1), 0.0, Color(0.52, 0.40, 0.30))
		k.lit(Vector3((x0 + x1) * 0.5 + 1.0, 1.16, 274.5), Vector3(0.6, 0.4, 0.04), CYAN, 0.35, Vector3(0, PI, 0))
		k.box("paint", Vector3((x0 + x1) * 0.5 + 1.0, 0.24, 276.2), Vector3(0.6, 0.48, 0.55), Kit.DARK)
		k.sitter(Vector3((x0 + x1) * 0.5 + 1.0, 0.48, 276.2), 0.0, 0.46, 0.24)
		for i in 3:
			k.box("paint", Vector3(x0 + 2.0 + i * 1.3, 1.1, 279.2), Vector3(1.2, 2.2, 0.5), Color(0.40, 0.38, 0.44))
	for x in [-172.0, -128.0]:
		for d in [-1.0, 1.0]:
			k.box("paint", Vector3(x, 0.23, 246.0 + d * 1.5), Vector3(3.0, 0.46, 0.95), Color(0.62, 0.18, 0.30))
			k.box("paint", Vector3(x, 0.68, 246.0 + d * 1.95), Vector3(3.0, 0.5, 0.2), Color(0.62, 0.18, 0.30), false)
			k.sitter(Vector3(x + d * 0.6, 0.46, 246.0 + d * 1.35), 0.0 if d > 0 else PI, 0.44, 0.32)
		k.table(Vector3(x, 0.02, 246.0), Vector2(1.6, 0.9), 0.0, Color(0.24, 0.22, 0.28))
	for p: Array in [[-158, 238, 0.6], [-156.6, 238.8, -2.0], [-142, 254, 2.2], [-141, 253, -1.0], [-176, 252, 1.2], [-124, 240, 2.8], [-168, 230, 0.4]]:
		k.person("idle", Vector3(p[0], 0.02, p[1]), p[2])
	for i in 4:
		k.light(Vector3(-183.0 + i * 22.0, 7.7, 248), Vector3(-183.0 + i * 22.0, 0, 248), 17.0, 6.0, Color(1.0, 0.92, 0.84), 72.0)
	k.words("DRIVE IT LIKE YOU LEASED IT", Vector3(-150, 5.4, 279.5), PI, 1.5, Color(1.0, 0.5, 0.68))
	k.lit(Vector3(-150, 4.3, 279.5), Vector3(34, 0.1, 0.06), PINK, 0.9)
	# The middle of the room: the car nobody can afford, a ring of seats, the parts bar, a kitchen wall.
	k.drum("paint", Vector3(-150, 0.02, 246), 6.2, 6.2, 0.22, Color(0.10, 0.09, 0.13), true, 36, Color(0.26, 0.24, 0.32))
	k.drum("glow", Vector3(-150, 0.2, 246), 6.26, 6.26, 0.05, Color(PINK, 1.0), false, 36)
	k.drum("paint", Vector3(-150, 0.24, 246), 4.4, 4.4, 0.3, Color(0.13, 0.12, 0.17), true, 32, Color(0.30, 0.28, 0.36))
	k.car(Vector3(-150, 0.56, 246), 2.5, 4, 11)
	for r in [4.6, 5.8]:
		for i in 28:
			var a := TAU * i / 28.0
			k.lit(Vector3(-150 + cos(a) * r, 6.4 + (r - 4.6) * 0.5, 246 + sin(a) * r), Vector3(r * 0.23, 0.1, 0.12), WHITE if r < 5 else PINK, 0.95, Vector3(0, -a + PI / 2, 0))
	for d in [[-190.0, -160.0], [-140.0, -110.0]]:
		k.floor_(d[0], d[1], 229.0, 263.0, Kit.SLAB, Color(0.27, 0.25, 0.31), 0.026)
		for z in [229.0, 263.0]:
			k.lit(Vector3((d[0] + d[1]) * 0.5, 0.035, z), Vector3(d[1] - d[0], 0.03, 0.12), VIOLET, 0.7)
	for i in 16:      # wheels for sale up the west wall
		var p := Vector3(-194.5, 1.5 + (i / 8) * 1.7, 228.0 + (i % 8) * 1.8)
		k.tube("paint", p, p + Vector3(0.28, 0, 0), 0.7, Kit.TYRE, false, 20)
		k.tube("metal", p + Vector3(0.1, 0, 0), p + Vector3(0.32, 0, 0), 0.46, [Kit.STEEL * 1.8, Color(0.72, 0.56, 0.24), Color(0.62, 0.62, 0.66)][i % 3], false, 10)
	k.lit(Vector3(-194.5, 5.2, 234.3), Vector3(0.1, 0.12, 15), CYAN, 0.9)
	k.words("RUBBER + RIMS", Vector3(-194.5, 5.8, 234.3), PI / 2, 1.0, Color(0.6, 0.95, 1.0))
	k.box("paint", Vector3(-107.6, 0.55, 236), Vector3(0.8, 1.1, 12), Color(0.24, 0.20, 0.26))
	k.box("paint", Vector3(-107.6, 1.13, 236), Vector3(1.1, 0.07, 12.4), Color(0.78, 0.74, 0.70), false)
	for i in 6:
		k.drum("paint", Vector3(-109.2, 0.02, 231 + i * 2.0), 0.08, 0.24, 0.76, Kit.STEEL, false, 12, Color(0.62, 0.18, 0.30))
	k.lit(Vector3(-105.5, 3.2, 236), Vector3(0.08, 1.2, 10), AMBER, 0.45)
	k.words("ESPRESSO", Vector3(-105.6, 3.2, 236), -PI / 2, 0.9, Color(0.24, 0.12, 0.05))
	k.person("work", Vector3(-106.4, 0.02, 236), PI / 2)
	for x in [-192.6, -107.4]:
		for z in [222.4, 266.0]:
			k.planter(x - 1.1, x + 1.1, z - 0.9, z + 0.9)
	for d in [-1.0, 1.0]:      # what hangs either side of the way in
		k.box("paint", Vector3(-150 + d * 11.0, 5.0, 224.0), Vector3(3.2, 4.6, 0.08), Color(0.55, 0.14, 0.26), false)
		k.words("APEX", Vector3(-150 + d * 11.0, 5.4, 223.9), PI, 1.1, Color(1, 0.9, 0.92))
		k.words("APEX", Vector3(-150 + d * 11.0, 5.4, 224.1), 0.0, 1.1, Color(1, 0.9, 0.92))
	# Stock out on the forecourt.
	for i in 9:
		if absf(-190.0 + i * 10.0 + 150.0) > 8.0:
			k.planter(-192.0 + i * 10.0, -187.0 + i * 10.0, 215.6, 216.8)
	for x in [-201.0, -99.0]:
		for i in 6:
			k.car(Vector3(x, 0.02, 224.0 + i * 10.0), PI / 2 if x < -150 else -PI / 2)
		k.lamp(Vector3(x + (4.0 if x < -150 else -4.0), 0, 217.0), 1.2, 0.0)

static func workshops(k: Kit, _s) -> void:
	k.floor_(-60, 78, 214, 288, Kit.SLAB, Color(0.44, 0.43, 0.45), 0.008)
	var names := ["TURBO CLINIC", "SIDEWAYS GARAGE", "PAINT + WRAP"]
	var tins := [Color(0.40, 0.46, 0.58), Color(0.56, 0.34, 0.38), Color(0.36, 0.50, 0.48)]
	for i in 3:
		var x0 := -56.0 + i * 43.0
		var x1 := x0 + 38.0
		var mid := x0 + 19.0
		var neon: Color = NEONS[i]
		k.floor_(x0, x1, 228, 276, Kit.SLAB, [Color(0.42, 0.44, 0.48), Color(0.40, 0.38, 0.38), Color(0.60, 0.60, 0.62)][i], 0.02)
		k.hall(x0, x1, 228, 276, 6.6, [["n", mid, 8.0, 4.6]], Kit.SHED, tins[i], Kit.PLAIN, [Color(0.52, 0.55, 0.60), Color(0.50, 0.42, 0.40), Color(0.74, 0.74, 0.76)][i])
		k.board(names[i], Vector3(mid, 5.7, 227.7), PI, 1.3, neon)
		for d in [-1.0, 1.0]:
			k.lit(Vector3(mid + d * 8.2, 2.3, 227.7), Vector3(0.14, 4.5, 0.1), neon, 0.95)
			k.front(Vector3(mid + (d * 9.0 if d < 0 else 18.4), 1.0, 227.96), Vector3(mid + (-18.4 if d < 0 else 9.0), 1.0, 227.96), 3.4, Kit.FLATS, tins[i])
		k.lit(Vector3(mid, 4.7, 227.7), Vector3(16.5, 0.12, 0.1), neon, 0.95)
		k.pool(Vector3(mid, 0, 225.0), true, 9.0)
		for z in [236.0, 248.0, 260.0, 270.0]:
			k.box("metal", Vector3(mid, 6.3, z), Vector3(37.0, 0.4, 0.26), Kit.STEEL, false)
			for x in [x0 + 8.0, x0 + 19.0, x0 + 30.0]:
				k.box("metal", Vector3(x, 5.9, z), Vector3(4.0, 0.1, 0.5), Kit.DARK, false)
				k.lit(Vector3(x, 5.84, z), Vector3(3.8, 0.05, 0.3), Color(0.92, 0.96, 1.0), 1.0)
		for x in [x0 + 10.0, x0 + 28.0]:
			k.light(Vector3(x, 6.0, 252), Vector3(x, 0, 252), 15.0, 5.5, Color(0.96, 0.96, 1.0), 72.0)
		# Bays down each side with the aisle clear between; benches and stores on the back wall.
		for side in [-1.0, 1.0]:
			for j in 2:
				var at_ := Vector3(mid + side * 12.0, 0.02, 240.0 + j * 14.0)
				for e in [[-3.6, 0.0, 0.1, 10.0], [3.6, 0.0, 0.1, 10.0]]:
					k.line(at_.x + e[0] - e[2], at_.x + e[0] + e[2], at_.z - 5.0, at_.z + 5.0, Kit.YELLOW, 0.034)
				if i == 2 and side > 0:
					# The spray booth: glass, filters, one car half masked.
					if j == 0:
						for d in [-1.0, 1.0]:
							k.box("glass", at_ + Vector3(d * 3.7, 1.7, 7.0), Vector3(0.1, 3.4, 24.0), Color(0.46, 0.56, 0.60))
						k.box("paint", at_ + Vector3(0, 3.5, 7.0), Vector3(7.6, 0.16, 24.2), Color(0.80, 0.80, 0.82))
						for n in 5:
							k.lit(at_ + Vector3(0, 3.38, -2.0 + n * 4.6), Vector3(6.0, 0.05, 1.2), WHITE, 0.9)
						k.car(at_ + Vector3(0, 0, 7.0), 0.0, 8)
						k.person("work", at_ + Vector3(-2.6, 0, 7.4), -PI / 2)
					continue
				var up := 1.55 if (i + j) % 2 == 0 else 0.0
				for d in [-1.7, 1.7]:
					k.box("metal", at_ + Vector3(d, 1.8, 0), Vector3(0.34, 3.6, 0.5), [Color(0.20, 0.34, 0.58), Color(0.68, 0.16, 0.12), Color(0.70, 0.52, 0.14)][i])
				k.box("metal", at_ + Vector3(0, 3.6, 0), Vector3(3.7, 0.2, 0.4), Kit.STEEL, false)
				for z in [-1.0, 1.0]:
					k.box("metal", at_ + Vector3(0, up + 0.1, z), Vector3(3.3, 0.14, 0.22), Kit.STEEL, false)
				k.car(at_ + Vector3(0, up + 0.18, 0), 0.0 if j else PI, (i * 3 + j + int(side)) % 10)
				k.person("work", at_ + Vector3(-side * 2.6, 0, 1.4), side * -PI / 2)
				k.box("paint", at_ + Vector3(-side * 3.0, 0.45, -3.4), Vector3(0.9, 0.9, 0.6), Color(0.72, 0.13, 0.12))
				for n in 3:
					k.box("metal", at_ + Vector3(-side * 3.0, 0.24 + n * 0.26, -3.08), Vector3(0.8, 0.03, 0.03), Kit.STEEL * 1.4, false)
		for n in 5:
			var x := x0 + 4.0 + n * 7.4
			if n == 2:
				Blocks.engine(k, Vector3(x, 0.02, 272.0))
				continue
			k.workbench(Vector3(x, 0.02, 274.4), PI)
			k.box("paint", Vector3(x, 2.4, 275.5), Vector3(3.4, 1.8, 0.06), [Color(0.30, 0.42, 0.56), Color(0.42, 0.24, 0.20), Color(0.24, 0.26, 0.30)][i], false)
			for t in 9:      # spanners on their pegs
				k.box("metal", Vector3(x - 1.4 + t * 0.35, 2.4 + 0.1 * (t % 3), 275.44), Vector3(0.06, 0.4 + 0.08 * (t % 4), 0.03), Kit.STEEL * 1.7, false)
		for n in 5:
			k.tyres(Vector3(x0 + 1.2, 0.02, 262.0 + n * 1.2), 5 - n % 2)
			if i != 2:
				k.tube("metal", Vector3(x1 - 1.0, 0.5 + n * 0.72, 262), Vector3(x1 - 1.0, 0.5 + n * 0.72, 270), 0.24, Kit.TYRE, false, 10)
		if i == 2:
			for n in 12:
				k.drum("paint", Vector3(x0 + 0.9, 0.02 + (n / 6) * 0.5, 231.0 + (n % 6) * 0.7), 0.22, 0.22, 0.46, NEONS[n % 6] * 0.75, false, 10)
		k.spray(Graffiti.piece(40 + i), Vector3(x0 + 0.42, 3.4, 236.0), Vector3.RIGHT, Vector2(9.0, 3.0))
		k.board(["DYNO DAY  SAT", "NO GRIP  NO GLORY", "FULL COLOUR CHANGE"][i], Vector3(mid, 4.6, 275.4), PI, 0.9, neon)
	# Between the units: tyre walls, a van, people talking about cars.
	for x in [-15.6, 27.4]:
		for z in range(232, 274, 5):
			k.tyres(Vector3(x, 0, z), 3 + z % 3)
	k.car(Vector3(-37, 0.02, 219.0) + Vector3(13, 0, 0), PI / 2, 9)
	k.car(Vector3(62, 0.02, 219.5), -PI / 2 + 0.1, 4)
	for p: Array in [[-28.0, 220.6, 0.5], [-26.6, 221.2, -2.2], [20.0, 221.0, 1.0], [21.4, 220.4, -1.6], [71.0, 222.0, 2.0]]:
		k.person("idle", Vector3(p[0], 0.02, p[1]), p[2])
	for x in [-58.0, -16.0, 27.0, 74.0]:
		k.lamp(Vector3(x, 0, 217.0), 1.2, 0.0)

# ------------------------------------------------------------------ AFTERBURN

static func club(k: Kit, s) -> void:
	# 84 x 148 m: the hangar floor in the middle, the balcony over the north end with the cloakrooms
	# under it, the Cooldown lounge at the south end.
	k.floor_(-428, -330, 30, 196, Kit.PAVING, Color(0.42, 0.39, 0.45), 0.008)
	k.floor_(-424, -340, 40, 188, Kit.TILES, Color(0.18, 0.16, 0.24), 0.02)
	k.hall(-424, -340, 40, 188, 11.0, [["e", 114.0, 6.0, 4.0]], Kit.PLAIN_BRICK, Color(0.50, 0.32, 0.38), Kit.PLAIN, Color(0.26, 0.20, 0.34))
	k.parapet(-424, -340, 40, 188, 11.3, Color(0.34, 0.26, 0.36), 1.0)
	k.roof_gear(-420, -385, 50, 100, 11.3)
	k.roof_gear(-380, -345, 120, 180, 11.3)
	# The front on the street: ribs, a canopy, the name in letters two metres high.
	for z in range(44, 188, 8):
		if absf(z - 114) > 8:
			k.box("concrete", Vector3(-339.6, 5.6, z), Vector3(0.9, 11.6, 0.9), Color(0.36, 0.26, 0.34), false)
			k.lit(Vector3(-339.12, 5.6, z), Vector3(0.05, 9.6, 0.2), PINK if (z / 8) % 2 else VIOLET, 0.7)
			if (z / 8) % 2:
				k.spray("poster_%d" % (z % 6), Vector3(-340, 2.6, z + 4), Vector3.RIGHT, Vector2(2.2, 3.2))
	k.box("metal", Vector3(-336.6, 4.6, 114), Vector3(7.0, 0.4, 16), Color(0.18, 0.16, 0.24), false)
	k.lit(Vector3(-333.06, 4.6, 114), Vector3(0.08, 0.3, 16), PINK, 1.0)
	for i in 7:
		k.lit(Vector3(-336.6, 4.38, 108 + i * 2), Vector3(5.6, 0.04, 0.2), AMBER, 0.9)
	k.board("AFTERBURN", Vector3(-339.0, 8.2, 114), PI / 2, 3.6, PINK)
	for z in [106.6, 121.4]:
		k.tube("metal", Vector3(-333.4, 0, z), Vector3(-333.4, 4.5, z), 0.12, Kit.DARK, true, 8)
	for i in 7:      # the queue, along its rope
		k.person("idle", Vector3(-337.6, 0.02, 124.0 + i * 1.3), 0.2 * (i % 3))
		k.tube("metal", Vector3(-336.6, 0, 123.4 + i * 1.5), Vector3(-336.6, 0.95, 123.4 + i * 1.5), 0.03, Color(0.75, 0.62, 0.32), false, 6)
	k.box("paint", Vector3(-336.6, 0.85, 128.4), Vector3(0.05, 0.06, 10.0), Color(0.55, 0.08, 0.16), false)
	for z in [111.0, 117.0]:
		k.person("idle", Vector3(-338.0, 0.02, z - signf(z - 114) * -3.6), -PI / 2)

	# Overhead: trusses, a hanging jet turbine, rows of battens.
	var steel := Color(0.30, 0.31, 0.38)
	for z in range(66, 150, 12):
		for d in [-0.5, 0.5]:
			k.tube("metal", Vector3(-422, 9.8 + d * 0.8, z), Vector3(-342, 9.8 + d * 0.8, z), 0.07, steel, false, 5)
		for i in 26:
			k.tube("metal", Vector3(-422 + i * 3.1, 9.4, z), Vector3(-420.45 + i * 3.1, 10.2, z), 0.04, steel, false, 4)
			if i % 4 == 1:
				k.drum("metal", Vector3(-422 + i * 3.1, 8.7, z), 0.22, 0.16, 0.6, Kit.DARK, false, 8)
				k.drum("glow", Vector3(-422 + i * 3.1, 8.66, z), 0.2, 0.2, 0.05, Color(NEONS[(i / 4 + z) % 6], 1.0), false, 8)
	for i in 5:
		var x := -412.0 + i * 15.0
		k.lit(Vector3(x, 10.7, 107), Vector3(0.24, 0.12, 80), [PINK, VIOLET, CYAN][i % 3], 0.8)
	k.tube("metal", Vector3(-392, 7.6, 107), Vector3(-374, 7.6, 107), 1.7, Color(0.46, 0.47, 0.54), false, 24)
	k.tube("metal", Vector3(-374, 7.6, 107), Vector3(-371.4, 7.6, 107), 1.25, Color(0.34, 0.30, 0.32), false, 24)
	k.tube("glow", Vector3(-371.4, 7.6, 107), Vector3(-371.2, 7.6, 107), 1.1, Color(1.0, 0.36, 0.12, 1.0), false, 24)
	for i in 14:
		var a := TAU * i / 14.0
		k.box("metal", Vector3(-392.1, 7.6 + sin(a) * 0.85, 107 + cos(a) * 0.85), Vector3(0.1, 0.34, 1.5), Kit.STEEL * 1.3, false, Vector3(-a, 0, 0))
	for x in [-389.0, -377.0]:
		k.tube("metal", Vector3(x, 9.2, 107), Vector3(x, 11.0, 107), 0.06, Kit.DARK, false, 5)

	# The stage, west wall: risers, a bank of screens, stacks, the desk.
	k.box("paint", Vector3(-411, 0.7, 114), Vector3(18, 1.4, 68), Color(0.13, 0.12, 0.17))
	k.lit(Vector3(-401.96, 1.3, 114), Vector3(0.08, 0.1, 68), CYAN, 1.0)
	k.lit(Vector3(-401.96, 0.12, 114), Vector3(0.08, 0.1, 68), PINK, 1.0)
	s.root = k.root
	s.flight("Stage steps", Vector3(-397, 0, 85), Vector3(-402, 1.4, 85), 3.0, D.iron(s))
	for i in 9:
		for j in 4:
			var hue: Color = [PINK, VIOLET, CYAN, AMBER][(i * 3 + j * 5) % 4]
			k.box("paint", Vector3(-423.2, 2.9 + j * 1.9, 98 + i * 4.0), Vector3(0.24, 1.8, 3.9), Color(0.06, 0.05, 0.09), false)
			k.lit(Vector3(-423.05, 2.9 + j * 1.9, 98 + i * 4.0), Vector3(0.06, 1.6, 3.6), hue, 0.22 + 0.4 * float((i * 7 + j * 3) % 5) / 4.0)
	for z in [84.0, 90.5, 137.5, 144.0]:
		for lv in 4:
			k.box("paint", Vector3(-418, 2.2 + lv * 1.62, z), Vector3(2.2, 1.56, 3.0), Color(0.07, 0.065, 0.09), lv == 0)
			for d in [-0.7, 0.7]:
				k.tube("paint", Vector3(-416.9, 2.2 + lv * 1.62, z + d), Vector3(-416.82, 2.2 + lv * 1.62, z + d), 0.55, Color(0.20, 0.19, 0.23), false, 16)
				k.tube("metal", Vector3(-416.82, 2.2 + lv * 1.62, z + d), Vector3(-416.7, 2.2 + lv * 1.62, z + d), 0.2, Kit.STEEL, false, 10)
		k._solid_box(Vector3(-418, 4.6, z), Vector3(2.2, 6.4, 3.0))
	k.box("paint", Vector3(-409, 1.95, 114), Vector3(1.6, 1.1, 8.0), Color(0.10, 0.09, 0.14))
	k.lit(Vector3(-408.16, 1.95, 114), Vector3(0.06, 0.8, 7.6), PINK, 0.8)
	for d in [-2.4, -0.8, 0.8, 2.4]:
		k.drum("metal", Vector3(-409, 2.5, 114 + d), 0.42, 0.42, 0.06, Kit.STEEL, false, 16)
		k.lit(Vector3(-409.1, 2.58, 114 + d), Vector3(0.05, 0.03, 0.5), CYAN, 0.9)
	k.person("dance", Vector3(-410.6, 1.42, 113.0), -PI / 2)
	k.person("work", Vector3(-410.6, 1.42, 115.4), -PI / 2)
	for z in [96.0, 104.0, 124.0, 132.0]:
		k.drum("paint", Vector3(-405.0, 1.4, z), 1.3, 1.2, 0.5, Color(0.12, 0.11, 0.16), true, 16)
		k.drum("glow", Vector3(-405.0, 1.86, z), 1.32, 1.32, 0.05, Color(VIOLET, 1.0), false, 16)
		k.person("dance", Vector3(-405.0, 1.92, z), -PI / 2)

	# The dance floor: lit squares in a steel rim, sunk in a carpet of dark tile.
	var squares := 0
	for i in 8:
		for j in 11:
			var x := -395.0 + i * 3.6
			var z := 94.6 + j * 3.6
			var hue: Color = NEONS[(i * 2 + j * 3) % 6]
			k.box("paint", Vector3(x, 0.035, z), Vector3(3.5, 0.03, 3.5), Color(0.08, 0.07, 0.12), false)
			k.lit(Vector3(x, 0.052, z), Vector3(3.2, 0.012, 3.2), hue, [0.05, 0.22, 0.10, 0.34][(i + j * 2) % 4])
			squares += 1
	for e: Array in [[-397.0, 112.6, 0.2, 40.0], [-367.8, 112.6, 0.2, 40.0], [-382.4, 92.6, 29.4, 0.2], [-382.4, 132.6, 29.4, 0.2]]:
		k.lit(Vector3(e[0], 0.06, e[1]), Vector3(e[2], 0.05, e[3]), WHITE, 0.7)
	for i in 46:
		var a := k.rng.randf() * TAU
		var r := sqrt(k.rng.randf())
		k.person("dance", Vector3(-383.5 + cos(a) * r * 12.5, 0.06, 112.6 + sin(a) * r * 17.0), k.rng.randf() * TAU if i % 3 else PI / 2)

	# Bars and booths from the same hands as Club Undertow, in this place's colours.
	var c: Dictionary = Club.skins(s)
	s.root = k.cars_root
	Club.bar(s, k.kit, k.crowd, k.rng, Club.frame(-345.4, 0.02, 96.0 + 48.0, -PI / 2), 26.0, c, c.pink, 7)
	Club.bar(s, k.kit, k.crowd, k.rng, Club.frame(-382.0, 0.02, 185.2, PI), 30.0, c, c.amber, 8)
	k.board("OCTANE BAR", Vector3(-341.0, 5.4, 144), -PI / 2, 1.2, PINK)
	k.board("COOLDOWN", Vector3(-382.0, 5.4, 187.3), PI, 1.4, AMBER)
	for i in 5:
		Club.booth(s, k.kit, k.crowd, k.rng, Club.frame(-359.5 - (i % 2) * 0.0, 0.02, 126.0 + i * 0.0 if i < 1 else 126.0 + i * 5.4, PI / 2), 4.4, 3.2, c.velvet if i % 2 else c.teal, c, 2 + i % 3)
	for i in 5:
		Club.booth(s, k.kit, k.crowd, k.rng, Club.frame(-416.0 + i * 6.4, 0.02, 159.6, 0.0), 5.2, 3.2, c.teal if i % 2 else c.velvet, c, 1 + (i * 2) % 4)
	# Slatted screens part the lounge from the floor; two ways through.
	for run: Array in [[-423.0, -390.0], [-382.0, -352.0]]:
		Club.slats(s, Vector3(run[0], 0.02, 155.6), Vector3(run[1], 0.02, 155.6), 3.6, c.gold, c.pink)
	for x in [-408.0, -396.0, -384.0, -372.0, -360.0]:
		k.lit(Vector3(x, 7.4, 172), Vector3(5.0, 0.1, 0.1), AMBER, 0.8)
		k.tube("metal", Vector3(x, 7.4, 172), Vector3(x, 11, 172), 0.03, Kit.DARK, false, 4)
		k.table(Vector3(x, 0.02, 171), Vector2(1.0, 1.0), 0.0, Color(0.24, 0.18, 0.22))
		for d in [-1.0, 1.0]:
			k.drum("paint", Vector3(x + d * 1.1, 0.02, 171), 0.36, 0.42, 0.46, Color(0.50, 0.14, 0.28), true, 14)
			if (int(x) / 12 + int(d)) % 3:
				k.sitter(Vector3(x + d * 1.1, 0.48, 171), d * PI / 2, 0.46, 0.3)
	k.floor_(-420, -346, 164, 180, Kit.TILES, Color(0.30, 0.18, 0.22), 0.026)
	for i in 6:
		k.person("idle", Vector3(-400.0 + i * 7.6, 0.03, 166.4 + (i % 2) * 9.0), i * 1.4)

	# The balcony, over the cloakroom and the rest rooms.
	k.box("concrete", Vector3(-382.3, 4.8, 51.3), Vector3(83.4, 0.4, 21.4), Color(0.30, 0.26, 0.38))
	k.floor_(-424, -340.6, 40.6, 62, Kit.TILES, Color(0.34, 0.20, 0.28), 5.012)
	s.root = k.root
	s.flight("Balcony stairs", Vector3(-352, 0, 86), Vector3(-352, 5.0, 62), 4.0, D.iron(s))
	for d in [-2.1, 2.1]:
		k.tube("metal", Vector3(-352 + d, 1.0, 86), Vector3(-352 + d, 6.0, 62), 0.05, Color(0.78, 0.62, 0.34), false, 6)
		for i in 9:
			var p := Vector3(-352 + d, 0, 86).lerp(Vector3(-352 + d, 5.0, 62), i / 8.0)
			k.tube("metal", p, p + Vector3.UP, 0.03, Color(0.78, 0.62, 0.34), false, 5)
	for run: Array in [[-423.4, -354.4], [-349.6, -341.0]]:
		var mid: float = (run[0] + run[1]) * 0.5
		k.box("glass", Vector3(mid, 5.55, 61.8), Vector3(run[1] - run[0], 1.0, 0.06), Color(0.36, 0.44, 0.52))
		k.box("metal", Vector3(mid, 6.08, 61.8), Vector3(run[1] - run[0], 0.07, 0.12), Color(0.78, 0.62, 0.34), false)
		k.lit(Vector3(mid, 4.8, 62.06), Vector3(run[1] - run[0], 0.16, 0.06), PINK, 0.9)
	s.root = k.cars_root
	for i in 8:
		Club.booth(s, k.kit, k.crowd, k.rng, Club.frame(-418.0 + i * 7.6, 5.02, 44.6, 0.0), 5.6, 3.4, c.velvet if i % 2 else c.teal, c, [3, 1, 4, 2, 0, 3, 2, 4][i])
		k.lit(Vector3(-418.0 + i * 7.6, 8.6, 45.0), Vector3(1.6, 0.1, 1.6), [AMBER, PINK][i % 2], 0.8)
		k.tube("metal", Vector3(-418.0 + i * 7.6, 8.6, 45.0), Vector3(-418.0 + i * 7.6, 11, 45.0), 0.03, Kit.DARK, false, 4)
	# Along the rail: a ledge with stools, low tables and planters between it and the booths.
	k.box("paint", Vector3(-388.9, 6.02, 61.2), Vector3(68.0, 0.07, 0.6), Color(0.20, 0.14, 0.18), false)
	for i in 22:
		var x := -421.0 + i * 3.05
		k.drum("paint", Vector3(x, 5.02, 60.2), 0.08, 0.24, 0.74, Kit.STEEL, false, 12, Color(0.52, 0.14, 0.28))
		if i % 4 == 1:
			k.person("idle", Vector3(x + 1.5, 5.03, 60.3), PI)
	for i in 8:
		var x := -416.0 + i * 7.9
		if i % 3 == 2:
			for d in [-1.2, 0.0, 1.2]:
				k.drum("concrete", Vector3(x + d, 5.02, 54.0), 0.36, 0.46, 0.8, Color(0.30, 0.24, 0.34), true, 12)
				k._clump(Vector3(x + d, 6.3, 54.0), 0.6, Color(0.16, 0.32, 0.18))
			continue
		k.drum("paint", Vector3(x, 5.02, 54.0), 0.8, 0.7, 0.42, Color(0.13, 0.11, 0.16), true, 18, Color(0.40, 0.30, 0.30))
		k.drum("glow", Vector3(x, 5.44, 54.0), 0.12, 0.12, 0.16, Color(AMBER, 0.9), false, 8)
		for a in [0.3, 2.4, 4.5]:
			var way := Vector3(cos(a + i), 0, sin(a + i))
			k.drum("paint", Vector3(x, 5.02, 54.0) + way * 1.6, 0.46, 0.5, 0.46, Color(0.50, 0.14, 0.28) if i % 2 else Color(0.12, 0.34, 0.38), true, 14)
			if (i + int(a)) % 3:
				k.sitter(Vector3(x, 5.48, 54.0) + way * 1.6, atan2(way.x, way.z), 0.46, 0.3)
	k.light(Vector3(-400, 9.0, 52), Vector3(-400, 5, 50), 14.0, 4.0, Color(1.0, 0.62, 0.5), 72.0)
	k.light(Vector3(-372, 9.0, 52), Vector3(-372, 5, 50), 14.0, 4.0, Color(1.0, 0.62, 0.5), 72.0)
	# Under it: a wall with three openings, the coat check and stalls behind.
	for run: Array in [[-423.6, -412.0], [-407.0, -392.0], [-387.0, -371.0], [-366.0, -341.0]]:
		var mid: float = (run[0] + run[1]) * 0.5
		k.box("concrete", Vector3(mid, 2.3, 61.0), Vector3(run[1] - run[0], 4.6, 0.3), Color(0.32, 0.24, 0.38))
		k.lit(Vector3(mid, 3.4, 61.18), Vector3(run[1] - run[0] - 0.4, 0.07, 0.05), CYAN, 0.8)
	for w: Array in [["COATS", -409.5], ["LADIES", -389.5], ["GENTS", -368.5]]:
		k.board(w[0], Vector3(w[1], 3.9, 61.25), 0.0, 0.55, CYAN)
	for x in [-399.5, -379.0]:
		k.box("concrete", Vector3(x, 2.3, 51.0), Vector3(0.3, 4.6, 20.0), Color(0.40, 0.36, 0.46))
	k.box("paint", Vector3(-411.0, 0.55, 54.0), Vector3(12.0, 1.1, 0.7), Color(0.34, 0.22, 0.20))
	for i in 14:
		k.box("paint", Vector3(-417.0 + i * 0.9, 1.5, 46.0), Vector3(0.3, 1.2, 0.6), [Color(0.2, 0.2, 0.26), Color(0.5, 0.2, 0.2), Color(0.5, 0.44, 0.3), Color(0.2, 0.32, 0.4)][i % 4], false)
	k.tube("metal", Vector3(-418, 2.2, 46), Vector3(-404, 2.2, 46), 0.04, Kit.STEEL, false, 6)
	k.person("work", Vector3(-411, 0.03, 52.8), PI)
	for room: Array in [[-398.0, 6, Color(0.62, 0.40, 0.50)], [-377.4, 7, Color(0.34, 0.48, 0.58)]]:
		for i in int(room[1]):
			var x: float = room[0] + i * 2.6
			k.box("paint", Vector3(x, 1.2, 43.0), Vector3(0.1, 2.0, 2.6), room[2])
			if i < int(room[1]) - 1:
				k.box("paint", Vector3(x + 1.7, 1.2, 44.4), Vector3(1.5, 1.9, 0.08), room[2] * 1.15, false)
				k.box("paint", Vector3(x + 1.3, 0.3, 41.6), Vector3(0.5, 0.5, 0.7), Color(0.86, 0.86, 0.86), false)
			if i < 5:
				k.box("paint", Vector3(x + 1.2, 0.88, 59.9), Vector3(1.6, 0.12, 0.6), Color(0.82, 0.80, 0.80), false)
				k.box("glass", Vector3(x + 1.2, 1.9, 60.8), Vector3(1.5, 1.2, 0.05), Color(0.60, 0.66, 0.70), false)
		k.lit(Vector3(room[0] + 7.0, 4.5, 51), Vector3(10.0, 0.05, 0.4), WHITE, 0.9)
		k.light(Vector3(room[0] + 7.0, 4.3, 51), Vector3(room[0] + 7.0, 0, 51), 10.0, 3.5, Color(1.0, 0.92, 0.86), 74.0)
	k.lit(Vector3(-411, 4.5, 51), Vector3(8.0, 0.05, 0.4), AMBER, 0.9)
	k.floor_(-398.5, -341, 41, 60.8, Kit.TILES, Color(0.58, 0.56, 0.58), 0.026)
	# Carpets, lit columns, tables to stand at, and the pit bar in the open north half.
	k.floor_(-400, -357, 64, 90, Kit.TILES, Color(0.34, 0.14, 0.24), 0.026)
	k.floor_(-366, -346, 94, 152, Kit.TILES, Color(0.16, 0.22, 0.34), 0.026)
	for x in [-400.0, -384.0, -368.0]:
		for z in [64.6, 90.6, 135.6, 153.6]:
			k.box("concrete", Vector3(x, 5.5, z), Vector3(1.1, 11, 1.1), Color(0.24, 0.20, 0.30))
			for d in [-1.0, 1.0]:
				k.lit(Vector3(x + d * 0.57, 3.4, z), Vector3(0.05, 6.0, 0.16), VIOLET if z < 100 else PINK, 0.9)
				k.lit(Vector3(x, 3.4, z + d * 0.57), Vector3(0.16, 6.0, 0.05), CYAN if z < 100 else AMBER, 0.9)
	var pit := Vector3(-378, 0.02, 77)
	for i in 20:
		var a := TAU * i / 20.0
		if i % 10 == 5:
			continue
		var way := Vector3(cos(a), 0, sin(a))
		k.box("paint", pit + way * 5.0 + Vector3.UP * 0.55, Vector3(1.62, 1.1, 0.6), Color(0.14, 0.11, 0.19), true, Vector3(0, -a + PI / 2, 0))
		k.box("paint", pit + way * 5.05 + Vector3.UP * 1.13, Vector3(1.75, 0.07, 0.95), Color(0.66, 0.58, 0.62), false, Vector3(0, -a + PI / 2, 0))
		k.lit(pit + way * 5.33 + Vector3.UP * 0.3, Vector3(1.6, 0.07, 0.05), PINK, 1.0, Vector3(0, -a + PI / 2, 0))
		k.lit(pit + way * 4.6 + Vector3.UP * 4.0, Vector3(1.5, 0.14, 0.14), [PINK, CYAN][i % 2], 1.0, Vector3(0, -a + PI / 2, 0))
		if i % 2:
			k.drum("paint", pit + way * 6.2, 0.07, 0.26, 0.78, Kit.STEEL, false, 12, Color(0.55, 0.12, 0.30))
		elif i % 4 == 0:
			k.person("talk", pit + way * 6.2, atan2(way.x, way.z))
	k.drum("paint", pit, 1.5, 1.2, 2.6, Color(0.20, 0.14, 0.24), true, 16)
	for lv in 3:
		k.drum("glow", pit + Vector3.UP * (1.1 + lv * 0.6), 1.56, 1.56, 0.04, Color(AMBER, 0.9), false, 16)
		for i in 16:
			var a := TAU * i / 16.0
			k.drum("paint", pit + Vector3(cos(a) * 1.62, 1.14 + lv * 0.6, sin(a) * 1.62), 0.06, 0.03, 0.34, NEONS[(i + lv) % 6] * 0.6, false, 6)
	for a in [0.6, 3.6]:
		k.person("work", pit + Vector3(cos(a), 0, sin(a)) * 3.2, atan2(-cos(a), -sin(a)))
	for p: Vector3 in [Vector3(-396, 0.02, 70), Vector3(-394, 0.02, 84), Vector3(-362, 0.02, 70), Vector3(-363, 0.02, 84), Vector3(-361, 0.02, 98), Vector3(-361, 0.02, 106), Vector3(-346, 0.02, 98), Vector3(-346, 0.02, 104)]:
		k.drum("metal", p, 0.06, 0.06, 1.08, Kit.STEEL, true, 8)
		k.drum("paint", p + Vector3.UP * 1.06, 0.5, 0.5, 0.06, Color(0.12, 0.10, 0.16), false, 18)
		k.drum("glow", p + Vector3.UP * 1.12, 0.14, 0.14, 0.16, Color(AMBER, 0.9), false, 8)
		for n in 2 + int(absf(p.x)) % 2:
			var a := n * 2.1 + p.z
			k.person("talk" if n else "idle", p + Vector3(cos(a), 0, sin(a)) * 0.95, atan2(cos(a), sin(a)))
	# Something to walk round by the door: a race car nose-up in its own flames.
	k.drum("paint", Vector3(-354.0, 0.02, 114), 3.4, 3.4, 0.5, Color(0.12, 0.11, 0.16), true, 24)
	k.drum("glow", Vector3(-354.0, 0.46, 114), 3.45, 3.45, 0.06, Color(AMBER, 1.0), false, 24)
	k.car(Vector3(-354.0, 0.53, 114), PI / 2, 8)
	for p: Array in [[-347.6, 118.0, 2.0], [-348.6, 119.2, -1.0], [-358.8, 108.8, 1.0], [-350.0, 134.0, 2.6]]:
		k.person("idle", Vector3(p[0], 0.03, p[1]), p[2])
	s.root = k.root

# ------------------------------------------------------------------ the meet, and under the expressway

static func meet(k: Kit, _s) -> void:
	k.floor_(-300, -60, -350, -292, Kit.ASPHALT, Color(0.29, 0.28, 0.31), 0.012)
	var i := 0
	for z in [-341.0, -302.0]:
		for x in range(-290, -66, 14):
			i += 1
			if (i * 7) % 5 == 0 or (z > -310 and absf(x + 120) < 12) or (z > -310 and absf(x + 250) < 12):
				continue
			var yaw := (PI if z > -320 else 0.0) + 0.35 * sin(i * 2.3)
			k.car(Vector3(x, 0.02, z), yaw, i * 3)
			var hue: Color = NEONS[i % 6]
			var turn := Vector3(0, yaw, 0)
			k.lit(Vector3(x, 0.05, z), Vector3(2.5, 0.02, 4.8), hue, 0.45, turn)
			k.pool(Vector3(x, 0, z), i % 2 == 0, 5.0)
			if i % 3 == 0:      # bonnet up, somebody looking in
				k.box("paint", Vector3(x, 1.35, z) + Basis(Vector3.UP, yaw) * Vector3(0, 0, 1.4), Vector3(1.4, 0.05, 1.1), Color(0.3, 0.1, 0.14), false, Vector3(-0.9, yaw, 0))
			for n in 1 + i % 3:
				var a := i * 1.7 + n * 1.2
				var off := Vector3(cos(a), 0, sin(a)) * 3.3
				k.person("idle", Vector3(x, 0.02, z) + off, atan2(off.x, off.z))
	# A stage of speakers, trucks selling food, fires in drums, strings of lamps between the pillars.
	for x in [-262.0, -98.0]:
		k.box("paint", Vector3(x, 0.4, -347), Vector3(9.0, 0.8, 4.0), Color(0.14, 0.13, 0.18))
		for d in [-3.4, 3.4]:
			for lv in 3:
				k.box("paint", Vector3(x + d, 1.5 + lv * 1.4, -347.6), Vector3(1.9, 1.34, 1.6), Color(0.07, 0.07, 0.09), lv == 0)
				k.tube("paint", Vector3(x + d, 1.5 + lv * 1.4, -346.8), Vector3(x + d, 1.5 + lv * 1.4, -346.72), 0.5, Color(0.22, 0.20, 0.25), false, 16)
		k.box("paint", Vector3(x, 1.3, -346.6), Vector3(3.0, 1.0, 0.8), Color(0.10, 0.09, 0.14))
		k.lit(Vector3(x, 1.3, -346.17), Vector3(2.8, 0.7, 0.05), VIOLET, 0.8)
		k.person("dance", Vector3(x, 0.82, -347.6), PI)
		for n in 9:
			k.person("dance", Vector3(x - 5.0 + (n % 5) * 2.4, 0.02, -341.6 + (n / 5) * 2.2 + 0.5 * (n % 2)), 0.2 * (n % 3 - 1))
	for t: Array in [[-206.0, "BURNOUT BBQ", AMBER], [-172.0, "TORQUE TACOS", LIME], [-138.0, "MIDNIGHT SODA", CYAN]]:
		k.at(t[0], 0, -347.0, 0.0)
		k.box("paint", Vector3(0, 1.75, 0), Vector3(7.0, 2.5, 2.6), t[2].lerp(Color(0.6, 0.55, 0.5), 0.55))
		k.box("paint", Vector3(4.2, 1.35, 0), Vector3(1.5, 1.7, 2.4), Color(0.72, 0.70, 0.68))
		k.box("glass", Vector3(4.6, 1.75, 0), Vector3(0.8, 0.8, 2.44), Color(0.2, 0.26, 0.3), false)
		for x in [-2.2, 3.8]:
			for z in [-1.1, 1.1]:
				k.tube("paint", Vector3(x, 0.45, z - 0.14), Vector3(x, 0.45, z + 0.14), 0.45, Kit.TYRE, false, 14)
		k.lit(Vector3(-0.4, 2.0, 1.31), Vector3(4.4, 1.1, 0.04), WHITE, 0.55)
		k.box("paint", Vector3(-0.4, 1.38, 1.6), Vector3(4.8, 0.08, 0.6), Color(0.7, 0.7, 0.72), false)
		k.box("paint", Vector3(-0.4, 2.85, 2.1), Vector3(4.8, 0.06, 1.6), t[2] * 0.7, false, Vector3(0.2, 0, 0))
		k.board(t[1], Vector3(-0.4, 3.4, 1.4), 0.0, 0.7, t[2])
		for n in 4:
			k.person("idle", Vector3(-2.2 + n * 1.2, 0.02, 2.9 + 0.5 * (n % 2)), 0.0)
		k.table(Vector3(-4.0, 0, 5.6), Vector2(1.0, 1.0))
		k.pool(Vector3(0, 0, 3.0), true, 6.0)
	k.at(0, 0, 0)
	for x in [-280.0, -231.0, -190.0, -154.0, -112.0, -76.0]:
		k.brazier(Vector3(x, 0, -296.6))
		k.pool(Vector3(x, 0, -296.6), true, 4.0)
		for n in 2:
			k.person("idle", Vector3(x - 1.2 + n * 2.4, 0.02, -297.0), PI / 2 if n == 0 else -PI / 2)
	for x in [-250.0, -120.0]:
		k.box("concrete", Vector3(x, 2.5, -294.6), Vector3(17, 5.0, 0.6), Color(0.56, 0.52, 0.54))
		k.spray(Graffiti.piece(int(-x)), Vector3(x - 4.2, 2.5, -294.9), Vector3.FORWARD, Vector2(7.6, 4.2))
		k.spray(Graffiti.piece(int(-x) + 1), Vector3(x + 4.2, 2.5, -294.9), Vector3.FORWARD, Vector2(7.6, 4.2))
		k.spray(Graffiti.piece(int(-x) + 2), Vector3(x, 2.5, -294.3), Vector3.BACK, Vector2(14.0, 4.2))
	for run in 3:
		for n in 46:
			var f := (n + 0.5) / 46.0
			k.lit(Vector3(lerpf(-298, -62, f), 7.2 - absf(sin(f * PI * 9.0)) * 1.1, [-343.0, -331.6, -308.4][run]), Vector3(0.16, 0.2, 0.16), [AMBER, PINK, WHITE][(n + run) % 3], 0.9)
	k.board("THE MEET  -  MIDNIGHT", Vector3(-180, 7.6, -310.1), 0.0, 1.5, VIOLET)
	# Tyre marks where they leave.
	for n in 4:
		k.box("paint", Vector3(-180 + n * 1.5, 0.026, -297 + n), Vector3(60, 0.008, 0.24), Color(0.07, 0.07, 0.08), false, Vector3(0, 0.05 * n, 0))

# The strip under the elevated road. Every bay between pillars gets a use; streets stay open.
static func undercroft(k: Kit, _s) -> void:
	var points := Plan.line(Plan.EXPRESSWAY)
	var ground := Plan.index(Plan.roads().filter(func(r): return r.name != "expressway"))
	var walked := 0.0
	var n := 0
	for i in points.size() - 1:
		walked += points[i].distance_to(points[i + 1])
		if walked < 24.0:
			continue
		walked = 0.0
		var p := points[i]
		if p.y < 11.0 or Plan.clearance(ground, p.x, p.z) < 14.0 or (p.z < -290 and p.x > -304 and p.x < -56):
			continue
		n += 1
		var way := points[i + 1] - p
		way.y = 0
		k.at(p.x, 0, p.z, atan2(-way.z, way.x))
		k.floor_(-12, 12, -9.5, 9.5, Kit.ASPHALT if n % 3 else Kit.SLAB, Color(0.30, 0.29, 0.31) if n % 3 else Color(0.42, 0.41, 0.42), 0.013)
		k.lit(Vector3(0, 10.85, 0), Vector3(5.0, 0.08, 0.4), [WHITE, AMBER, CYAN][n % 3], 0.9)
		k.pool(Vector3.ZERO, n % 3 != 2, 8.0)
		match n % 6:
			0:
				for j in 7:
					k.line(-9.5 + j * 3.0 - 0.05, -9.5 + j * 3.0 + 0.05, -2.6, 2.6)
				for j in 6:
					if (j + n) % 3:
						k.car(Vector3(-8.0 + j * 3.0, 0.02, 0), PI * (j % 2))
			1:
				k.box("concrete", Vector3(0, 0.6, 0), Vector3(5.0, 1.2, 4.0), Color(0.56, 0.54, 0.55))
				k.ramp("concrete", Vector3(-7.4, 0, 0), Vector3(-2.5, 1.2, 0), 4.0, Color(0.52, 0.50, 0.52))
				k.ramp("concrete", Vector3(7.4, 0, 0), Vector3(2.5, 1.2, 0), 4.0, Color(0.52, 0.50, 0.52))
				k.tube("metal", Vector3(-4.0, 0.45, 4.6), Vector3(4.0, 0.45, 4.6), 0.05, Kit.STEEL * 1.4, false, 6)
				k.spray(Graffiti.piece(n), Vector3(0, 0.62, 2.0), Vector3.BACK, Vector2(4.6, 1.0))
				k.person("idle", Vector3(-1.0, 1.22, 0.4), 1.0)
			2:
				for j in 3:
					Blocks.stall(k, Vector3(-6.0 + j * 6.0, 0, -2.0), ["TAPES", "NOODLES", "PARTS"][j], NEONS[(n + j) % 6], j + n)
				k.person("idle", Vector3(-5.0, 0.02, 1.6), 0.2)
				k.person("idle", Vector3(1.4, 0.02, 1.8), -0.3)
			3:
				k.container(Vector3(-2.0, 0, -4.0), 0.0, [Color(0.62, 0.26, 0.18), Color(0.20, 0.42, 0.52)][n % 2])
				k.container(Vector3(-1.0, 2.62, -4.0), 0.0, Color(0.66, 0.50, 0.18))
				k.drums(Vector3(7.4, 0, -4.0), 5)
				k.pallet(Vector3(6.4, 0, 3.6), n)
				k.tyres(Vector3(-7.4, 0, 4.4), 5)
			4:
				for d in [-1.0, 1.0]:
					k.planter(d * 5.0 - 2.4, d * 5.0 + 2.4, -5.4, -4.2)
					k.seat(Vector3(d * 5.0, 0, -3.4), 0.0, 1)
				k.vending(Vector3(0, 0, -4.6), 0.0)
				k.table(Vector3(0, 0, 2.6), Vector2(1.4, 0.8))
				k.bikes(Vector3(6.0, 0, 4.6), 4)
			5:
				k.generator(Vector3(-5.6, 0, -4.4), 0.0)
				k.pipes(Vector3(2.6, 0, -5.2), 12.0, 3, 0.22, Color(0.58, 0.42, 0.22))
				k.skip(Vector3(6.4, 0, 3.8), 0.0)
				k.brazier(Vector3(0, 0, 1.4))
				k.person("idle", Vector3(-1.2, 0.02, 1.4), -PI / 2)
				k.person("idle", Vector3(1.2, 0.02, 1.4), PI / 2)
	k.at(0, 0, 0)

# ------------------------------------------------------------------ the works

static func works(k: Kit, _s) -> void:
	k.floor_(336, 426, -292, -70, Kit.SLAB, Color(0.38, 0.36, 0.36), 0.008)
	k.floor_(340, 422, -210, -118, Kit.GRAVEL, Color(0.40, 0.34, 0.30), 0.014)
	# Three round stacks on a boiler house.
	k.hall(342, 366, -288, -212, 11.0, [["e", -250.0, 4.0, 5.0]], Kit.BRICK, Color(0.58, 0.34, 0.27), Kit.PLAIN_BRICK, Color(0.52, 0.36, 0.30))
	k.floor_(342, 366, -288, -212, Kit.SLAB, Color(0.36, 0.34, 0.34), 0.02)
	k.parapet(342, 366, -288, -212, 11.3, Color(0.52, 0.48, 0.44), 0.8)
	for i in 3:
		var z := -274.0 + i * 24.0
		k.drum("metal", Vector3(351, 11.2, z), 3.0, 2.0, 27.0, Color(0.56, 0.34, 0.26), true, 20)
		for y in [18.0, 26.0, 34.0]:
			k.drum("metal", Vector3(351, y, z), 2.95 - (y - 11.0) * 0.03, 2.95 - (y - 11.0) * 0.03, 0.5, Color(0.78, 0.74, 0.70), false, 20)
		k.drum("glow", Vector3(351, 38.0, z), 2.15, 2.15, 0.2, Color(PINK, 1.0), false, 20)
		k.drum("metal", Vector3(350.4, 0.02, z), 3.6, 3.6, 5.0, Color(0.34, 0.36, 0.38), true, 18)
		k.drum("metal", Vector3(350.4, 5.0, z), 3.6, 0.8, 1.6, Color(0.30, 0.32, 0.34), false, 18)
		k.tube("metal", Vector3(350.4, 6.0, z), Vector3(350.4, 11, z), 0.7, Kit.RUST, false, 12)
		k.lit(Vector3(354.0, 1.6, z), Vector3(0.1, 1.0, 1.4), Color(1.0, 0.36, 0.10), 1.0)
		k.light(Vector3(356.0, 5.0, z), Vector3(353.0, 0, z), 12.0, 5.0, Color(1.0, 0.55, 0.28), 70.0)
		k.person("work", Vector3(355.6, 0.02, z + 1.8), PI / 2)
	k.pipes(Vector3(392, 0, -286), 48.0, 4, 0.34, Color(0.50, 0.46, 0.40))
	# The gantry crane over the stock yard.
	k.at(381, 0, -151)
	for sx in [-34.0, 34.0]:
		for sz in [-1.0, 1.0]:
			k.box("metal", Vector3(sx, 9.0, sz * 30.0), Vector3(1.2, 18.0, 1.2), Kit.YELLOW * 0.85)
			k.box("paint", Vector3(sx, 0.7, sz * 30.0), Vector3(1.8, 1.4, 1.8), STONE)
			k.tube("metal", Vector3(sx, 9.0, sz * 30.0), Vector3(sx - signf(sx) * 6.0, 18.0, sz * 30.0), 0.24, Kit.YELLOW * 0.7, false, 6)
	for sz in [-1.0, 1.0]:
		k.box("metal", Vector3(0, 18.6, sz * 30.0), Vector3(73, 1.6, 1.4), Kit.YELLOW * 0.9)
		for i in 18:
			k.box("paint", Vector3(-34 + i * 4.0, 18.6, sz * 30.72), Vector3(1.2, 1.5, 0.05), Kit.DARK, false, Vector3(0, 0, 0.6))
	for x in [-9.0, -5.0]:
		k.box("metal", Vector3(x, 17.4, 0), Vector3(1.0, 1.2, 62.0), Kit.YELLOW * 0.8)
	k.box("metal", Vector3(-7, 16.4, 2), Vector3(6.0, 1.4, 4.0), Color(0.62, 0.18, 0.14), false)
	for d in [-0.5, 0.5]:
		k.tube("metal", Vector3(-7 + d, 16.0, 2), Vector3(-7 + d, 7.2, 2), 0.05, Kit.DARK, false, 5)
	k.box("metal", Vector3(-7, 6.8, 2), Vector3(2.2, 0.8, 1.0), Kit.YELLOW, false)
	for i in 3:
		k.tube("metal", Vector3(-13.0, 5.4 + 0.5 * (i % 2), 1.4 + i * 0.6), Vector3(-1.0, 5.4 + 0.5 * (i % 2), 1.4 + i * 0.6), 0.3, Kit.RUST, false, 10)
	var tins := [Color(0.62, 0.26, 0.18), Color(0.20, 0.42, 0.52), Color(0.66, 0.50, 0.18), Color(0.30, 0.44, 0.32)]
	for i in 8:
		var x := -28.0 + (i % 4) * 17.0
		var z := -21.0 + (i / 4) * 40.0
		for level in 1 + i % 3:
			k.container(Vector3(x, level * 2.62, z), 0.0, tins[(i + level) % 4], false)
	for i in 4:
		k.blocks(Vector3(-24.0 + i * 15.0, 0, 9.0), 3, 2, 2, Color(0.60, 0.56, 0.52))
		k.pipes(Vector3(-24.0 + i * 15.0, 0, -9.5), 10.0, 5, 0.28, [Kit.RUST, Kit.STEEL][i % 2])
	k.forklift(Vector3(9.0, 0, 1.0), 0.8)
	k.forklift(Vector3(-20.0, 0, -1.6), 2.4)
	for i in 5:
		k.person("work", Vector3(-26.0 + i * 13.0, 0.02, 3.6), i * 1.3)
	for p in [[-36.0, -34.0, 0.6], [36.0, -34.0, -0.6], [-36.0, 34.0, 2.4], [36.0, 34.0, -2.4]]:
		k.flood(Vector3(p[0], 0, p[1]), p[2])
	# The foundry: a hall with a line of machines, a ladle and a way in at the west.
	k.at(0, 0, 0)
	k.floor_(344, 400, -112, -76, Kit.SLAB, Color(0.36, 0.34, 0.33), 0.02)
	k.hall(344, 400, -112, -76, 10.0, [["w", -95.0, 4.5, 4.6], ["s", 384.0, 3.0, 4.0]], Kit.SHED, Color(0.52, 0.38, 0.30), Kit.PLAIN_BRICK, Color(0.48, 0.34, 0.28))
	for z in [-104.0, -84.0]:
		for i in 4:
			var x := 356.0 + i * 12.0
			if z > -90 and i == 2:
				continue
			k.box("metal", Vector3(x, 1.2, z), Vector3(5.0, 2.4, 3.0), Color(0.28, 0.40, 0.40))
			k.box("metal", Vector3(x, 3.6, z), Vector3(2.4, 2.4, 2.0), Color(0.24, 0.34, 0.36), false)
			k.tube("metal", Vector3(x, 4.8, z), Vector3(x, 10, z), 0.3, Kit.STEEL, false, 9)
			k.lit(Vector3(x - 2.52, 1.4, z), Vector3(0.05, 0.6, 1.2), Color(1.0, 0.42, 0.14), 0.9)
			k.drum("metal", Vector3(x + 2.6, 0.5, z), 0.9, 0.9, 0.3, Kit.YELLOW * 0.8, false, 14)
			k.person("work", Vector3(x, 0.02, z + (2.6 if z < -95 else -2.6)), 0.0 if z < -95 else PI)
	k.conveyor(Vector3(352, 0.9, -94), Vector3(394, 0.9, -94))
	k.drum("metal", Vector3(372, 5.6, -94), 1.5, 1.9, 2.4, Kit.DARK, false, 16)
	k.drum("glow", Vector3(372, 7.9, -94), 1.7, 1.7, 0.1, Color(1.0, 0.45, 0.10, 1.0), false, 16)
	k.tube("metal", Vector3(372, 8.0, -94), Vector3(372, 10, -94), 0.1, Kit.STEEL, false, 6)
	for x in [354.0, 372.0, 390.0]:
		k.light(Vector3(x, 9.4, -94), Vector3(x, 0, -94), 15.0, 5.0, Color(1.0, 0.70, 0.42), 72.0)
		k.lit(Vector3(x, 9.8, -94), Vector3(3.0, 0.08, 0.6), Color(1.0, 0.8, 0.5), 0.9)
	# Sorting yard by the west road: scrap in bays, a crushed-car stack, a weighbridge.
	for i in 5:
		var z := -198.0 + i * 13.0
		k.box("concrete", Vector3(342.4, 1.3, z), Vector3(7.0, 2.6, 0.6), Color(0.56, 0.54, 0.53))
		if i < 4:
			k.heap(Vector3(341.6, 0, z + 6.5), 2.8, 2.0, [Color(0.42, 0.24, 0.15), Color(0.34, 0.34, 0.37), Color(0.50, 0.42, 0.30), Color(0.24, 0.23, 0.24)][i])
	for i in 7:
		for lv in 1 + (i * 5) % 3:
			k.box("paint", Vector3(352.0 + (i % 4) * 3.2, 0.5 + lv * 0.95, -206.5 + (i / 4) * 2.6), Vector3(2.8, 0.85, 2.1), Kit.PAINTS[(i * 3 + lv) % 12], true, Vector3(0, 0.1 * (lv - 1), 0))
	k.box("metal", Vector3(351, 0.1, -172), Vector3(5.0, 0.2, 14), Kit.STEEL)
	k.car(Vector3(351, 0.21, -172), 0.0, 5)
	k.cabin(Vector3(357, 0, -181), -PI / 2, Color(0.46, 0.50, 0.42), "WEIGHBRIDGE")
	k.board("THE WORKS", Vector3(343.7, 7.6, -95), -PI / 2, 1.9, AMBER)
	k.spray(Graffiti.piece(61), Vector3(372, 3.4, -112), Vector3.FORWARD, Vector2(12, 4.6))
	k.tank(Vector3(412, 0, -84), 5.0, 9.0, Color(0.62, 0.60, 0.56))
	k.tank(Vector3(412, 0, -100), 5.0, 7.0, Color(0.52, 0.40, 0.32))
	k.cabin(Vector3(410, 0, -218), 0.0, Color(0.50, 0.56, 0.50), "SITE OFFICE")
	k.digger(Vector3(400, 0, -240), 2.2)
	k.heap(Vector3(386, 0, -262), 9.0, 4.4, Color(0.46, 0.38, 0.32))
	k.heap(Vector3(408, 0, -268), 7.0, 3.4, Color(0.30, 0.29, 0.30))
	k.conveyor(Vector3(372, 0.8, -240), Vector3(384, 7.6, -258))
	k.dumper(Vector3(378, 0, -222), 1.4)

static func tunnel(k: Kit, _s) -> void:
	var wall := Color(0.52, 0.50, 0.55)
	k.floor_(-460, -420, 4, 176, Kit.SLAB, Color(0.40, 0.39, 0.41), 0.006)
	for side in [-1.0, 1.0]:
		var x: float = -440.0 + side * 12.0
		k.box("concrete", Vector3(x, 3.5, 90), Vector3(1.2, 7.0, 160), wall)
		var inner: float = x - side * 0.62
		# White tile to head height, a lit strip, pipes, niches with phones and hoses.
		k.box("paint", Vector3(inner, 1.6, 90), Vector3(0.06, 2.6, 159.6), Color(0.70, 0.69, 0.70), false)
		k.lit(Vector3(inner - side * 0.02, 3.0, 90), Vector3(0.08, 0.12, 159.6), PINK if side < 0 else CYAN, 0.9)
		for i in 53:
			k.box("paint", Vector3(inner - side * 0.02, 1.6, 11.5 + i * 3.0), Vector3(0.05, 2.6, 0.05), Color(0.40, 0.39, 0.42), false)
		for y in [5.2, 5.7]:
			k.tube("metal", Vector3(inner - side * 0.2, y, 10.4), Vector3(inner - side * 0.2, y, 169.6), 0.14, Kit.RUST if y < 5.5 else Kit.STEEL, false, 7)
		for z in [34.0, 74.0, 114.0, 154.0]:
			k.box("paint", Vector3(inner - side * 0.05, 1.2, z), Vector3(0.14, 2.3, 1.3), Color(0.12, 0.40, 0.26), false)
			k.lit(Vector3(inner - side * 0.12, 2.7, z), Vector3(0.1, 0.34, 1.1), LIME, 0.9)
			k.box("paint", Vector3(inner - side * 0.12, 1.3, z + 4.0), Vector3(0.26, 0.9, 0.7), Color(0.72, 0.13, 0.11), false)
	k.box("concrete", Vector3(-440, 7.5, 90), Vector3(25.2, 1.0, 160), wall * 0.9)
	for z in range(16, 168, 8):
		k.box("concrete", Vector3(-440, 6.8, z), Vector3(23.0, 0.4, 0.7), wall * 0.8, false)
		for dx in [-4.6, 4.6]:
			k.box("metal", Vector3(-440 + dx, 6.62, z + 4), Vector3(0.7, 0.12, 3.6), Kit.DARK, false)
			k.lit(Vector3(-440 + dx, 6.54, z + 4), Vector3(0.5, 0.05, 3.4), Color(1.0, 0.80, 0.50), 1.0)
		if z % 32 == 16:
			for d in [-1.0, 1.0]:
				k.tube("metal", Vector3(-440 + d * 1.3, 5.9, z + 1.6), Vector3(-440 + d * 1.3, 5.9, z + 5.2), 0.62, Kit.STEEL, false, 16)
	k.floor_(-452.6, -427.4, 10, 170, Kit.GRASS, Color(0.26, 0.38, 0.22), 8.02)
	for i in 9:
		k.tree(Vector3(-447.0 + (i % 3) * 7.0, 8.0, 20.0 + i * 17.0), 0.8)
	for z: float in [9.6, 170.4]:
		var out := -1.0 if z < 90 else 1.0
		k.box("concrete", Vector3(-440, 8.4, z), Vector3(27.4, 2.8, 1.4), wall * 1.15)
		for d in [-1.0, 1.0]:
			k.box("concrete", Vector3(-440 + d * 12.9, 4.4, z), Vector3(1.9, 8.8, 1.6), wall * 1.15)
			k.lit(Vector3(-440 + d * 11.7, 3.6, z + out * 0.72), Vector3(0.16, 6.8, 0.08), AMBER, 1.0)
		k.lit(Vector3(-440, 7.1, z + out * 0.72), Vector3(23.6, 0.16, 0.08), AMBER, 1.0)
		k.board("REDLINE TUNNEL", Vector3(-440, 8.6, z + out * 0.85), 0.0 if out > 0 else PI, 1.3, AMBER)
		k.lit(Vector3(-440, 6.1, z + out * -1.0), Vector3(1.4, 0.7, 0.08), LIME, 0.9)
