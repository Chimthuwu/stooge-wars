extends RefCounted
# What the drained lock is for: a grounded barge under repair, silt being dug out, settling tanks,
# the pipe yard, and stairs from the chamber floor to the banks. All of it stands off the crossings,
# the pump house doors and the foot graph.
const Kit := preload("res://yard_kit.gd")
const Graffiti := preload("res://graffiti.gd")
const FLOOR := -10.0
const SILT := Color(0.36, 0.33, 0.28)

static func build(root: Node3D, s) -> void:
	var k := Kit.new(root, 9090, 0.62)
	_slip(k)
	_settling(k)
	_pipe_yard(k)
	_desilting(k)
	_gate_leaf(k)
	_power(k)
	_banks(k)
	_stairs(k)
	_galleries(k)
	_gate_leaks(k, root)
	k.commit()
	s.ramps.append_array(k.ramps)
	# On the walls of the chamber and the backs of the pump houses, where the crews get bored.
	for g: Array in [["piece_hellman", Vector3(-159.97, -7.2, -108), Vector3.RIGHT, Vector2(8, 3.4)], ["old_dixon", Vector3(159.97, -7.0, 112), Vector3.LEFT, Vector2(8, 3.4)]]:
		Graffiti.spray(root, g[0], g[1], g[2], g[3], Vector3.UP, 0.05)

# North-west: the barge on her blocks with the travelling crane over her.
static func _slip(k) -> void:
	k.at(-116, FLOOR, -116)
	k.barge(Vector3.ZERO, "MARGUERITE")
	k.gantry(Vector3(-6, 0, 0), 15.0, 13.0, false)
	for s in [-1.0, 1.0]:
		k.box("metal", Vector3(0, 0.06, s * 7.5), Vector3(56, 0.12, 0.22), Kit.STEEL, false)
	k.flood(Vector3(-20, 0, 12), 0.5)
	k.flood(Vector3(20, 0, 12), -0.5)
	k.workbench(Vector3(2, 0, -11.5))
	k.person("work", Vector3(2, 0, -10.6), 0.0)
	k.pallet(Vector3(6, 0, -11.4), 3, 0.2)
	k.pallet(Vector3(8, 0, -11.2), 2, 0.1)
	k.reel(Vector3(-9, 0, -11), 1.0, 0.3)
	k.person("work", Vector3(-3, 0, 6.2), 0.0)
	k.box("paint", Vector3(-3, 1.6, 5.02), Vector3(3.0, 1.2, 0.06), Kit.YELLOW * 0.8, false)
	k.person("idle", Vector3(11, 0, 9.6), 0.4)
	k.brazier(Vector3(12, 0, 10.6))
	k.bench(Vector3(12, 0, 12.2), 0.0, 2)
	k.person("walk", Vector3(-24, 0, 10.4), 0.0, Vector3(8, 0, 9.4), 1.0)

# North-east: three settling tanks, the pipes that feed them and the men who test the water.
static func _settling(k) -> void:
	k.at(98, FLOOR, -118)
	for i in 3:
		k.settler(Vector3(-27 + i * 27, 0, 0), 9.5)
		k.tube("metal", Vector3(-27 + i * 27, 0.7, -9.8), Vector3(-27 + i * 27, 0.7, -19), 0.5, Kit.RUST, true, 12)
		k.tube("metal", Vector3(-27 + i * 27, 0.7, -19), Vector3(-27 + i * 27, 5.0, -19), 0.5, Kit.RUST, true, 12)
	k.tube("metal", Vector3(-38, 5.0, -19), Vector3(38, 5.0, -19), 0.65, Kit.RUST * 0.9, true, 12)
	for x in [-38.0, 38.0]:
		k.tube("metal", Vector3(x, 5.0, -19), Vector3(x, 5.0, -31.6), 0.65, Kit.RUST * 0.9, true, 12)
		k.drum("metal", Vector3(x, 0, -19), 0.3, 0.3, 4.6, Kit.DARK)
	k.cabin(Vector3(12, 0, 17), 0.0, Color(0.42, 0.55, 0.56), "WATER QUALITY")
	k.table(Vector3(3, 0, 16.5), Vector2(2.0, 0.8))
	for i in 6:
		k.drum("glow" if i == 2 else "paint", Vector3(2.3 + i * 0.27, 0.79, 16.5), 0.06, 0.06, 0.22, [Color(0.25, 0.5, 0.4), Kit.WOOD, Color(0.35, 0.85, 0.5)][i % 3], false, 8)
	k.person("work", Vector3(3, 0, 17.4), 0.0)
	k.person("walk", Vector3(-13.5, 0, -12), 0.0, Vector3(-13.5, 0, 13), 0.9)
	k.flood(Vector3(-13.5, 0, -17), PI)
	k.flood(Vector3(25, 0, 14), 0.4)
	k.drums(Vector3(20, 0, 15), 6)

# South-west: culvert sections waiting to go in. The three in line make a covered run.
static func _pipe_yard(k) -> void:
	k.at(-92, FLOOR, 112)
	for i in 3:
		k.culvert(Vector3(-22 + i * 5.3, 0, 0), 0.0)
	k.culvert(Vector3(2, 0, 9), 0.9)
	k.culvert(Vector3(-32, 0, 15), PI * 0.5 + 0.1)
	k.culvert(Vector3(14, 0, -4), PI * 0.5)
	k.culvert(Vector3(19, 0, -4), PI * 0.5 + 0.06)
	k.pipes(Vector3(-4, 0, 21), 14.0, 5, 0.45, Kit.RUST)
	k.pipes(Vector3(-24, 0, -14), 12.0, 4, 0.55, Color(0.25, 0.38, 0.42))
	k.digger(Vector3(10, 0, 15), 0.4)
	k.container(Vector3(32, 0, 14), 0.2, Color(0.30, 0.42, 0.50), true)
	k.container(Vector3(34, 0, -10), PI * 0.5, Color(0.52, 0.25, 0.17))
	k.forklift(Vector3(26, 0, 3), 2.4)
	k.barrier(Vector3(-42, 0, -20), Vector3(-30, 0, -20))
	k.barrier(Vector3(-10, 0, -20), Vector3(6, 0, -20))
	k.flood(Vector3(-36, 0, -8), -2.4)
	k.flood(Vector3(24, 0, 24), 0.7)
	k.sign_board("CULVERT STORE   KEEP CLEAR OF ROLLING PIPE", Vector3(-10, 0.62, -20.45), PI, 0.24, Kit.YELLOW)
	k.person("work", Vector3(-4, 0, 17.4), PI)
	k.person("walk", Vector3(-24, 0, 5), 0.0, Vector3(-8, 0, 5), 0.9)
	k.person("phone", Vector3(28, 0, 8), 1.2)

# South-east: what the river left behind, and the plant that takes it away.
static func _desilting(k) -> void:
	k.at(92, FLOOR, 114)
	k.heap(Vector3(34, 0, 14), 12.0, 5.6, SILT, 1.4)
	k.heap(Vector3(10, 0, 20), 9.0, 4.0, SILT * 0.92, 1.3)
	k.heap(Vector3(46, 0, -4), 8.0, 3.2, SILT * 1.05)
	k.digger(Vector3(22, 0, 3), PI + 0.5)
	k.dumper(Vector3(8, 0, -3), 0.1, Kit.YELLOW, SILT)
	k.dumper(Vector3(-32, 0, 12), PI * 0.5, Kit.YELLOW, Color(0, 0, 0, 0))
	k.conveyor(Vector3(-4, 0.8, 16), Vector3(-19, 6.0, 16), Kit.RUST, SILT)
	k.heap(Vector3(-21, 0, 16), 6.0, 3.6, SILT * 1.1)
	# Things that came up with it: a car, a safe, tyres, a buoy, a shopping trolley's worth of bottles.
	k.box("metal", Vector3(22, 0.65, -14), Vector3(4.2, 0.8, 1.7), Kit.RUST * 0.8, true, Vector3(0.06, 0.3, 0.08))
	k.box("metal", Vector3(22.3, 1.25, -14.1), Vector3(2.0, 0.6, 1.5), Kit.RUST * 0.65, false, Vector3(0.06, 0.3, 0.08))
	k.box("metal", Vector3(27, 0.55, -15), Vector3(1.0, 1.1, 0.9), Kit.DARK, true, Vector3(0.1, 0.8, 0.1))
	k.drum("metal", Vector3(30, 0, -13.5), 0.9, 0.9, 1.3, Color(0.62, 0.20, 0.13), true, 14)
	k.drum("metal", Vector3(30, 1.3, -13.5), 0.8, 0.1, 1.5, Color(0.62, 0.20, 0.13), false, 14)
	k.tyres(Vector3(18, 0, -16), 3)
	k.tyres(Vector3(19.4, 0, -16.3), 2)
	k.sign_board("LOST PROPERTY", Vector3(24.5, 1.9, -17), PI, 0.35)
	for x in [23.0, 26.0]:
		k.box("paint", Vector3(x, 0.9, -16.95), Vector3(0.1, 1.9, 0.1), Kit.WOOD, false)
	k.person("idle", Vector3(24.6, 0, -11.6), 0.1)
	k.cabin(Vector3(-16, 0, -10), PI, Color(0.60, 0.44, 0.24), "DESILTING  SITE 2")
	k.deck(Vector3(-32, 0, -10), 6.0, 5.0, 3.0)
	k.generator(Vector3(-6, 0, -14), 0.2)
	k.flood(Vector3(14, 0, 9), PI - 0.9)
	k.flood(Vector3(-24, 0, 4), 0.3)
	k.person("walk", Vector3(-8, 0, 2), 0.0, Vector3(-24, 0, -2), 1.0)
	k.person("work", Vector3(-6, 0, -12.4), 0.0)

# South, on the centre line: a gate leaf off its hinges, laid on trestles and being patched, and the
# stop-logs that hold the river back meanwhile, stacked to the north.
static func _gate_leaf(k) -> void:
	k.at(24, FLOOR, 112)
	for x in [-9.0, 0.0, 9.0]:
		for z in [-4.0, 4.0]:
			k.box("concrete", Vector3(x, 0.45, z), Vector3(1.0, 0.9, 1.6), Kit.CONC)
	k.box("metal", Vector3(0, 1.1, 0), Vector3(23, 0.4, 11), Kit.RUST * 0.9)
	for i in 8:
		k.box("metal", Vector3(-10.5 + i * 3.0, 1.55, 0), Vector3(0.3, 0.5, 11), Color(0.30, 0.38, 0.40))
	for z in [-5.2, 0.0, 5.2]:
		k.box("metal", Vector3(0, 1.62, z), Vector3(23, 0.64, 0.35), Color(0.30, 0.38, 0.40))
	k.box("metal", Vector3(4.5, 1.36, 2.6), Vector3(2.6, 0.1, 4.6), Kit.STEEL * 1.3, false)
	k.ramp("metal", Vector3(-15.6, 0, -2.6), Vector3(-11.5, 1.32, -2.6), 2.2, Kit.STEEL * 0.8)
	for i in 2:
		k.drum("metal", Vector3(13.2, 0, 2.0 + i * 0.4), 0.16, 0.16, 1.4, [Color(0.55, 0.15, 0.1), Color(0.2, 0.3, 0.5)][i], true, 10)
	k.box("glow", Vector3(6.0, 1.45, 4.3), Vector3(0.12, 0.1, 0.12), Color(0.75, 0.9, 1.0), false)
	k.light(Vector3(6.0, 3.2, 5.0), Vector3(6.0, 1.3, 4.2), 7.0, 5.0, Color(0.7, 0.85, 1.0), 65.0)
	k.person("work", Vector3(6.0, 0, 6.2), 0.0)
	k.person("idle", Vector3(13.0, 0, -3.0), 0.9)
	k.flood(Vector3(-14, 0, 8), -0.9)
	k.at(-26, FLOOR, -120)
	for i in 5:
		for j in 3 - i % 2:
			k.box("concrete", Vector3(0, 0.4 + j * 0.82, -8 + i * 3.4), Vector3(13, 0.74, 1.3), Kit.CONC * (0.86 + 0.08 * ((i + j) % 2)))
			for x in [-5.2, 5.2]:
				k.box("metal", Vector3(x, 0.82 + j * 0.82, -8 + i * 3.4), Vector3(0.4, 0.14, 0.2), Kit.YELLOW, false)
	k.forklift(Vector3(0, 0, 11), PI * 0.5, false)
	k.person("work", Vector3(-3, 0, 11), 0.5)
	k.sign_board("STOP LOGS", Vector3(0, 1.2, 6.28), 0.0, 0.4)

# Between the pump houses and the banks: standby power and stores, one yard each side.
static func _power(k) -> void:
	for side in [-1.0, 1.0]:
		k.at(132 * side, FLOOR, -34 * side, 0.0 if side > 0 else PI)
		for i in 3:
			k.generator(Vector3(-8 + i * 6.0, 0, 6), PI * 0.5, [Color(0.28, 0.40, 0.36), Color(0.50, 0.38, 0.18), Color(0.28, 0.40, 0.36)][i])
			k.tube("paint", Vector3(-8 + i * 6.0, 0.12, 8.3), Vector3(-8 + i * 6.0, 0.12, 11), 0.08, Kit.TYRE)
		k.tube("paint", Vector3(-10, 0.12, 11), Vector3(12, 0.12, 11), 0.1, Kit.TYRE)
		k.container(Vector3(4, 0, -8), 0.0, Color(0.24, 0.40, 0.36))
		k.container(Vector3(4.5, 2.62, -8), 0.05, Color(0.55, 0.36, 0.16))
		k.pallet(Vector3(-8, 0, -7), 1)
		k.pallet(Vector3(-10, 0, -8), 0, 0.3)
		k.reel(Vector3(-13, 0, -2), 1.1, 1.0)
		k.flood(Vector3(14, 0, 2), PI * 0.5)

# On the banks: plant and stores along the perimeter wall, outside the bank road.
static func _banks(k) -> void:
	for side in [-1.0, 1.0]:
		k.at(214 * side, 0, 0, 0.0 if side > 0 else PI)
		k.container(Vector3(6, 0, 118), PI * 0.5, Color(0.22, 0.38, 0.46))
		k.container(Vector3(9, 0, 118), PI * 0.5, Color(0.55, 0.26, 0.17))
		k.container(Vector3(7, 2.62, 118.6), PI * 0.5, Color(0.58, 0.42, 0.18))
		k.cabin(Vector3(9, 0, 52), -PI * 0.5, Color(0.50, 0.52, 0.44), "LOCK KEEPER")
		k.bench(Vector3(5.6, 0, 58.5), PI * 0.5, 1)
		k.dumper(Vector3(8, 0, -58), PI * 0.5, Kit.YELLOW, Color(0, 0, 0, 0))
		k.pallet(Vector3(12, 0, -48), 3)
		k.pallet(Vector3(12, 0, -46.4), 3, 0.2)
		k.drums(Vector3(10, 0, 126.5), 5)
		k.flood(Vector3(14, 0, -44), PI * 0.5)

# A stair down each side wall, so nobody on foot has to walk the vehicle ramps.
static func _stairs(k) -> void:
	for side in [-1.0, 1.0]:
		k.at(157.9 * side, FLOOR, 0, 0.0 if side > 0 else PI)
		k.ramp("concrete", Vector3(0, 0, -108), Vector3(0, 10, -131.5), 3.0, Kit.CONC)
		for i in 40:
			k.box("concrete", Vector3(0, 0.1 + i * 0.25 + 0.03, -108.3 - i * 0.5875), Vector3(3.0, 0.05, 0.1), Kit.YELLOW * 0.7, false)
		k.box("concrete", Vector3(-0.1, 9.85, -133.8), Vector3(4.6, 0.3, 4.7), Kit.CONC)
		k.box("concrete", Vector3(-0.8, 4.8, -135.6), Vector3(0.7, 9.6, 0.7), Kit.CONC * 0.9)
		k.rail(Vector3(-1.45, 0, -108), Vector3(-1.45, 10, -131.5))
		k.rail(Vector3(-2.3, 10, -131.6), Vector3(-2.3, 10, -136.1))
		k.rail(Vector3(-2.3, 10, -136.1), Vector3(2.0, 10, -136.1))
		k.sign_board("BANK ACCESS", Vector3(-1.7, 2.6, -107.4), 0.0, 0.32)
		k.box("metal", Vector3(-1.7, 1.2, -107.5), Vector3(0.1, 2.4, 0.1), Kit.DARK, false)

# ------------------------------------------------------------------ the drainage galleries

# Under each bank, behind the chamber wall. Number 1 is working: sump pumps, a watch desk, a camp
# bed. Number 2 went under when the gate failed, and was left the way the water left it.
static func _galleries(k) -> void:
	for side in [-1.0, 1.0]:
		k.at(0, FLOOR, 0, 0.0 if side < 0 else PI)
		var one: bool = side < 0
		# The two mouths: a steel portal, a caged lamp each side, and a board.
		for z in [-30.0, 10.0]:
			for s in [-1.0, 1.0]:
				k.box("metal", Vector3(-159.8, 2.5, z + s * 3.85), Vector3(0.9, 5.0, 0.3), Kit.RUST, true)
				_lamp(k, Vector3(-159.2, 3.4, z + s * 3.85), one)
			k.box("metal", Vector3(-159.8, 4.85, z), Vector3(0.9, 0.4, 8.0), Kit.RUST, false)
			k.sign_board("DRAINAGE GALLERY  " + ("1" if one else "2"), Vector3(-159.2, 5.6, z), PI * 0.5, 0.5, Color(0.95, 0.92, 0.8), Color(0.12, 0.26, 0.28))
			# Mains along the passage roof on hangers, cable on the other side, and lamps between.
			for p in [[-2.9, 0.42, Kit.RUST], [-1.9, 0.26, Color(0.24, 0.40, 0.44)]]:
				k.tube("metal", Vector3(-160.5, 4.3, z + p[0]), Vector3(-192, 4.3, z + p[0]), p[1], p[2], false, 12)
				for x in range(-188, -160, 6):
					k.tube("metal", Vector3(x, 4.3, z + p[0]), Vector3(x + 0.16, 4.3, z + p[0]), p[1] + 0.09, Kit.DARK, false, 12)
			for x in range(-187, -160, 6):
				k.box("metal", Vector3(x, 4.86, z - 1.4), Vector3(0.12, 0.28, 4.0), Kit.DARK, false)
			k.tube("paint", Vector3(-160.5, 3.9, z + 3.86), Vector3(-190, 3.9, z + 3.86), 0.06, Kit.TYRE)
			for x in [-168.0, -183.0]:
				_strip(k, Vector3(x, 4.8, z + 1.4), 0.0, one or x < -180.0)
			k.light(Vector3(-175, 4.7, z + 1.2), Vector3(-175, 0, z), 19.0, 10.0 if one else 7.0, Color(0.78, 0.92, 0.95) if one else Color(1.0, 0.5, 0.28), 68.0)
			# Water has the middle of the floor; the drain takes it back to the chamber.
			k.box("water", Vector3(-175, 0.012, z - 0.6), Vector3(29, 0.02, 1.3), Color.WHITE, false)
			for x in range(-186, -161, 5):
				k.box("metal", Vector3(x, 0.03, z - 0.6), Vector3(1.2, 0.03, 1.5), Kit.DARK, false)
		_shaft(k, one)
		for c in [[-214.0, -24.0], [-214.0, 4.0], [-198.0, -24.0], [-198.0, 4.0]]:
			k.box("concrete", Vector3(c[0], 2.5, c[1]), Vector3(1.3, 5.0, 1.3), Kit.CONC * 0.8)
			k.box("concrete", Vector3(c[0], 4.7, c[1]), Vector3(2.2, 0.6, 2.2), Kit.CONC * 0.7, false)
			k.box("paint", Vector3(c[0], 1.1, c[1]), Vector3(1.34, 0.5, 1.34), Kit.YELLOW * 0.75, false)
		for x in range(-219, -190, 7):
			k.box("concrete", Vector3(x, 4.8, -23.5), Vector3(0.6, 0.4, 21), Kit.CONC * 0.7, false)
			k.box("concrete", Vector3(x, 4.8, 3.5), Vector3(0.6, 0.4, 21), Kit.CONC * 0.7, false)
		_lining(k, one)
		for z in [-26.0, -8.0, 7.0]:
			Kit.Builder.add_arena_fill(k.root, k.frame * Vector3(-206 + 9.0 * signf(z + 9.0), 3.2, z), Color(0.72, 0.88, 0.88) if one else Color(1.0, 0.62, 0.42), 17.0)
		if one:
			_gallery_one(k)
		else:
			_gallery_two(k)

# A bulkhead lamp in its cage: amber where the power is on, red where it is not.
static func _lamp(k, at: Vector3, on: bool) -> void:
	k.box("metal", at, Vector3(0.12, 0.5, 0.34), Kit.DARK, false)
	k.box("glow", at + Vector3(0.1, 0, 0), Vector3(0.14, 0.34, 0.2), Color(1.0, 0.72, 0.36) if on else Color(0.95, 0.16, 0.08), false)

static func _strip(k, at: Vector3, yaw: float, on: bool) -> void:
	k.box("metal", at, Vector3(2.4, 0.12, 0.34), Kit.DARK, false, Vector3(0, yaw, 0))
	k.box("glow" if on else "paint", at - Vector3(0, 0.08, 0), Vector3(2.2, 0.06, 0.16), Color(0.82, 0.95, 0.95) if on else Color(0.3, 0.32, 0.32), false, Vector3(0, yaw, 0))

# The one way the sky gets in: a sump under it, rungs up the side, a rail round the top.
static func _shaft(k, one: bool) -> void:
	var c := Vector3(-206, 0, -10)
	for i in 14:
		var a := TAU * i / 14.0
		k.box("concrete", c + Vector3(cos(a) * 3.3, 0.14, sin(a) * 3.3), Vector3(0.45, 0.28, 1.55), Kit.CONC * 0.8, false, Vector3(0, -a, 0))
	k.drum("water", c, 3.1, 3.1, 0.12, Color.WHITE, false, 20)
	for z in [-22.0, 2.0]:
		k.box("water", Vector3(-206, 0.012, z - signf(z) * 0.5), Vector3(1.4, 0.02, 17), Color.WHITE, false)
		for i in 4:
			k.box("metal", Vector3(-206, 0.03, z - 6 + i * 4), Vector3(1.7, 0.03, 1.1), Kit.DARK, false)
	for i in 22:
		k.box("metal", Vector3(-208.85, 0.6 + i * 0.44, -10), Vector3(0.1, 0.06, 0.7), Kit.STEEL, false)
	k.light(Vector3(-206, 9.6, -10), Vector3(-206, 0, -10), 20.0, 16.0, Color(0.62, 0.84, 0.95), 36.0)
	# On the bank: a kerb, posts and a rail, with the cover slid off to one side.
	for q in [[Vector3(-209.4, 10, -13.4), Vector3(-202.6, 10, -13.4)], [Vector3(-202.6, 10, -13.4), Vector3(-202.6, 10, -6.6)], [Vector3(-202.6, 10, -6.6), Vector3(-209.4, 10, -6.6)]]:
		k.rail(q[0], q[1])
	k.box("metal", Vector3(-213.2, 10.1, -10), Vector3(5.6, 0.16, 5.6), Kit.STEEL * 0.8, true, Vector3(0, 0.12, 0))
	k.sign_board("GALLERY " + ("1" if one else "2") + "   DEEP SHAFT", Vector3(-206, 10.75, -6.5), 0.0, 0.3, Color(0.1, 0.1, 0.1), Kit.YELLOW)

# Poured lining overhead and underfoot, and the two discharge mains on their cradles, which cut the
# hall into a pump side and a watch side with ways through at the sump and at each end.
static func _lining(k, one: bool) -> void:
	var grey: Color = Color(0.62, 0.68, 0.67) if one else Color(0.46, 0.43, 0.36)
	for z in [-30.0, 10.0]:
		k.box("plate", Vector3(-175, 4.97, z), Vector3(30, 0.05, 8), grey, false)
	for c in [[-215.5, 13.0, -10.0, 48.0], [-196.5, 13.0, -10.0, 48.0], [-206.0, 6.0, -23.5, 21.0], [-206.0, 6.0, 3.5, 21.0]]:
		k.box("plate", Vector3(c[0], 4.97, c[2]), Vector3(c[1], 0.05, c[3]), grey, false)
	for q in [[-30.5, -16.5], [-3.5, 10.5]]:
		var whole: bool = one or q[0] < -10.0
		var end: float = q[1] if whole else q[0] + 6.0
		k.tube("metal", Vector3(-210.8, 1.55, q[0]), Vector3(-210.8, 1.55, end), 0.85, Color(0.22, 0.46, 0.46) if one else Kit.RUST * 0.8, true, 18)
		var z: float = q[0] + 1.0
		while z < end:
			k.box("concrete", Vector3(-210.8, 0.35, z), Vector3(2.2, 0.7, 0.7), Kit.CONC * 0.8)
			k.tube("metal", Vector3(-210.8, 1.55, z - 0.1), Vector3(-210.8, 1.55, z + 0.1), 1.0, Kit.DARK if not one else Kit.YELLOW * 0.8, false, 18)
			z += 4.0
		for e in [q[0], end]:
			if whole:
				k.tube("metal", Vector3(-210.8, 1.55, e), Vector3(-210.8, 5.0, e), 0.7, Color(0.22, 0.46, 0.46) if one else Kit.RUST * 0.8, true, 16)
				k.tube("metal", Vector3(-210.8, 3.4, e), Vector3(-210.8, 3.6, e), 0.86, Kit.DARK, false, 16)
	if not one:
		# The length that let go, lying where it rolled.
		k.tube("metal", Vector3(-209.6, 0.85, 4.2), Vector3(-203.4, 0.85, 8.4), 0.85, Kit.RUST * 0.7, true, 18)
	# Stores along the end walls.
	for i in 4:
		var x := -203.5 + i * 2.6
		for y in [0.1, 0.9, 1.7, 2.4]:
			k.box("metal", Vector3(x, y, 13.4 if i < 2 else 13.4), Vector3(2.4, 0.06, 0.8), Kit.STEEL * 0.8, false)
		for s in [-1.15, 1.15]:
			k.box("metal", Vector3(x + s, 1.25, 13.4), Vector3(0.07, 2.5, 0.8), Kit.STEEL * 0.7, false)
		k._solid_box(Vector3(x, 1.25, 13.4), Vector3(2.4, 2.5, 0.8))
		for j in 6:
			if one or (i * 3 + j) % 5 == 0:
				k.box("paint", Vector3(x - 0.8 + 0.8 * (j % 3), [0.3, 1.12][j / 3], 13.4), Vector3(0.6, 0.36, 0.55), [Color(0.55, 0.30, 0.16), Color(0.25, 0.40, 0.42), Kit.CANVAS][(i + j) % 3], false)

static func _gallery_one(k) -> void:
	# Four duty pumps down the outer wall, each with its riser into the roof.
	for i in 4:
		var z: float = [-29.0, -18.5, -2.0, 8.0][i]
		k.box("concrete", Vector3(-219, 0.2, z), Vector3(4.4, 0.4, 4.6), Kit.CONC * 0.75)
		k.tube("metal", Vector3(-220.8, 1.5, z), Vector3(-218.2, 1.5, z), 1.0, Color(0.20, 0.42, 0.44), true, 16)
		k.tube("metal", Vector3(-218.2, 1.5, z), Vector3(-217.3, 1.5, z), 0.62, Kit.YELLOW * 0.8, false, 14)
		for r in 3:
			k.tube("metal", Vector3(-220.4 + r * 0.8, 1.5, z), Vector3(-220.28 + r * 0.8, 1.5, z), 1.08, Kit.DARK, false, 16)
		k.tube("metal", Vector3(-219.6, 2.4, z), Vector3(-219.6, 5.0, z), 0.32, Kit.RUST, false, 12)
		k.tube("metal", Vector3(-219.6, 3.3, z - 0.1), Vector3(-219.6, 3.3, z + 0.7), 0.1, Kit.DARK)
		for a in 6:
			var t := TAU * a / 6.0
			k.tube("metal", Vector3(-219.6 + cos(t) * 0.42, 3.3 + sin(t) * 0.42, z + 0.7), Vector3(-219.6 + cos(t + 1.05) * 0.42, 3.3 + sin(t + 1.05) * 0.42, z + 0.7), 0.05, Color(0.75, 0.16, 0.10), false, 6)
		k.box("glow", Vector3(-217.28, 1.9, z + 0.3), Vector3(0.04, 0.1, 0.1), Color(0.35, 1.0, 0.5) if i != 2 else Color(1.0, 0.25, 0.12), false)
	k.person("work", Vector3(-215.9, 0, -2.0), -PI * 0.5)
	# The watch desk against the inner wall, under the level board.
	var x := -190.6
	k.box("metal", Vector3(x, 0.5, -10), Vector3(1.0, 1.0, 7.0), Color(0.26, 0.36, 0.38))
	k.box("metal", Vector3(x + 0.1, 1.15, -10), Vector3(0.7, 0.5, 7.0), Color(0.22, 0.30, 0.32), false, Vector3(0, 0, 0.5))
	k.box("paint", Vector3(x + 0.5, 2.9, -10), Vector3(0.12, 2.0, 7.0), Color(0.12, 0.20, 0.21), false)
	for i in 7:
		k.box("glow", Vector3(x - 0.16, 1.38, -13 + i), Vector3(0.05, 0.08, 0.3), [Color(0.4, 1.0, 0.55), Color(1.0, 0.7, 0.3), Color(0.5, 0.85, 1.0)][i % 3], false)
		# Seven columns: chamber, river, sea, and the four sumps.
		k.box("paint", Vector3(x + 0.42, 2.9, -13 + i), Vector3(0.05, 1.5, 0.28), Color(0.03, 0.05, 0.05), false)
		var high: float = [0.3, 1.3, 1.1, 0.5, 0.7, 1.42, 0.4][i]
		k.box("glow", Vector3(x + 0.39, 2.16 + high * 0.5, -13 + i), Vector3(0.03, high, 0.2), Color(0.35, 0.75, 0.9) if high < 1.25 else Color(1.0, 0.35, 0.18), false)
	k.sign_board("RIVER  ABOVE  GATE", Vector3(x + 0.4, 4.2, -10), -PI * 0.5, 0.34, Color(0.9, 0.95, 0.9), Color(0.12, 0.26, 0.28))
	k.person("work", Vector3(-192.1, 0, -11.4), PI * 0.5)
	# Off watch: a bed, a kettle, somebody's chair.
	k.box("metal", Vector3(-193, 0.45, -1.4), Vector3(0.95, 0.12, 2.1), Kit.DARK)
	k.box("paint", Vector3(-193, 0.6, -1.4), Vector3(0.9, 0.2, 2.0), Color(0.42, 0.46, 0.40), false)
	k.box("paint", Vector3(-193, 0.76, -2.1), Vector3(0.6, 0.14, 0.4), Color(0.75, 0.74, 0.68), false)
	k.workbench(Vector3(-191.0, 0, 3.2), -PI * 0.5)
	k.pallet(Vector3(-206.8, 0, -32), 2, 0.2)
	k.drums(Vector3(-201.5, 0, -32.2), 5)
	k.reel(Vector3(-211, 0, -32), 0.9, 0.4)
	for p in [[-196.0, -20.0], [-213.0, -20.0], [-196.0, 6.0], [-213.0, 6.0]]:
		_strip(k, Vector3(p[0], 4.5, p[1]), PI * 0.5, true)
		k.light(Vector3(p[0], 4.4, p[1]), Vector3(p[0], 0, p[1]), 17.0, 13.0, Color(0.84, 0.95, 0.92), 74.0)

static func _gallery_two(k) -> void:
	# The line it reached, all the way round, and everything that floated.
	var line := Color(0.42, 0.35, 0.24)
	k.box("paint", Vector3(-221.96, 1.7, -10), Vector3(0.06, 3.4, 47.8), line, false)
	k.box("paint", Vector3(-206, 1.7, -33.96), Vector3(31.8, 3.4, 0.06), line, false)
	k.box("paint", Vector3(-206, 1.7, 13.96), Vector3(31.8, 3.4, 0.06), line, false)
	k.box("paint", Vector3(-190.04, 1.7, -10), Vector3(0.06, 3.4, 31.8), line, false)
	k.sign_board("WATER REACHED HERE   02:41", Vector3(-190.12, 3.75, -10), -PI * 0.5, 0.3, Color(0.95, 0.9, 0.78), Color(0.45, 0.10, 0.07))
	# Pumps drowned where they stood; one has been dragged off its bed.
	for i in 3:
		var z: float = [-28.0, -17.0, 7.0][i]
		k.box("concrete", Vector3(-219, 0.2, z), Vector3(4.4, 0.4, 4.6), Kit.CONC * 0.5)
		k.tube("metal", Vector3(-220.8, 1.5, z), Vector3(-218.0, 1.5, z), 1.0, Kit.RUST * 0.65, true, 16)
		k.tube("metal", Vector3(-219.6, 2.4, z), Vector3(-219.6, 5.0, z), 0.32, Kit.RUST * 0.55, false, 12)
	k.tube("metal", Vector3(-214.4, 0.95, -2.6), Vector3(-212.4, 0.95, -0.4), 1.0, Kit.RUST * 0.7, true, 16)
	# Silt banked in the corners and drifted over the floor.
	k.heap(Vector3(-218, 0, 0), 4.2, 1.5, SILT * 0.7)
	k.heap(Vector3(-194, 0, -20), 3.4, 1.1, SILT * 0.75, 1.3)
	k.heap(Vector3(-216, 0, 11.5), 4.0, 1.5, SILT * 0.65, 1.2)
	# Lockers and desks in a heap against the inner wall, as the water stacked them.
	for q in [[-191.2, 0.5, -6.0, 0.2, 0.1], [-192.4, 0.55, -4.4, 0.9, 0.0], [-191.4, 1.3, -5.2, 0.5, 0.4], [-192.6, 0.5, -7.6, -0.4, 0.05]]:
		k.box("metal", Vector3(q[0], q[1], q[2]), Vector3(0.7, 0.9, 1.9), Color(0.26, 0.32, 0.30), true, Vector3(q[4], q[3], q[4]))
	# Sandbags that did not hold, across the way to the sump, and the shift's coats still on their pegs.
	for i in 9:
		for j in (3 if i < 4 else 1):
			k.box("paint", Vector3(-203.6 + i * 0.92 + 0.3 * (j % 2), 0.16 + j * 0.3, -16.6 + 0.12 * (i % 3)), Vector3(0.9, 0.3, 0.5), Kit.CANVAS * (0.62 + 0.08 * ((i + j) % 3)), true, Vector3(0, 0.1 * (i % 3), 0))
	k.box("paint", Vector3(-190.1, 1.95, 2.4), Vector3(0.08, 0.12, 4.2), Kit.WOOD, false)
	for i in 5:
		k.box("paint", Vector3(-190.28, 1.4, 0.8 + i * 0.8), Vector3(0.22, 1.1, 0.5), [Color(0.72, 0.55, 0.10), Color(0.30, 0.34, 0.30)][i % 2] * 0.7, false)
	k.sign_board("SHIFT C", Vector3(-190.12, 2.4, 2.4), -PI * 0.5, 0.26)
	# Somebody comes down with candles.
	for i in 5:
		k.drum("paint", Vector3(-191.2 + 0.1 * (i % 2), 0, 1.2 + i * 0.6), 0.05, 0.05, 0.16 + 0.05 * (i % 3), Color(0.8, 0.76, 0.66), false, 7)
		k.box("glow", Vector3(-191.2 + 0.1 * (i % 2), 0.24 + 0.05 * (i % 3), 1.2 + i * 0.6), Vector3(0.03, 0.08, 0.03), Color(1.0, 0.75, 0.35), false)
	k.light(Vector3(-194.5, 2.6, 2.4), Vector3(-190.6, 0.8, 2.4), 9.0, 7.0, Color(1.0, 0.62, 0.28), 62.0)
	for p in [[-196.0, -29.0, true], [-214.0, -20.0, false], [-214.0, 8.0, true]]:
		_strip(k, Vector3(p[0], 4.5, p[1]), 0.4, false)
		if p[2]:
			_lamp(k, Vector3(p[0], 4.2, p[1] + 1.0), false)
		k.light(Vector3(p[0], 4.4, p[1]), Vector3(p[0], 0, p[1]), 17.0, 11.0, Color(1.0, 0.50, 0.32), 74.0)

# ------------------------------------------------------------------ the great gate

const FALL := """
shader_type spatial;
render_mode cull_disabled, shadows_disabled, specular_schlick_ggx;
float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
uniform vec2 size = vec2(3.0, 10.0);
void fragment() {
	vec2 p = UV * size;
	float s = n(vec2(p.x * 5.0, p.y * 0.55 - TIME * 5.0)) * 0.6 + n(vec2(p.x * 13.0, p.y * 1.3 - TIME * 8.0)) * 0.4;
	float edge = smoothstep(0.0, 0.2, UV.x) * smoothstep(1.0, 0.8, UV.x);
	ALBEDO = mix(vec3(0.20, 0.31, 0.33), vec3(0.72, 0.82, 0.84), smoothstep(0.45, 0.8, s));
	EMISSION = ALBEDO * 0.12;
	ROUGHNESS = 0.15;
	ALPHA = edge * smoothstep(0.22, 0.6, s) * 0.85;
}
"""

# The river is on the other side of the north gate, and it shows: jets at the seams, a sheet over
# the sill, spray in the lamps, props wedged against the leaf, and the gauge somebody watches.
static func _gate_leaks(k, root: Node3D) -> void:
	var shader := Shader.new()
	shader.code = FALL
	k.at(0, FLOOR, -145.9)
	for f in [[-25.5, 1.6, 15.5, 0.25], [-12.3, 0.9, 11.0, 0.35], [12.6, 2.2, 13.2, 0.3], [24.0, 1.0, 9.0, 0.4], [17.5, 0.6, 7.0, 0.3]]:
		var mesh := QuadMesh.new()
		mesh.size = Vector2(f[1], f[2])
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("size", mesh.size)
		mesh.material = mat
		var sheet := MeshInstance3D.new()
		sheet.mesh = mesh
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(sheet)
		sheet.position = Vector3(f[0], FLOOR + f[2] * 0.5, -145.55 + f[3])
		sheet.rotation.x = -0.02
		k.drum("water", Vector3(f[0], 0.0, 1.6), 1.6 + f[1], 1.6 + f[1], 0.025, Color.WHITE, false, 18)
		var spray := CPUParticles3D.new()
		var bead := SphereMesh.new()
		bead.radius = 0.03
		bead.height = 0.06
		bead.radial_segments = 4
		bead.rings = 2
		var pale := StandardMaterial3D.new()
		pale.albedo_color = Color(0.75, 0.86, 0.88)
		pale.roughness = 0.3
		bead.material = pale
		spray.mesh = bead
		spray.amount = int(18 + f[1] * 14)
		spray.lifetime = 0.7
		spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		spray.emission_box_extents = Vector3(f[1] * 0.4, 0.05, 0.2)
		spray.direction = Vector3(0, 1, 0.6)
		spray.spread = 40.0
		spray.initial_velocity_min = 1.5
		spray.initial_velocity_max = 3.6
		root.add_child(spray)
		spray.position = Vector3(f[0], FLOOR + 0.1, -144.8)
	# Raking shores with their feet in concrete, either side of the alcove.
	for x in [-20.0, -15.0, 21.0, 27.0]:
		k.box("concrete", Vector3(x, 0.35, 9.0), Vector3(1.4, 0.7, 1.4), Kit.CONC * 0.7)
		k.tube("metal", Vector3(x, 0.6, 8.8), Vector3(x, 7.6, 0.6), 0.28, Kit.RUST, false, 10)
		k._solid_box(Vector3(x, 1.5, 7.6), Vector3(0.6, 2.4, 2.6))
	for s in [-1.0, 1.0]:
		k.box("metal", Vector3(s * 28.6, 9.0, 0.7), Vector3(0.5, 18, 0.5), Kit.DARK, false)
		for y in [4.0, 9.0, 14.0]:
			k.box("glow", Vector3(s * 28.6, y, 1.0), Vector3(0.4, 0.5, 0.12), Color(1.0, 0.34, 0.12), false)
		k.light(Vector3(s * 22.0, 16.5, 9.0), Vector3(s * 14.0, 3.0, 0), 30.0, 9.0, Color(1.0, 0.74, 0.46), 46.0)
	k.person("work", Vector3(-9.6, 0, 9.0), PI)
	k.generator(Vector3(-28.0, 0, 9.0), 0.0, Color(0.55, 0.36, 0.14))
	for i in 7:
		k.box("paint", Vector3(10.4 + i * 0.95, 0.17, 4.2), Vector3(0.92, 0.32, 0.55), Kit.CANVAS * (0.8 + 0.1 * (i % 2)), false)
	k.sign_board("RIVER BEHIND THIS GATE", Vector3(0, 5.0, 1.0 + 5.0), 0.0, 0.55, Color(0.08, 0.08, 0.08), Kit.YELLOW)
	for x in [-6.0, 6.0]:
		k.box("metal", Vector3(x, 4.5, 5.9), Vector3(0.14, 1.0, 0.14), Kit.DARK, false)
