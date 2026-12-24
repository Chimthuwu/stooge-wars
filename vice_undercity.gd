extends RefCounted
# Who lives under Vice District. The sewer's tunnels were long bare walls between the junctions; this gives
# eight stretches of them to somebody, and the walls between a history: bricked arches, storm drains, doors.
# Everything keeps to one side, so the drain down the middle and the far side stay a clear way through.
const Kit := preload("res://yard_kit.gd")
const Graffiti := preload("res://graffiti.gd")
const Sewer := preload("res://vice_sewer.gd")
const Metro := preload("res://vice_subway.gd")

const FLOOR := -8.0
const BRICK := Color(0.42, 0.25, 0.20)
const STONE := Color(0.46, 0.47, 0.42)
const OLD := Color(0.30, 0.34, 0.30)
const WARM := Color(1.0, 0.72, 0.40)
# name, centre, along x or z, which side it keeps to, half its length, the junctions either side of it.
const HOMES := [
	["camp", Vector2(-195, -20), 1, 1.0, 14.0, "sw_0_1", "sw_0_2"],
	["noodles", Vector2(-130, 40), 0, 1.0, 9.0, "sw_0_2", "sw_1_2"],
	["farm", Vector2(0, -60), 0, 1.0, 14.0, "sw_1_1", "sw_2_1"],
	["stash", Vector2(75, -30), 1, -1.0, 9.0, "sw_2_1", "sw_2_2"],
	["burst", Vector2(195, 0), 1, 1.0, 9.0, "sw_3_1", "sw_3_2"],
	["eyes", Vector2(-135, -150), 0, 1.0, 9.0, "sw_0_0", "sw_1_0"],
	["cards", Vector2(135, 130), 0, 1.0, 9.0, "sw_2_3", "sw_3_3"],
	["doors", Vector2(140, -150), 0, 1.0, 14.0, "sw_2_0", "sw_3_0"],
]

# In this file's frame the wall is always at z -5 and the drain runs along z 0.
static func _face(k, at: Vector2, axis: int, side: float) -> void:
	k.at(at.x, FLOOR, at.y, (PI / 2 if axis == 1 else 0.0) + (PI if side > 0.0 else 0.0))

static func graph(s) -> void:
	for h: Array in HOMES:
		s.node("uc_" + h[0], Vector3(h[1].x, FLOOR + 0.2, h[1].y))
		s.chain([h[5], "uc_" + h[0], h[6]])

static func build(s) -> void:
	var k := Kit.new(s.root, 6660, 1.0)
	for h: Array in HOMES:
		_face(k, h[1], h[2], h[3])
		match h[0]:
			"camp": _camp(k)
			"noodles": _noodles(k)
			"farm": _farm(k)
			"stash": _stash(k)
			"burst": _burst(k)
			"eyes": _eyes(k)
			"cards": _cards(k)
			"doors": _doors(k)
		for item: Array in {"camp": [["health", Vector3(0, 0.8, 2.6)]], "noodles": [["health", Vector3(6.5, 0.8, -2.6)]], "farm": [["sticky", Vector3(0, 0.8, 2.6)]],
				"stash": [["grenade", Vector3(-1.6, 0.8, -2.3)]], "burst": [["thump", Vector3(0, 0.8, 2.6)]], "eyes": [["glaive", Vector3(0, 0.8, -2.2)]],
				"cards": [["saw", Vector3(0, 0.8, 2.6)]], "doors": [["shotgun", Vector3(0, 0.8, 2.6)]]}[h[0]]:
			s.pickups.append({"kind": item[0], "pos": k.frame * (item[1] as Vector3), "fixed": true})
	_walls(k, s.root)
	k.frame = Transform3D.IDENTITY
	k.commit()

# ------------------------------------------------------------------ the walls between

static func _walls(k, root: Node3D) -> void:
	var closed: Array = Sewer.HOLES + Sewer.OPEN_DECK + Metro.ENTRANCES + Metro.DOWNS + Metro.HALLS
	var n := 0
	for axis in 2:
		var lines: Array = Sewer.EW if axis == 0 else Sewer.NS
		var across: Array = Sewer.NS if axis == 0 else Sewer.EW
		for line: float in lines:
			for pos in range(-175 if axis == 0 else -135, 185 if axis == 0 else 125, 10):
				var c := Vector2(pos, line) if axis == 0 else Vector2(line, pos)
				if closed.any(func(r): return r.grow(8.0).has_point(c)) or across.any(func(x): return absf(x - pos) < 19.0):
					continue
				for side: float in [-1.0, 1.0]:
					n += 1
					if HOMES.any(func(h): return h[2] == axis and h[3] == side and absf((h[1] - c)[axis]) < h[4] + 4.0 and absf((h[1] - c)[1 - axis]) < 2.0):
						continue
					_face(k, c, axis, side)
					match (n * 5 + int(line)) % 7:
						0: _arch(k)
						1: _drain(k)
						2: _door(k, n)
						3: _rungs(k)
						4: _cabinets(k)
						5: _seep(k)
						6:
							if n % 3 == 0:
								var out: Vector3 = k.frame.basis.z
								Graffiti.spray(root, Graffiti.worn(n), k.frame * Vector3(0, 3.0, -4.97), out, Vector2(5.4, 2.6), Vector3.UP, 0.05)
							else:
								_seep(k)

# An older tunnel, bricked up.
static func _arch(k) -> void:
	for x in [-1.75, 1.75]:
		k.box("concrete", Vector3(x, 1.15, -4.86), Vector3(0.42, 2.3, 0.3), STONE, false)
	for i in 9:
		var a := PI * (i + 0.5) / 9.0
		k.box("concrete", Vector3(cos(a) * 1.75, 2.3 + sin(a) * 1.75, -4.86), Vector3(0.64, 0.42, 0.3), STONE * (1.0 if i != 4 else 1.25), false, Vector3(0, 0, a + PI / 2))
	for row in 9:
		var y := 0.2 + row * 0.42
		var half := 1.52 if y < 2.3 else sqrt(maxf(0.0, 2.4 - (y - 2.3) * (y - 2.3)))
		if half < 0.3:
			break
		var count := maxi(1, roundi(half * 2.0 / 0.76))
		for i in count:
			k.box("concrete", Vector3(-half + (i + 0.5) * half * 2.0 / count, y, -4.94), Vector3(half * 2.0 / count - 0.05, 0.36, 0.14), BRICK * (0.8 + 0.13 * ((i * 3 + row * 2) % 4)), false)

# A storm drain's mouth, still running.
static func _drain(k) -> void:
	k.tube("metal", Vector3(0, 2.6, -5.0), Vector3(0, 2.6, -4.5), 0.95, Kit.RUST * 0.8, false, 14)
	k.tube("paint", Vector3(0, 2.6, -4.6), Vector3(0, 2.6, -4.49), 0.78, Color(0.015, 0.02, 0.02), false, 14)
	for i in 3:
		k.box("metal", Vector3(-0.4 + i * 0.4, 2.6, -4.46), Vector3(0.06, 1.45, 0.06), Kit.DARK, false)
	k.box("water", Vector3(0, 0.95, -4.66), Vector3(0.7, 1.7, 0.05), Color.WHITE, false, Vector3(-0.08, 0, 0))
	k.box("water", Vector3(0, 0.03, -3.1), Vector3(1.0, 0.03, 3.0), Color.WHITE, false)
	k.box("concrete", Vector3(0, 1.0, -4.96), Vector3(1.9, 2.0, 0.05), OLD * 0.7, false)

static func _door(k, n: int) -> void:
	k.box("concrete", Vector3(0, 1.25, -4.93), Vector3(1.9, 2.5, 0.12), STONE, false)
	k.box("plate", Vector3(0, 1.15, -4.84), Vector3(1.3, 2.2, 0.08), [Color(0.26, 0.40, 0.38), Color(0.52, 0.30, 0.18), Color(0.34, 0.34, 0.40)][n % 3], false)
	k.tube("metal", Vector3(0.45, 1.1, -4.78), Vector3(0.45, 1.35, -4.78), 0.035, Kit.STEEL, false, 6)
	k.box("concrete", Vector3(0, 0.07, -4.6), Vector3(1.9, 0.14, 0.7), STONE * 0.8, false)
	k.sign_board("%s%02d" % ["ABCD"[n % 4], n % 60 + 3], Vector3(0, 2.72, -4.82), 0.0, 0.24)
	k.drum("glow", Vector3(-1.15, 2.2, -4.85), 0.1, 0.1, 0.24, WARM if n % 3 else Color(0.9, 0.15, 0.1), false, 8)

static func _rungs(k) -> void:
	for x in [-0.28, 0.28]:
		k.tube("metal", Vector3(x, 0.4, -4.78), Vector3(x, 6.6, -4.78), 0.035, Kit.YELLOW * 0.7, false, 6)
	for i in 15:
		k.tube("metal", Vector3(-0.28, 0.6 + i * 0.4, -4.78), Vector3(0.28, 0.6 + i * 0.4, -4.78), 0.025, Kit.YELLOW * 0.7, false, 5)
	k.box("metal", Vector3(0, 6.7, -4.45), Vector3(1.2, 0.12, 1.0), Kit.DARK, false)
	k.sign_board("STREET", Vector3(1.0, 1.9, -4.9), 0.0, 0.2, Kit.YELLOW)

static func _cabinets(k) -> void:
	for i in 3:
		var x := -1.3 + i * 1.3
		k.box("plate", Vector3(x, 1.1, -4.78), Vector3(1.1, 1.7 - 0.3 * (i % 2), 0.4), [Color(0.34, 0.42, 0.40), Color(0.42, 0.40, 0.34)][i % 2], false)
		k.box("glow", Vector3(x + 0.35, 1.5, -4.57), Vector3(0.07, 0.07, 0.03), Color(0.2, 0.9, 0.4) if i else Color(0.95, 0.3, 0.1), false)
		for j in 2:
			k.tube("metal", Vector3(x - 0.2 + j * 0.4, 1.9, -4.85), Vector3(x - 0.2 + j * 0.4, 6.9, -4.85), 0.05, [Kit.RUST, Kit.DARK][j], false, 6)
	k.sign_board("DANGER  6600 V", Vector3(0, 2.4, -4.74), 0.0, 0.17, Kit.DARK, Kit.YELLOW * 0.8)

# Where the ground water comes through: streaks, a crust, a crack held with a plate.
static func _seep(k) -> void:
	for i in 6:
		var tall: float = k.rng.randf_range(1.4, 4.6)
		k.box("concrete", Vector3(k.rng.randf_range(-3.6, 3.6), 6.6 - tall * 0.5, -4.985), Vector3(k.rng.randf_range(0.12, 0.6), tall, 0.02), [OLD, STONE * 1.2, Kit.RUST * 0.5][i % 3], false)
	k.box("metal", Vector3(0.6, 3.4, -4.94), Vector3(1.6, 1.1, 0.06), Kit.RUST * 0.8, false, Vector3(0, 0, 0.1))
	for d in [Vector2(-0.6, -0.4), Vector2(0.6, -0.4), Vector2(-0.6, 0.4), Vector2(0.6, 0.4)]:
		k.box("metal", Vector3(0.6 + d.x, 3.4 + d.y, -4.9), Vector3(0.1, 0.1, 0.06), Kit.STEEL, false)

# ------------------------------------------------------------------ the people

# A string of bulbs along the wall, hooked from post to post.
static func _bulbs(k, x0: float, x1: float, y := 3.4, col := WARM) -> void:
	k.sling(Vector3(x0, y, -4.2), Vector3(x1, y, -4.2), 0.4, 0.015)
	var count := int((x1 - x0) / 1.4)
	for i in count:
		var t := (i + 0.5) / count
		k.drum("glow", Vector3(lerpf(x0, x1, t), y - 0.18 - 1.6 * t * (1.0 - t), -4.2), 0.05, 0.08, 0.14, col, false, 7)

# People who came down in a cold winter and stayed.
static func _camp(k) -> void:
	var cloths := [Color(0.20, 0.36, 0.46), Color(0.55, 0.32, 0.16), Color(0.34, 0.40, 0.24)]
	for i in 3:
		var x := -9.5 + i * 7.0
		for d in [-1.0, 1.0]:
			k.box("paint", Vector3(x + d * 0.58, 0.82, -3.6), Vector3(1.92, 0.05, 2.5), cloths[i] * (1.0 if d > 0 else 0.8), false, Vector3(0, 0, -d * 0.95))
		k.tube("metal", Vector3(x, 1.62, -4.9), Vector3(x, 1.62, -2.3), 0.03, Kit.STEEL, false, 5)
		k.box("paint", Vector3(x, 0.09, -3.6), Vector3(0.8, 0.16, 2.0), cloths[(i + 1) % 3] * 0.7, false)
		k.drum("glow", Vector3(x - 0.55, 0.0, -2.7), 0.09, 0.09, 0.24, WARM, false, 8)
		k._solid_box(Vector3(x, 0.7, -3.7), Vector3(1.8, 1.4, 2.3))
	k.brazier(Vector3(-2.5, 0, -2.9))
	for p: Array in [[Vector3(-3.6, 0, -3.3), 0.8], [Vector3(-1.4, 0, -3.3), -0.8]]:
		k.box("paint", p[0] + Vector3.UP * 0.22, Vector3(0.55, 0.44, 0.55), Kit.WOOD, true, Vector3(0, p[1], 0))
		k.sitter(p[0] + Vector3.UP * 0.44, p[1], 0.44, 0.22)
	k.person("idle", Vector3(-2.5, 0.02, -4.0), 0.0)
	k.person("idle", Vector3(8.2, 0.02, -2.6), 2.4)
	# Washing, and what they carry things in.
	k.sling(Vector3(7.0, 2.5, -4.3), Vector3(12.5, 2.5, -4.3), 0.15, 0.012)
	for i in 6:
		k.box("paint", Vector3(7.6 + i * 0.85, 2.0, -4.3), Vector3(0.6, 0.6 + 0.2 * (i % 2), 0.02), [Color(0.7, 0.68, 0.6), Color(0.5, 0.2, 0.2), Color(0.25, 0.35, 0.5)][i % 3], false)
	k.drums(Vector3(10.6, 0, -3.8), 3)
	k.sign_board("NO COPS  NO CASINO", Vector3(3.8, 3.0, -4.93), 0.0, 0.34, Color(0.9, 0.86, 0.7), Color(0.25, 0.16, 0.12))
	k.light(Vector3(-2.5, 5.6, -1.5), Vector3(-1.5, 0, -3.6), 12.0, 3.0, WARM, 62.0)

# The best noodles in the district, eight metres under it.
static func _noodles(k) -> void:
	k.box("paint", Vector3(0, 0.52, -2.75), Vector3(7.0, 1.04, 0.5), Color(0.42, 0.14, 0.11))
	k.box("paint", Vector3(0, 1.08, -2.72), Vector3(7.3, 0.07, 0.75), Color(0.60, 0.42, 0.24), false)
	for i in 9:
		k.box("paint", Vector3(-3.2 + i * 0.8, 0.55, -2.48), Vector3(0.06, 0.9, 0.04), Color(0.24, 0.08, 0.07), false)
	# Two boilers, a chopping board, shelves of bowls.
	k.box("metal", Vector3(-1.2, 0.48, -4.5), Vector3(3.4, 0.96, 0.7), Kit.STEEL)
	for x in [-2.2, -1.0]:
		k.drum("metal", Vector3(x, 0.96, -4.5), 0.34, 0.34, 0.46, Kit.STEEL * 1.2, false, 14, Color(0.72, 0.62, 0.40))
		k.box("glow", Vector3(x, 0.7, -4.13), Vector3(0.4, 0.06, 0.03), Color(1.0, 0.45, 0.1), false)
	for shelf in 2:
		k.box("paint", Vector3(2.2, 1.5 + shelf * 0.6, -4.75), Vector3(2.8, 0.05, 0.4), Kit.WOOD, false)
		for i in 7:
			k.drum("paint", Vector3(1.05 + i * 0.38, 1.525 + shelf * 0.6, -4.75), 0.09, 0.15, 0.11 * (1 + (i + shelf) % 3), [Color(0.85, 0.82, 0.72), Color(0.24, 0.36, 0.5), Color(0.6, 0.2, 0.15)][(i + shelf) % 3], false, 10)
	k.person("work", Vector3(-1.2, 0.02, -3.75), PI)
	k.person("work", Vector3(1.6, 0.02, -3.6), 0.0)
	for i in 5:
		var x := -2.8 + i * 1.4
		k.drum("metal", Vector3(x, 0, -1.95), 0.05, 0.05, 0.6, Kit.STEEL, false, 6)
		k.drum("paint", Vector3(x, 0.6, -1.95), 0.2, 0.2, 0.07, Color(0.55, 0.16, 0.12), false, 12)
		k.drum("paint", Vector3(x, 1.115, -2.62), 0.07, 0.14, 0.1, Color(0.85, 0.82, 0.72), false, 10, Color(0.62, 0.36, 0.14))
		if i != 3:
			k.sitter(Vector3(x, 0.67, -1.95), PI, 0.67, 0.18)
	# The roof of the stall: slats and split curtains.
	for x in [-3.7, 3.7]:
		k.tube("paint", Vector3(x, 0, -2.5), Vector3(x, 3.0, -2.5), 0.07, Kit.WOOD * 0.8, true, 6)
	k.box("paint", Vector3(0, 3.0, -3.6), Vector3(8.0, 0.08, 2.7), Color(0.34, 0.12, 0.10), false, Vector3(-0.06, 0, 0))
	for i in 8:
		k.box("paint", Vector3(-3.3 + i * 0.94, 2.6, -2.35), Vector3(0.86, 0.62, 0.03), Color(0.14, 0.20, 0.34), false)
	k.sign_board("LOW TIDE NOODLES", Vector3(0, 3.5, -2.35), 0.0, 0.52, Color(1.0, 0.82, 0.5), Color(0.30, 0.08, 0.07))
	for x in [-3.0, 0.0, 3.0]:
		k.drum("glow", Vector3(x, 2.3, -3.2), 0.16, 0.16, 0.36, Color(1.0, 0.45, 0.2), false, 10)
	k.light(Vector3(0, 6.0, -0.5), Vector3(0, 0.8, -3.0), 12.0, 4.0, WARM, 58.0)

# Trays of mushrooms on racks, under violet lamps: somebody upstairs pays well for these.
static func _farm(k) -> void:
	var violet := Color(0.62, 0.30, 1.0)
	for i in 4:
		var x := -10.5 + i * 7.0
		for sx in [-2.4, 2.4]:
			for z in [-4.6, -3.4]:
				k.box("metal", Vector3(x + sx, 1.2, z), Vector3(0.07, 2.4, 0.07), Kit.STEEL, false)
		k._solid_box(Vector3(x, 1.2, -4.0), Vector3(4.9, 2.4, 1.3))
		for shelf in 3:
			var y := 0.35 + shelf * 0.75
			k.box("paint", Vector3(x, y, -4.0), Vector3(4.9, 0.14, 1.3), Color(0.20, 0.13, 0.09), false)
			k.box("glow", Vector3(x, y + 0.66, -4.5), Vector3(4.6, 0.04, 0.06), violet, false)
			for j in 9:
				var at := Vector3(x - 2.1 + j * 0.52 + k.rng.randf_range(-0.12, 0.12), y + 0.07, -4.0 + k.rng.randf_range(-0.4, 0.45))
				var r: float = k.rng.randf_range(0.10, 0.2)
				k.drum("paint", at, 0.04, 0.03, r * 1.2, Color(0.82, 0.78, 0.66), false, 6)
				k.drum("paint", at + Vector3.UP * r * 1.2, r, r * 0.35, r * 0.7, [Color(0.72, 0.42, 0.24), Color(0.42, 0.55, 0.60), Color(0.70, 0.60, 0.42)][(i + j) % 3], false, 9)
	for x in [-7.0, 0.0, 7.0]:
		k.drum("paint", Vector3(x, 0, -4.4), 0.3, 0.34, 0.7, Color(0.16, 0.26, 0.42), true, 12, Color(0.05, 0.08, 0.08))
	k.person("work", Vector3(-3.4, 0.02, -2.7), PI)
	k.person("work", Vector3(4.0, 0.02, -2.7), PI)
	k.sign_board("BATCH 9   DO NOT EAT", Vector3(0, 3.1, -4.93), 0.0, 0.3, Color(0.85, 0.7, 1.0))
	for x in [-7.0, 7.0]:
		k.light(Vector3(x, 5.8, -1.4), Vector3(x, 0.8, -4.0), 11.0, 3.2, Color(0.7, 0.45, 1.0), 60.0)

# Crates that never went through the casino's front door.
static func _stash(k) -> void:
	k.pallet(Vector3(-5.6, 0, -3.8), 2, 0.1)
	k.pallet(Vector3(-3.6, 0, -4.1), 3, -0.1)
	k.pallet(Vector3(5.8, 0, -3.9), 1, 0.2)
	k.workbench(Vector3(1.6, 0, -4.4))
	k.person("work", Vector3(1.6, 0.02, -3.4), PI)
	k.person("idle", Vector3(3.8, 0.02, -2.9), -0.6)
	# A cage with the good things in it.
	for i in 13:
		k.tube("metal", Vector3(-7.6 + i * 0.4, 0, -2.6), Vector3(-7.6 + i * 0.4, 2.6, -2.6), 0.02, Kit.STEEL, false, 5)
	k.box("metal", Vector3(-5.2, 2.6, -2.6), Vector3(5.0, 0.08, 0.08), Kit.STEEL, false)
	k._solid_box(Vector3(-5.2, 1.3, -2.6), Vector3(5.0, 2.6, 0.1))
	for i in 5:
		k.box("paint", Vector3(6.0 + (i % 2) * 0.1, 0.9 + i * 0.16, -4.6), Vector3(1.2, 0.14, 0.4), [Color(0.24, 0.28, 0.22), Color(0.30, 0.22, 0.16)][i % 2], false)
	k.sign_board("LEFT LUGGAGE", Vector3(0, 3.2, -4.93), 0.0, 0.36, Color(0.9, 0.86, 0.7))
	_bulbs(k, -7.5, 7.5, 3.9)
	k.light(Vector3(0, 6.0, -1.5), Vector3(0, 0.5, -3.8), 12.0, 3.6, WARM, 62.0)

# The main has gone and one crew has been sent to deal with it.
static func _burst(k) -> void:
	k.tube("metal", Vector3(-8.5, 1.1, -4.2), Vector3(-1.4, 1.1, -4.2), 0.6, Color(0.24, 0.38, 0.42), true, 14)
	k.tube("metal", Vector3(1.4, 1.1, -4.2), Vector3(8.5, 1.1, -4.2), 0.6, Color(0.24, 0.38, 0.42), true, 14)
	for x in [-6.0, -1.5, 1.5, 6.0]:
		k.tube("metal", Vector3(x - 0.12, 1.1, -4.2), Vector3(x + 0.12, 1.1, -4.2), 0.75, Kit.RUST, false, 14)
		k.box("concrete", Vector3(x, 0.28, -4.2), Vector3(0.6, 0.56, 1.3), STONE, false)
	k.tube("metal", Vector3(-1.3, 0.62, -2.7), Vector3(1.2, 0.62, -2.9), 0.6, Color(0.30, 0.46, 0.50), true, 14)
	k.box("water", Vector3(0, 0.03, -3.0), Vector3(8.0, 0.03, 3.4), Color.WHITE, false)
	k.barrier(Vector3(-3.6, 0, -2.0), Vector3(-1.6, 0, -2.0), Kit.YELLOW)
	k.generator(Vector3(5.6, 0, -2.6), 0.2)
	k.person("work", Vector3(0.2, 0.02, -4.0), 0.0)
	k.person("idle", Vector3(2.7, 0.02, -2.6), -1.0)
	k.sign_board("MAIN 4 SHUT.  BACK SOON.  (MARCH)", Vector3(0, 3.0, -4.93), 0.0, 0.26, Kit.DARK, Kit.YELLOW * 0.85)
	k.light(Vector3(3.5, 5.4, -1.0), Vector3(0, 0.6, -3.8), 12.0, 4.5, Color(0.9, 0.95, 1.0), 55.0)

# Somebody is keeping a wall of eyes, and somebody keeps lighting candles to it.
static func _eyes(k) -> void:
	var irises := [Color(0.25, 0.85, 0.75), Color(0.95, 0.65, 0.2), Color(0.65, 0.35, 0.95), Color(0.85, 0.2, 0.25)]
	for i in 23:
		var ring := 0 if i == 0 else (1 if i < 8 else 2)
		var a := i * TAU / (7.0 if ring == 1 else 15.0) + ring * 0.4
		var at := Vector3(cos(a) * ring * 1.75, 3.1 + sin(a) * ring * 1.1, -4.9)
		var r: float = 0.85 if i == 0 else 0.24 + 0.05 * ((i * 7) % 4)
		if at.y < 0.7:
			continue
		var gaze := Vector3(0.0, -0.1, 0.0) if i == 0 else Vector3(-cos(a), -sin(a) - 0.3, 0) * r * 0.22
		k.tube("concrete", at, at + Vector3(0, 0, 0.05), r * 1.16, Color(0.10, 0.08, 0.09), false, 18)
		k.tube("paint", at, at + Vector3(0, 0, 0.09), r, Color(0.86, 0.82, 0.70), false, 18)
		k.tube("glow", at + gaze, at + gaze + Vector3(0, 0, 0.12), r * 0.55, irises[i % 4] * (0.9 if i == 0 else 0.6), false, 16)
		k.tube("paint", at + gaze, at + gaze + Vector3(0, 0, 0.15), r * 0.26, Color(0.01, 0.01, 0.015), false, 12)
		for lid in [-1.0, 1.0]:
			k.box("concrete", at + Vector3(0, lid * r * 0.95, 0.08), Vector3(r * 1.9, r * 0.5, 0.12), Color(0.16, 0.12, 0.13), false)
	for step in 3:
		k.box("concrete", Vector3(0, 0.14 + step * 0.26, -4.1 - step * 0.3), Vector3(5.0 - step * 0.9, 0.28, 0.9), STONE * 0.7, step == 0)
	for i in 26:
		var step := i % 3
		var tall: float = k.rng.randf_range(0.08, 0.32)
		var at := Vector3(k.rng.randf_range(-2.3, 2.3) * (1.0 - step * 0.17), 0.28 + step * 0.26, -3.86 - step * 0.3)
		k.drum("paint", at, 0.045, 0.04, tall, Color(0.80, 0.74, 0.60), false, 7)
		k.box("glow", at + Vector3.UP * (tall + 0.05), Vector3(0.025, 0.09, 0.025), Color(1.0, 0.62, 0.2), false)
	k.person("idle", Vector3(-3.4, 0.02, -2.4), PI - 0.6)
	k.light(Vector3(0, 0.9, -1.9), Vector3(0, 3.2, -4.9), 8.0, 3.0, Color(1.0, 0.6, 0.3), 66.0)

# A game that has been going since before the casino opened.
static func _cards(k) -> void:
	k.drum("paint", Vector3(0, 0.72, -3.2), 0.85, 0.85, 0.07, Color(0.12, 0.34, 0.22), false, 18)
	k.drum("metal", Vector3(0, 0, -3.2), 0.3, 0.12, 0.72, Kit.DARK, false, 10)
	k._solid_box(Vector3(0, 0.4, -3.2), Vector3(1.3, 0.78, 1.3))
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		var out := Vector3(sin(a), 0, cos(a))
		k.drum("paint", Vector3(0, 0, -3.2) + out * 1.3, 0.24, 0.24, 0.46, Color(0.38, 0.24, 0.15), false, 12)
		k.sitter(Vector3(0, 0.46, -3.2) + out * 1.3, a + PI, 0.46, 0.2)
		for j in 3:
			k.box("paint", Vector3(0, 0.80, -3.2) + out * 0.55 + Vector3(0.09 * (j - 1), 0.003 * j, 0), Vector3(0.09, 0.006, 0.13), Color(0.9, 0.88, 0.82), false, Vector3(0, a + (j - 1) * 0.2, 0))
		k.drum("paint", Vector3(0, 0.79, -3.2) + out.rotated(Vector3.UP, 0.5) * 0.5, 0.05, 0.05, 0.03 + 0.03 * i, [Color(0.7, 0.15, 0.12), Color(0.15, 0.25, 0.6)][i % 2], false, 9)
	k.person("idle", Vector3(-2.3, 0.02, -3.9), 1.1)
	k.person("idle", Vector3(2.4, 0.02, -3.7), -1.2)
	k.box("paint", Vector3(6.2, 0.45, -4.4), Vector3(2.0, 0.9, 0.8), Color(0.30, 0.20, 0.14))
	for i in 9:
		k.drum("paint", Vector3(5.4 + i * 0.2, 0.9, -4.4 + 0.1 * (i % 3)), 0.045, 0.03, 0.3, [Color(0.2, 0.4, 0.2), Color(0.5, 0.3, 0.1), Color(0.6, 0.6, 0.55)][i % 3], false, 7)
	k.tube("metal", Vector3(0, 7.0, -3.2), Vector3(0, 2.5, -3.2), 0.015, Kit.DARK, false, 5)
	k.drum("metal", Vector3(0, 2.3, -3.2), 0.5, 0.1, 0.26, Color(0.14, 0.30, 0.20), false, 14)
	k.sign_board("HOUSE RULES:  NO HOUSE", Vector3(0, 3.3, -4.93), 0.0, 0.32, Color(0.9, 0.86, 0.7))
	k.light(Vector3(0, 2.5, -3.2), Vector3(0, 0, -3.2), 7.0, 5.0, WARM, 64.0)

# Front doors: a street nobody put on the map, with letter boxes.
static func _doors(k) -> void:
	for i in 5:
		var x := -11.0 + i * 5.5
		var col: Color = [Color(0.62, 0.20, 0.16), Color(0.20, 0.42, 0.44), Color(0.70, 0.52, 0.20), Color(0.30, 0.34, 0.56), Color(0.36, 0.46, 0.26)][i]
		k.box("concrete", Vector3(x, 1.6, -4.88), Vector3(4.6, 3.2, 0.22), [STONE, BRICK * 1.3][i % 2], false)
		k.box("concrete", Vector3(x, 3.3, -4.7), Vector3(4.9, 0.2, 0.6), STONE * 0.8, false)
		k.box("plate", Vector3(x - 0.9, 1.15, -4.72), Vector3(1.05, 2.1, 0.12), col, false)
		k.box("metal", Vector3(x - 0.9, 1.0, -4.64), Vector3(0.36, 0.07, 0.04), Kit.YELLOW, false)
		k.box("concrete", Vector3(x - 0.9, 0.06, -4.4), Vector3(1.5, 0.12, 0.7), STONE, false)
		# A window with somebody's light on behind a blind.
		k.box("paint", Vector3(x + 1.1, 1.7, -4.74), Vector3(1.5, 1.3, 0.1), Color(0.20, 0.17, 0.15), false)
		k.box("glow", Vector3(x + 1.1, 1.7, -4.68), Vector3(1.3, 1.1, 0.03), (WARM if i % 2 else Color(0.55, 0.70, 0.85)) * (0.55 if i != 3 else 0.06), false)
		for j in 5:
			k.box("paint", Vector3(x + 1.1, 1.28 + j * 0.21, -4.65), Vector3(1.32, 0.05, 0.02), Color(0.35, 0.30, 0.24), false)
		k.sign_board(str(i * 2 + 1), Vector3(x - 0.05, 1.9, -4.74), 0.0, 0.22, Color(0.95, 0.9, 0.78), col * 0.6)
		k.box("paint", Vector3(x + 1.1, 0.32, -4.3), Vector3(1.4, 0.4, 0.4), Color(0.44, 0.26, 0.18), false)
		for j in 5:
			k.heap(Vector3(x + 0.55 + j * 0.27, 0.5, -4.3), 0.16, 0.25, Color(0.20, 0.36, 0.18) if j % 2 else Color(0.44, 0.40, 0.30), 1.0)
	k.bench(Vector3(-2.8, 0, -3.5), 0.0, 2)
	k.person("idle", Vector3(3.6, 0.02, -3.6), 0.3)
	k.person("walk", Vector3(-12.0, 0.02, -2.6), 0.0, Vector3(12.0, 0.02, -2.6), 0.9)
	k.sign_board("UNDER STREET", Vector3(-13.6, 2.6, -4.9), 0.0, 0.34, Color(0.95, 0.95, 0.9), Color(0.10, 0.22, 0.36))
	for x in [-8.0, 0.0, 8.0]:
		k.light(Vector3(x, 5.6, -1.4), Vector3(x, 0.8, -4.2), 11.0, 2.8, WARM, 60.0)
