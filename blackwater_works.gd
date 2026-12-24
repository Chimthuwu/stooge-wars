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
