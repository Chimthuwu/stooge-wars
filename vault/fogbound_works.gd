extends RefCounted
# Who lived in Fogbound: four timber houses you can go into, a boat yard behind the motel, and what
# people left behind on the way to the lake. extend() is the routes and pickups (read by vault_builder),
# build() the things themselves (called by fogbound_live as the map loads).

const PLANK := Color(0.42, 0.44, 0.43)
const WET := Color(0.20, 0.17, 0.15)
const LAMP := Color(1.0, 0.70, 0.36)
const HOMES := [[Vector3(-116.5, 0, 20), PI * 0.5], [Vector3(-116.5, 0, 45), PI * 0.5], [Vector3(116.5, 0, 22), -PI * 0.5], [Vector3(116.5, 0, 47), -PI * 0.5]]

static func extend(s) -> void:
	for i in HOMES.size():
		var at: Vector3 = HOMES[i][0]
		var side := signf(at.x)
		var lane := "l%d" % i
		s.node(lane, Vector3(side * 104.5, 0, at.z))
		s.node("h%d" % i, Vector3(side * 114.0, 0, at.z))
		s.chain([lane, "h%d" % i])
	s.chain(["w", "l0", "l1", "sw"])
	s.chain(["e", "l2", "l3", "se"])
	s.node("boats", Vector3(-54, 0, 18))
	s.chain(["rear", "boats"])
	s.pickups.append_array([
		{"pos": Vector3(-114, 0.8, 22), "kind": "shotgun", "fixed": true},
		{"pos": Vector3(-114, 0.8, 47), "kind": "health"},
		{"pos": Vector3(114, 0.8, 24), "kind": "health"},
		{"pos": Vector3(114, 0.8, 49), "kind": "nailer", "fixed": true},
		{"pos": Vector3(-61, 0.8, 21.4), "kind": "launcher", "fixed": true},
		{"pos": Vector3(65, 13.8, 47), "kind": "sniper", "fixed": true},
		{"pos": Vector3(0, 8.8, -79), "kind": "rail", "fixed": true},
		{"pos": Vector3(27, 0.9, 95), "kind": "glaive", "fixed": true},
		{"pos": Vector3(-20, 0.8, 24), "kind": "health"},
		{"pos": Vector3(-9, 0.8, -36), "kind": "health"},
		{"pos": Vector3(67, 0.8, 44), "kind": "health"},
		{"pos": Vector3(-102, 0.8, -62), "kind": "flak"}])

static func build(root: Node3D) -> void:
	var Yard = load("res://yard_kit.gd")
	var k = Yard.new(root, 1409, 0.75)
	for i in HOMES.size():
		_house(k, i)
	_boatyard(k)
	_left_behind(k)
	k.commit()

static func _house(k, i: int) -> void:
	var at: Vector3 = HOMES[i][0]
	k.at(at.x, 0, at.z, HOMES[i][1])       # local +z is the street
	var wall: Color = [Color(0.50, 0.53, 0.52), Color(0.44, 0.40, 0.34), Color(0.36, 0.46, 0.46), Color(0.55, 0.50, 0.42)][i]
	var trim := Color(0.70, 0.70, 0.64)
	var h := 3.4
	k.box("paint", Vector3(0, 0.03, 0), Vector3(12, 0.06, 10), Color(0.30, 0.20, 0.13), false)
	# Front with a door and two windows, back with a way out, blind ends with one window each.
	_wall(k, Vector3(0, 0, 4.9), 12.0, 0.0, [[-1.1, 1.1, 0.0, 2.7], [-4.6, -2.8, 1.0, 2.5], [2.8, 4.6, 1.0, 2.5]], wall, h, i != 1)
	_wall(k, Vector3(0, 0, -4.9), 12.0, PI, [[2.4, 4.4, 0.0, 2.6], [-3.6, -1.8, 1.1, 2.4]], wall, h, false)
	for s in [-1.0, 1.0]:
		_wall(k, Vector3(s * 5.9, 0, 0), 9.6, s * PI * 0.5, [[-0.9, 0.9, 1.1, 2.5]], wall, h, i == 2)
		# Roof and gables.
		k.box("metal", Vector3(0, h + 1.35, s * 2.75), Vector3(13.2, 0.22, 6.6), Color(0.23, 0.22, 0.24), true, Vector3(s * 0.46, 0, 0))
		for j in 9:
			var z := -4.4 + j * 1.1
			k.box("paint", Vector3(s * 5.9, h + (4.9 - absf(z)) * 0.24, z), Vector3(0.2, maxf(0.1, (4.9 - absf(z)) * 0.48), 1.1), wall * 0.92, false)
	k.box("paint", Vector3(0, h, 0), Vector3(11.8, 0.16, 9.8), Color(0.42, 0.38, 0.33))
	k.box("concrete", Vector3(-4.2, h + 2.2, -2.0), Vector3(1.1, 4.0, 1.1), Color(0.34, 0.20, 0.17))
	# Porch.
	for x in [-4.0, -1.5, 1.5, 4.0]:
		k.box("paint", Vector3(x, 1.45, 7.0), Vector3(0.18, 2.9, 0.18), trim)
	k.box("metal", Vector3(0, 2.98, 6.1), Vector3(9.4, 0.14, 2.6), Color(0.26, 0.24, 0.25), true, Vector3(0.1, 0, 0))
	for s in [-1.0, 1.0]:
		k.box("paint", Vector3(s * 2.75, 0.85, 7.0), Vector3(2.4, 0.1, 0.12), trim)
		for j in 6:
			k.box("paint", Vector3(s * (1.75 + j * 0.4), 0.45, 7.0), Vector3(0.06, 0.8, 0.06), trim * 0.9, false)
	k.box("glow", Vector3(1.7, 2.4, 5.12), Vector3(0.18, 0.26, 0.18), LAMP if i != 1 else Color(0.10, 0.08, 0.06), false)
	if i != 1:
		k.light(Vector3(1.4, 2.7, 6.2), Vector3(0.4, 0, 7.4), 9.0, 4.0, LAMP, 66.0)
	# One room and a kitchen.
	k.box("paint", Vector3(-2.6, h * 0.5, -2.8), Vector3(0.16, h, 4.0), Color(0.46, 0.42, 0.34))
	k.box("paint", Vector3(-4.2, 0.45, -4.3), Vector3(3.0, 0.9, 0.7), Color(0.40, 0.42, 0.38))
	k.box("metal", Vector3(-4.2, 0.92, -4.3), Vector3(3.0, 0.05, 0.74), Color(0.50, 0.50, 0.48), false)
	k.box("paint", Vector3(-5.3, 0.95, -2.9), Vector3(0.75, 1.9, 0.75), Color(0.74, 0.72, 0.66))
	k.table(Vector3(-3.6, 0, 2.6), Vector2(2.2, 1.1), 0.0)
	k.box("paint", Vector3(4.6, 0.45, 1.0), Vector3(1.0, 0.9, 2.4), [Color(0.34, 0.16, 0.14), Color(0.20, 0.26, 0.22), Color(0.36, 0.28, 0.14), Color(0.22, 0.22, 0.34)][i])
	k.box("paint", Vector3(5.1, 0.85, 1.0), Vector3(0.3, 0.9, 2.4), Color(0.26, 0.14, 0.12), false)
	k.box("paint", Vector3(3.0, 0.025 + 0.04, 1.0), Vector3(2.4, 0.02, 3.2), Color(0.36, 0.14, 0.13) if i % 2 else Color(0.16, 0.24, 0.30), false)
	k.box("paint", Vector3(0.6, 1.0, -4.5), Vector3(2.2, 2.0, 0.4), Color(0.28, 0.18, 0.11))
	for j in 14:
		k.box("paint", Vector3(-0.3 + j * 0.13, 1.35, -4.28), Vector3(0.09, 0.32, 0.08), [Color(0.45, 0.14, 0.12), Color(0.16, 0.26, 0.36), Color(0.50, 0.44, 0.30)][j % 3], false)
	var lit: Color = LAMP if i != 1 else Color(0.35, 0.55, 0.62)
	k.box("glow", Vector3(0, 3.1, 1.6), Vector3(0.34, 0.18, 0.34), lit, false)
	k.light(Vector3(0, 3.0, 1.6), Vector3(0, 0, 1.4), 9.0, 4.0 if i != 1 else 1.6, lit, 78.0)
	match i:
		0:   # Supper for four, set and not eaten.
			for sx in [-0.7, 0.7]:
				for sz in [-0.35, 0.35]:
					k.drum("paint", Vector3(-3.6 + sx, 0.79, 2.6 + sz), 0.13, 0.15, 0.02, Color(0.85, 0.84, 0.78), false, 12)
					_chair(k, Vector3(-3.6 + sx, 0, 2.6 + signf(sz) * 1.15), 0.0 if sz < 0 else PI)
		1:   # Every chair in the house faces the wall.
			for j in 4:
				_chair(k, Vector3(-4.6 + j * 0.0, 0, 0.2 + j * 0.0) + Vector3(j * 1.15, 0, 0), PI)
		2:   # The wallpaper has been counted on.
			for j in 60:
				k.box("paint", Vector3(5.77, 1.0 + (j / 12) * 0.34, -4.2 + (j % 12) * 0.16), Vector3(0.02, 0.22, 0.025), Color(0.05, 0.05, 0.06), false, Vector3(0.9 if j % 5 == 4 else 0.0, 0, 0))
			_chair(k, Vector3(4.6, 0, -3.2), PI * 0.5)
		3:   # Packed, and never gone.
			for j in 4:
				_case(k, Vector3(-0.6 + j * 0.62, 0, 3.9), 0.1 * j, j)
	k.at(0, 0, 0)

# A wall `long` along local x with openings [x0, x1, y0, y1]; boards outside, glass in the windows.
static func _wall(k, at: Vector3, long: float, yaw: float, holes: Array, col: Color, h: float, lit: bool) -> void:
	var was: Transform3D = k.frame
	k.frame = was * Transform3D(Basis(Vector3.UP, yaw), at)
	holes.sort_custom(func(a, b): return a[0] < b[0])
	var x := -long * 0.5
	for hole in holes + [[long * 0.5, long * 0.5, 0, 0]]:
		if hole[0] > x:
			k.box("paint", Vector3((x + hole[0]) * 0.5, h * 0.5, 0), Vector3(hole[0] - x, h, 0.2), col * 0.8)
			for j in 11:
				k.box("paint", Vector3((x + hole[0]) * 0.5, 0.18 + j * 0.3, 0.12), Vector3(hole[0] - x, 0.26, 0.07), col * (0.88 + 0.06 * ((j * 3 + int(x)) % 3)), false, Vector3(-0.09, 0, 0))
		if hole[1] > hole[0]:
			var mid: float = (hole[0] + hole[1]) * 0.5
			var wide: float = hole[1] - hole[0]
			k.box("paint", Vector3(mid, (hole[3] + h) * 0.5, 0), Vector3(wide, h - hole[3], 0.2), col * 0.85)
			for s in [-1.0, 1.0]:
				k.box("paint", Vector3(mid + s * wide * 0.5, (hole[2] + hole[3]) * 0.5, 0.06), Vector3(0.14, hole[3] - hole[2] + 0.2, 0.3), Color(0.66, 0.66, 0.60), false)
			k.box("paint", Vector3(mid, hole[3] + 0.06, 0.06), Vector3(wide + 0.3, 0.14, 0.32), Color(0.66, 0.66, 0.60), false)
			if hole[2] > 0.1:
				k.box("paint", Vector3(mid, hole[2] * 0.5, 0), Vector3(wide, hole[2], 0.2), col * 0.85)
				k.box("glow", Vector3(mid, (hole[2] + hole[3]) * 0.5, 0), Vector3(wide, hole[3] - hole[2], 0.05), LAMP * 0.62 if lit else Color(0.05, 0.08, 0.10), false)
				k._solid_box(Vector3(mid, (hole[2] + hole[3]) * 0.5, 0), Vector3(wide, hole[3] - hole[2], 0.08))
				k.box("paint", Vector3(mid, (hole[2] + hole[3]) * 0.5, 0.05), Vector3(0.07, hole[3] - hole[2], 0.08), Color(0.62, 0.62, 0.56), false)
				k.box("paint", Vector3(mid, (hole[2] + hole[3]) * 0.5, 0.05), Vector3(wide, 0.07, 0.08), Color(0.62, 0.62, 0.56), false)
		x = hole[1]
	k.frame = was

static func _chair(k, at: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var t := Vector3(0, yaw, 0)
	k.box("paint", at + Vector3(0, 0.45, 0), Vector3(0.44, 0.05, 0.44), WET * 1.8, false, t)
	k.box("paint", at + b * Vector3(0, 0.8, -0.2), Vector3(0.44, 0.6, 0.05), WET * 1.7, false, t)
	for sx in [-0.18, 0.18]:
		for sz in [-0.18, 0.18]:
			k.box("paint", at + b * Vector3(sx, 0.22, sz), Vector3(0.05, 0.44, 0.05), WET * 1.5, false, t)

static func _case(k, at: Vector3, yaw: float, kind: int) -> void:
	var t := Vector3(0, yaw, 0)
	k.box("paint", at + Vector3(0, 0.27, 0), Vector3(0.24, 0.5, 0.72), [Color(0.30, 0.17, 0.10), Color(0.14, 0.18, 0.22), Color(0.36, 0.28, 0.18), Color(0.24, 0.10, 0.10)][kind % 4], false, t)
	k.box("metal", at + Vector3(0, 0.56, 0), Vector3(0.05, 0.05, 0.2), Color(0.35, 0.32, 0.25), false, t)
	for z in [-0.2, 0.2]:
		k.box("paint", at + Vector3(0, 0.27, 0) + Basis(Vector3.UP, yaw) * Vector3(0, 0, z), Vector3(0.26, 0.52, 0.05), Color(0.12, 0.08, 0.06), false, t)

# A hull drawn as ribs of planks from bow to stern, sitting on `at` at its keel.
static func _boat(k, long: float, beam: float, deep: float, col: Color, over := false) -> void:
	var n := 10
	var up := -1.0 if over else 1.0
	var lift := deep if over else 0.0
	for i in n:
		var a := float(i) / n
		var b := float(i + 1) / n
		var wa := beam * 0.5 * sqrt(maxf(0.02, sin(PI * (0.06 + 0.72 * a))))
		var wb := beam * 0.5 * sqrt(maxf(0.02, sin(PI * (0.06 + 0.72 * b))))
		var mid := (a + b) * 0.5
		var w := (wa + wb) * 0.5
		var x := (0.5 - mid) * long
		var rise := deep * (1.0 + 0.5 * pow(1.0 - mid, 3.0))
		for s in [-1.0, 1.0]:
			for row in 3:
				var out: float = w * [0.45, 0.8, 0.98][row]
				k.box("paint", Vector3(x, lift + up * rise * (0.18 + row * 0.31), s * out), Vector3(long / n + 0.04, rise * 0.36, 0.07), col * (0.9 + 0.08 * ((i + row) % 2)), false, Vector3(up * s * [0.95, 0.45, 0.12][row], 0, 0))
		k.box("paint", Vector3(x, lift + up * 0.06, 0), Vector3(long / n + 0.04, 0.12, w * 0.9), col * 0.7, false)
	k._solid_box(Vector3(0, deep * 0.5, 0), Vector3(long * 0.9, deep, beam * 0.85))

static func _boatyard(k) -> void:
	# A trawler on the cradle, planks off her side.
	k.at(-62, 1.0, 27.4, 0.06)
	_boat(k, 13.0, 4.2, 2.3, Color(0.20, 0.30, 0.33))
	k.box("paint", Vector3(-2.6, 3.3, 0), Vector3(3.0, 2.2, 2.3), Color(0.62, 0.60, 0.54))
	k.box("paint", Vector3(-2.6, 4.5, 0), Vector3(3.6, 0.2, 2.8), Color(0.34, 0.14, 0.12), false)
	k.box("paint", Vector3(-1.08, 3.7, 0), Vector3(0.05, 0.7, 1.7), Color(0.05, 0.07, 0.09), false)
	k.tube("metal", Vector3(1.4, 2.2, 0), Vector3(1.4, 7.4, 0), 0.09, WET * 2.0, false, 8)
	k.sling(Vector3(1.4, 7.2, 0), Vector3(6.4, 3.4, 0), 0.4, 0.03)
	k.sling(Vector3(1.4, 7.2, 0), Vector3(-6.2, 2.6, 0), 0.5, 0.03)
	k.sign_board("PATIENCE", Vector3(4.2, 1.9, -1.66), PI, 0.42, Color(0.75, 0.74, 0.66), Color(0.14, 0.20, 0.22))
	k.at(-62, 0, 27.4, 0.06)
	for x in [-4.0, 0.0, 4.0]:
		k.box("paint", Vector3(x, 0.5, 0), Vector3(0.4, 1.0, 3.6), WET * 1.5)
		for s in [-1.0, 1.0]:
			k.box("paint", Vector3(x, 1.2, s * 2.1), Vector3(0.2, 2.4, 0.2), WET * 1.4, true, Vector3(s * 0.2, 0, 0))
	k.light(Vector3(-55, 6.0, 20.0), Vector3(-61, 1, 26), 17.0, 6.0, LAMP, 58.0)
	k.at(-55, 0, 19.6)
	k.box("paint", Vector3(0, 3.0, 0), Vector3(0.2, 6.0, 0.2), WET * 1.4)
	k.box("glow", Vector3(0, 6.0, 0.1), Vector3(0.3, 0.24, 0.3), LAMP, false)
	# Dinghies turned over for a winter that did not end.
	for i in 3:
		k.at(-45.0 + i * 3.4, 0, 29.6, PI * 0.5 + 0.08 * i)
		_boat(k, 4.4, 1.7, 0.75, [Color(0.46, 0.18, 0.14), Color(0.52, 0.52, 0.46), Color(0.18, 0.32, 0.36)][i], true)
	# Nets hung to dry between posts, floats still on them.
	for i in 3:
		k.at(-32.0 + i * 5.0, 0, 29.0)
		for x in [-2.0, 2.0]:
			k.box("paint", Vector3(x, 1.3, 0), Vector3(0.14, 2.6, 0.14), WET * 1.5)
		k.tube("paint", Vector3(-2, 2.5, 0), Vector3(2, 2.5, 0), 0.05, WET * 1.6, false, 6)
		for j in 11:
			k.tube("paint", Vector3(-1.9 + j * 0.38, 2.5, 0), Vector3(-1.7 + j * 0.34, 0.5 + 0.2 * sin(j * 1.7), 0.12), 0.012, Color(0.34, 0.36, 0.28), false, 3)
			if j < 6:
				k.tube("paint", Vector3(-1.9, 2.3 - j * 0.3, 0.02 * j), Vector3(1.9, 2.3 - j * 0.3, 0.02 * j), 0.012, Color(0.34, 0.36, 0.28), false, 3)
		for j in 5:
			k.drum("paint", Vector3(-1.6 + j * 0.8, 0.5, 0.14), 0.11, 0.11, 0.16, Color(0.55, 0.24, 0.10), false, 8)
	k.at(0, 0, 0)
	for i in 4:
		k.pallet(Vector3(-39.0 + i * 1.5, 0, 20.5), 2, 0.1 * i)
	k.workbench(Vector3(-67.0, 0, 21.0), 0.0)

static func _left_behind(k) -> void:
	# At the bus stop: luggage in a line, every piece turned to the lake.
	for i in 9:
		_case(k, Vector3(-60.4 + i * 1.05, 0, 9.2), PI * 0.5, i)
	# At the end of the pier: shoes, in pairs, toes to the water. A child's pair last.
	for i in 11:
		for s in [-0.09, 0.09]:
			var small := 0.6 if i == 10 else 1.0
			k.box("paint", Vector3(20.4 + i * 1.25 + s, 0.22 + 0.05 * small, 96.4), Vector3(0.11, 0.10, 0.29) * small, [Color(0.10, 0.08, 0.07), Color(0.24, 0.13, 0.08), Color(0.36, 0.10, 0.10)][i % 3], false)
			k.box("paint", Vector3(20.4 + i * 1.25 + s, 0.22 + 0.13 * small, 96.3), Vector3(0.10, 0.10, 0.12) * small, [Color(0.10, 0.08, 0.07), Color(0.24, 0.13, 0.08), Color(0.36, 0.10, 0.10)][i % 3], false)
	# Chairs on the promenade, in rows, facing the same way.
	for row in 2:
		for i in 7:
			_chair(k, Vector3(-14.0 + i * 1.3, 0, 78.0 + row * 1.6), 0.0)
	# A telephone box with its light still on and the receiver hanging.
	k.at(-47.5, 0, 14.2, PI)
	for x in [-0.5, 0.5]:
		for z in [-0.5, 0.5]:
			k.box("metal", Vector3(x, 1.25, z), Vector3(0.08, 2.5, 0.08), Color(0.36, 0.09, 0.08), false)
	k.box("metal", Vector3(0, 2.55, 0), Vector3(1.2, 0.22, 1.2), Color(0.36, 0.09, 0.08), false)
	k.box("metal", Vector3(0, 1.25, -0.5), Vector3(1.0, 2.5, 0.05), Color(0.30, 0.08, 0.07), false)
	k.box("glow", Vector3(0, 2.4, 0), Vector3(0.6, 0.05, 0.6), Color(0.95, 0.92, 0.75), false)
	k.box("metal", Vector3(0, 1.5, -0.4), Vector3(0.36, 0.6, 0.18), Color(0.08, 0.08, 0.09), false)
	k.tube("metal", Vector3(0.14, 1.35, -0.3), Vector3(0.26, 0.55, -0.2), 0.015, Color(0.1, 0.1, 0.1), false, 4)
	k.box("paint", Vector3(0.27, 0.46, -0.2), Vector3(0.07, 0.24, 0.07), Color(0.06, 0.06, 0.07), false)
	k._solid_box(Vector3(0, 1.3, 0), Vector3(1.1, 2.6, 1.1))
	k.light(Vector3(0, 2.3, 0.2), Vector3(0, 0, 0.6), 6.0, 3.0, Color(0.95, 0.92, 0.75), 60.0)
	k.at(0, 0, 0)
