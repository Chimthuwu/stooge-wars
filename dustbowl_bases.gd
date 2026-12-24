extends RefCounted
# Who holds each end of the Divide. The two compounds are one building twice; this is what makes them
# two sides. West, the Basin Water Company: numbered, painted, filed. East, the Saltmen: whoever came
# out of the dry lake, living in what they took. (u, v) is the base's own floor, u toward the middle.
const Kit := preload("res://yard_kit.gd")
const Dust := preload("res://dustbowl_divide.gd")
const Graffiti := preload("res://graffiti.gd")
const TEAL := Color(0.18, 0.42, 0.44)
const CREAM := Color(0.80, 0.74, 0.60)
const BLOOD := Color(0.55, 0.17, 0.10)
const BONE := Color(0.84, 0.79, 0.66)

static func build(root: Node3D, _site) -> void:
	var k := Kit.new(root, 7171, 0.95)
	_company(k, root)
	_saltmen(k, root)
	k.commit()

static func _p(b: int, u: float, y: float, v: float) -> Vector3:
	return Dust._w(b, u, v, y)

# The yaw that faces (du, dv) in base coordinates.
static func _face(b: int, du: float, dv: float) -> float:
	return atan2(Dust._bs(b) * du, dv)

# Both halls have the same dark ceiling: hung lamps, each with its own pool.
static func _lamps(k, b: int, col: Color, spots: Array) -> void:
	for s: Array in spots:
		var top: float = s[2]
		k.tube("paint", _p(b, s[0], top, s[1]), _p(b, s[0], top - 1.4, s[1]), 0.02, Kit.DARK, false, 4)
		k.drum("metal", _p(b, s[0], top - 1.62, s[1]), 0.42, 0.1, 0.24, Kit.DARK, false, 12)
		k.box("glow", _p(b, s[0], top - 1.66, s[1]), Vector3(0.24, 0.08, 0.24), col, false)
		k.light(_p(b, s[0], top - 1.7, s[1]), _p(b, s[0], 0, s[1]), 12.0, 8.0, col, 68.0)

static func _bunk(k, b: int, u: float, v: float, frame_col: Color, cloth: Color) -> void:
	for y in [0.45, 1.65]:
		k.box("metal", _p(b, u, y, v), Vector3(0.95, 0.07, 2.05), frame_col, false)
		k.box("paint", _p(b, u, y + 0.13, v), Vector3(0.88, 0.2, 1.95), cloth, false)
		k.box("paint", _p(b, u, y + 0.27, v - 0.72), Vector3(0.6, 0.12, 0.38), CREAM, false)
	for du in [-0.45, 0.45]:
		for dv in [-1.0, 1.0]:
			k.box("metal", _p(b, u + du, 1.0, v + dv), Vector3(0.06, 2.0, 0.06), frame_col, false)
	k._solid_box(_p(b, u, 0.95, v), Vector3(0.95, 1.9, 2.05))

static func _locker_row(k, b: int, u: float, v: float, n: int, col: Color) -> void:
	for i in n:
		k.box("plate", _p(b, u + i * 0.62, 1.0, v), Vector3(0.58, 2.0, 0.5), col * (0.92 + 0.08 * (i % 3)))
		k.box("paint", _p(b, u + i * 0.62, 1.7, v + (0.27 if v < 0 else -0.27)), Vector3(0.3, 0.12, 0.02), Kit.DARK, false)

# ------------------------------------------------------------------ west

static func _company(k, root: Node3D) -> void:
	k.at(0, 0, 0)
	var b := 0
	# Dado, floor and stencils: somebody signs for the paint here.
	for w in [[-37.0, 5.0, -37.95], [-26.0, -20.0, -23.05], [-14.0, -8.0, -23.05], [-4.0, 5.0, -23.05]]:
		if w[2] > -30.0:
			k.box("paint", _p(b, (w[0] + w[1]) * 0.5, 0.75, w[2]), Vector3(w[1] - w[0], 1.5, 0.04), TEAL, false)
			k.box("paint", _p(b, (w[0] + w[1]) * 0.5, 1.56, w[2]), Vector3(w[1] - w[0], 0.1, 0.05), CREAM, false)
	k.box("paint", _p(b, 4.97, 0.75, -34.5), Vector3(0.04, 1.5, 9.0), TEAL, false)
	k.box("paint", _p(b, -36.97, 0.75, -32.0), Vector3(0.04, 1.5, 17.0), TEAL, false)
	k.sign_board("BASIN  WATER  COMPANY", _p(b, -17.0, 4.6, -23.1), PI, 0.62, CREAM, TEAL * 0.8)
	k.sign_board("BASIN  WATER  COMPANY", _p(b, 43.2, 5.6, -26.0), PI * 0.5, 1.5, CREAM, TEAL * 0.8)
	k.sign_board("PUMP ROOM 1    PAY OFFICE    BARRACKS", _p(b, -17.0, 5.6, -21.9), 0.0, 0.42, CREAM, TEAL * 0.8)
	# The operations table: the whole Divide in a tray of sand, both bases marked.
	var c := Vector2(-6.2, -30.0)
	k.box("paint", _p(b, c.x, 0.45, c.y), Vector3(4.2, 0.9, 2.4), Kit.WOOD)
	k.box("paint", _p(b, c.x, 0.95, c.y), Vector3(4.4, 0.12, 2.6), Kit.WOOD * 0.7, false)
	k.box("paint", _p(b, c.x, 1.02, c.y), Vector3(4.1, 0.06, 2.3), Kit.SAND * 0.8, false)
	k.box("paint", _p(b, c.x, 1.06, c.y), Vector3(0.28, 0.02, 2.3), Color(0.35, 0.24, 0.16), false)
	k.box("paint", _p(b, c.x, 1.12, c.y + 0.1), Vector3(0.5, 0.12, 0.1), Kit.CONC, false)
	for q in [[-1.7, 0.0, TEAL], [1.7, 0.0, BLOOD], [-0.9, -0.8, TEAL], [0.7, 0.7, BLOOD], [0.4, -0.6, BLOOD]]:
		k.drum("paint", _p(b, c.x + q[0], 1.05, c.y + q[1]), 0.07, 0.03, 0.22, q[2], false, 8)
	k.person("work", _p(b, c.x - 0.6, 0, c.y - 1.9), 0.0)
	k.person("idle", _p(b, c.x + 1.0, 0, c.y + 1.9), PI)
	# Radio desk by the window, files behind it.
	k.table(_p(b, -23.2, 0, -24.0), Vector2(2.8, 0.8), 0.0, Kit.STEEL)
	k.box("metal", _p(b, -23.6, 1.06, -23.9), Vector3(0.9, 0.5, 0.45), Color(0.24, 0.30, 0.26), false)
	for i in 3:
		k.box("glow", _p(b, -23.85 + i * 0.25, 1.12, -24.14), Vector3(0.08, 0.08, 0.02), [Color(1.0, 0.7, 0.3), Color(0.4, 1.0, 0.5)][i % 2], false)
	k.person("work", _p(b, -23.4, 0, -25.1), 0.0)
	_locker_row(k, b, -36.4, -23.4, 5, TEAL)
	_bunk(k, b, -36.3, -31.0, Kit.STEEL, Color(0.42, 0.48, 0.42))
	_bunk(k, b, -36.3, -33.8, Kit.STEEL, Color(0.42, 0.48, 0.42))
	k.sign_board("SHIFT  6 - 14    MIND THE METER", _p(b, 4.9, 2.5, -34.5), -PI * 0.5, 0.26, CREAM, TEAL * 0.8)
	k.tank(_p(b, 3.0, 0, -36.4), 1.0, 2.6, TEAL, "")
	_lamps(k, b, Color(1.0, 0.86, 0.62), [[-31.0, -30.0, 6.6], [-19.0, -27.5, 6.6], [-6.2, -30.0, 6.6]])
	# The armoury: racks with every gun in its slot, a counter, and a book to sign.
	for i in 3:
		var u := -9.0 + i * 3.6
		k.box("plate", _p(b, u, 1.2, 41.6), Vector3(3.2, 2.4, 0.3), TEAL * 0.9)
		for j in 7:
			k.box("metal", _p(b, u - 1.25 + j * 0.42, 1.15, 41.36), Vector3(0.09, 1.25, 0.14), Kit.DARK, false)
			k.box("paint", _p(b, u - 1.25 + j * 0.42, 0.62, 41.34), Vector3(0.1, 0.4, 0.18), Kit.WOOD * 0.8, false)
		k.box("paint", _p(b, u, 2.5, 41.4), Vector3(2.6, 0.2, 0.05), CREAM, false)
	k.box("paint", _p(b, 5.6, 0.55, 33.0), Vector3(0.8, 1.1, 4.4), Kit.WOOD)
	k.box("paint", _p(b, 5.5, 1.14, 32.4), Vector3(0.4, 0.05, 0.55), CREAM, false)
	k.person("work", _p(b, 6.8, 0, 33.0), _face(b, -1, 0))
	for i in 3:
		k.pallet(_p(b, -17.6, 0, 28.0 + i * 1.7), 2)
	k.sign_board("ARMOURY    SIGN FOR IT", _p(b, -4.5, 4.3, 23.4), PI, 0.4, CREAM, TEAL * 0.8)
	_lamps(k, b, Color(1.0, 0.86, 0.62), [[-12.0, 33.5, 5.0], [0.0, 33.5, 5.0]])
	# In the yard: stacked pipe, a bowser, and the water they are paid for.
	k.pipes(_p(b, -8.0, 0, 38.8 - 58.0), 6.0, 4, 0.28, TEAL)
	k.tank(_p(b, 14.4, 0, 38.0), 2.0, 5.6, CREAM, "WATER")
	k.bench(_p(b, 14.6, 0, 33.6), PI, 2)
	k.person("walk", _p(b, 38.6, 0, -14), 0.0, _p(b, 38.6, 0, -34), 1.0)

# ------------------------------------------------------------------ east

static func _skull(k, at: Vector3, yaw: float, size := 1.0) -> void:
	var t := Basis(Vector3.UP, yaw)
	k.box("paint", at, Vector3(0.42, 0.40, 0.5) * size, BONE, false, Vector3(0, yaw, 0))
	k.box("paint", at + t * Vector3(0, -0.24, 0.3) * size, Vector3(0.24, 0.22, 0.46) * size, BONE * 0.95, false, Vector3(0.25, yaw, 0))
	for s in [-1.0, 1.0]:
		k.box("paint", at + t * Vector3(s * 0.13, 0.02, 0.25) * size, Vector3(0.12, 0.12, 0.05) * size, Color(0.08, 0.05, 0.04), false, Vector3(0, yaw, 0))
		k.tube("paint", at + t * Vector3(s * 0.2, 0.14, 0) * size, at + t * Vector3(s * 0.75, 0.3, 0.08) * size, 0.055 * size, BONE * 0.8, false, 6)
		k.tube("paint", at + t * Vector3(s * 0.75, 0.3, 0.08) * size, at + t * Vector3(s * 0.95, 0.66, 0.12) * size, 0.03 * size, BONE * 0.7, false, 5)

static func _saltmen(k, root: Node3D) -> void:
	k.at(0, 0, 0)
	var b := 1
	# Car doors, road signs and sheet bolted to the front wall and over the gate.
	var rng: RandomNumberGenerator = k.rng
	for side in [-1.0, 1.0]:
		for i in 9:
			var v: float = side * (14.5 + i * 3.1)
			var col: Color = [Kit.RUST, Color(0.36, 0.40, 0.40), BLOOD, Color(0.62, 0.50, 0.24), Color(0.28, 0.34, 0.30)][rng.randi() % 5]
			k.box("plate", _p(b, 43.2, rng.randf_range(1.6, 4.6), v), Vector3(0.14, rng.randf_range(1.6, 3.4), rng.randf_range(1.8, 3.4)), col, false, Vector3(rng.randf_range(-0.12, 0.12), 0, 0))
		_skull(k, _p(b, 45.8, 5.6, side * 10.8), _face(b, 1, 0), 2.2)
	_skull(k, _p(b, 44.4, 11.6, 0), _face(b, 1, 0), 3.4)
	Graffiti.spray(root, "piece_skullfuck", _p(b, 41.0, 3.4, -28.0), Vector3(1, 0, 0), Vector2(8.0, 3.4), Vector3.UP, 0.12)
	k.sign_board("NO  WATER  NO  GOD", _p(b, -17.0, 5.6, -21.9), 0.0, 0.6, BONE, BLOOD * 0.7)
	# The hall: one long table made of doors, the chief's chair, and what they brought home.
	for i in 3:
		k.box("paint", _p(b, -9.6 + i * 2.3, 0.78, -30.0 + 0.1 * (i % 2)), Vector3(2.2, 0.1, 1.3), [Kit.WOOD, Color(0.40, 0.46, 0.44), Kit.WOOD * 0.7][i], false, Vector3(0, 0.04 * (i - 1), 0))
		k.drum("metal", _p(b, -9.6 + i * 2.3, 0, -30.0), 0.32, 0.32, 0.74, Kit.RUST, false, 12)
		k.tyres(_p(b, -9.8 + i * 2.3, 0, -28.3), 2)
	k._solid_box(_p(b, -7.3, 0.42, -30.0), Vector3(6.8, 0.84, 1.3))
	k.box("metal", _p(b, 2.6, 0.5, -33.6), Vector3(1.5, 1.0, 1.4), BLOOD * 0.8)
	k.box("metal", _p(b, 3.4, 1.7, -33.6), Vector3(0.3, 2.6, 1.6), BLOOD * 0.7)
	_skull(k, _p(b, 3.2, 3.3, -33.6), _face(b, -1, 0), 1.3)
	for s in [-1.0, 1.0]:
		k.tube("metal", _p(b, 3.4, 1.0, -33.6 + s * 0.8), _p(b, 3.6, 3.4, -33.6 + s * 1.5), 0.07, Kit.RUST, false, 6)
	k.person("idle", _p(b, 0.6, 0, -34.6), _face(b, -1, 0.3))
	k.person("smoke", _p(b, -13.0, 0, -31.4), _face(b, 1, 0.2))
	# Hammocks slung from the pillars, a fire in half a drum, a heap of other people's luggage.
	for q in [[-35.6, -33.2, -29.4], [-33.6, -33.4, -29.6]]:
		for v in [q[1], q[2]]:
			k.tube("paint", _p(b, q[0], 0, v), _p(b, q[0], 2.0, v), 0.07, Kit.WOOD * 0.7, false, 6)
		for i in 6:
			var a := i / 6.0
			var y := 1.7 - sin((a + 0.083) * PI) * 1.0
			k.box("paint", _p(b, q[0], y, lerpf(q[1], q[2], a + 0.083)), Vector3(0.9, 0.05, 0.68), [BLOOD, Kit.CANVAS][i % 2] * 0.9, false, Vector3(-cos((a + 0.083) * PI) * 0.75, 0, 0))
	k.brazier(_p(b, -18.0, 0, -34.8))
	for i in 9:
		k.box("paint", _p(b, -24.6 + rng.randf_range(-1.2, 1.2), 0.2 + 0.32 * (i / 4), -24.5 + rng.randf_range(-0.6, 0.6)), Vector3(0.8, 0.3, 0.5), [Kit.WOOD * 0.7, Color(0.30, 0.18, 0.14), Kit.CANVAS * 0.8, Color(0.20, 0.28, 0.34)][i % 4], false, Vector3(0, rng.randf() * TAU, 0.1))
	k._solid_box(_p(b, -24.6, 0.45, -24.5), Vector3(2.8, 0.9, 1.7))
	# Tallies scratched on the wall, one for every tanker.
	for i in 34:
		k.box("paint", _p(b, 4.94, 1.3 + 0.62 * (i / 12), -31.6 - (i % 12) * 0.26), Vector3(0.03, 0.46, 0.05), BONE, false, Vector3(0.9 if i % 6 == 5 else 0.0, 0, 0))
	_lamps(k, b, Color(1.0, 0.50, 0.24), [[-31.0, -30.0, 6.6], [-18.0, -28.0, 6.6], [-5.0, -31.0, 6.6]])
	# The armoury: a cage of loose iron, and a workbench where they make it worse.
	for i in 3:
		k.workbench(_p(b, -9.5 + i * 3.2, 0, 41.2), PI)
	for i in 16:
		k.tube("metal", _p(b, -11.0 + i * 0.6, 1.5, 41.9), _p(b, -11.2 + i * 0.6 + rng.randf_range(-0.3, 0.3), 2.9, 41.7), 0.05, [Kit.DARK, Kit.RUST][i % 2], false, 5)
	for q in [[-17.2, 29.0], [-17.0, 32.0], [7.6, 28.0]]:
		k.drums(_p(b, q[0], 0, q[1]), 4)
	k.person("work", _p(b, -6.3, 0, 40.0), 0.0)
	Graffiti.spray(root, "old_hellman", _p(b, 8.98, 2.4, 34.0), Vector3(1, 0, 0), Vector2(5.0, 2.4), Vector3.UP, 0.06)
	_lamps(k, b, Color(1.0, 0.50, 0.24), [[-12.0, 33.5, 5.0], [0.0, 33.5, 5.0]])
	# In the yard: a wrecked Company tanker they will not move, a fire, and the totem.
	k.tube("metal", _p(b, 12.0, 1.7, 35.6), _p(b, 15.4, 1.7, 39.8), 1.4, TEAL * 0.8, true, 18)
	for q in [[13.0, 38.4], [15.4, 37.0]]:
		k.tyres(_p(b, q[0], 0, q[1]), 1)
	k.brazier(_p(b, 38.2, 0, -31.0))
	k.person("idle", _p(b, 37.2, 0, -32.2), _face(b, 0.6, 1))
	k.tube("paint", _p(b, 36.0, 0, 30.5), _p(b, 36.0, 6.4, 30.5), 0.16, Kit.WOOD * 0.7, true, 7)
	for i in 3:
		_skull(k, _p(b, 36.0, 3.2 + i * 1.3, 30.5), _face(b, 1.0 if i != 1 else 0.2, -0.4), 1.5 - i * 0.2)
