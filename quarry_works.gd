extends RefCounted
# The trade of the quarry, on the rim outside the haul road and on the two plateaus: a sawing yard
# where the blocks are cut and stacked, an aggregate yard with its stackers and weighbridge, the
# fuel depot, settling ponds, the site offices and the survey camps.
const Kit := preload("res://yard_kit.gd")
const Graffiti := preload("res://graffiti.gd")
const STONE := Color(0.80, 0.72, 0.60)
const GRIT := Color(0.66, 0.57, 0.46)

static func build(root: Node3D) -> Array:
	var k := Kit.new(root, 6060, 0.88)
	_saw_yard(k)
	_fuel(k)
	_aggregate(k)
	_ponds(k)
	_offices(k)
	_survey(k)
	_crusher(k)
	k.commit()
	Graffiti.spray(root, "piece_gooch", Vector3(-188.4, 1.7, 21.56), Vector3.FORWARD, Vector2(5, 2.2), Vector3.UP, 0.05)
	return k.ramps

# West rim: raw blocks under the travelling crane, the saw shed, and the finished stone.
static func _saw_yard(k) -> void:
	k.at(-177, 0, 48)
	k.gantry(Vector3(0, 0, 0), 25.0, 11.0)
	for s in [-1.0, 1.0]:
		k.box("metal", Vector3(0, 0.05, s * 12.5), Vector3(34, 0.1, 0.2), Kit.STEEL, false)
	k.blocks(Vector3(-14, 0, -7.5), 4, 5, 2, STONE)
	k.blocks(Vector3(7, 0, -7.5), 2, 3, 3, STONE * 0.95)
	k.forklift(Vector3(5.5, 0, 6.5), 0.4, false)
	k.person("work", Vector3(3.4, 0, 1.6), 0.6)
	k.person("idle", Vector3(-4.5, 0, 9.6), 0.2)
	# The saw shed: two frames with their blades down in a block, water trays and slabs on racks.
	k.at(-177, 0, 16)
	k.box("concrete", Vector3(0, 0.02, 0), Vector3(23, 0.08, 12.5), Kit.CONC * 0.85)
	k.shed(Vector3(0, 0, 0), 21.0, 11.0, 6.0, Color(0.45, 0.40, 0.33), "SAW SHED")
	for i in 2:
		var x := -5.5 + i * 8.0
		k.box("concrete", Vector3(x, 0.9, -1.5), Vector3(3.2, 1.6, 2.0), STONE)
		k.box("concrete", Vector3(x, 0.12, -1.5), Vector3(4.4, 0.16, 3.4), Kit.CONC * 0.6, false)
		for sx in [-2.4, 2.4]:
			k.box("metal", Vector3(x + sx, 2.0, -1.5), Vector3(0.35, 4.0, 0.5), Color(0.24, 0.42, 0.44))
		k.box("metal", Vector3(x, 3.9, -1.5), Vector3(5.2, 0.45, 0.6), Color(0.24, 0.42, 0.44), false)
		k.tube("metal", Vector3(x, 2.3, -1.56), Vector3(x, 2.3, -1.44), 1.35, Kit.STEEL * 1.3, false, 28)
		k.tube("metal", Vector3(x, 2.3, -1.9), Vector3(x, 2.3, -1.1), 0.22, Kit.DARK, false, 10)
		k.box("metal", Vector3(x, 3.2, -1.1), Vector3(1.0, 0.8, 0.7), Kit.YELLOW, false)
		k.person("work", Vector3(x + 0.6, 0.06, 0.7), 0.0)
	for i in 9:
		k.box("concrete", Vector3(8.6 + 0.02 * i, 1.0, -4.0 + i * 0.32), Vector3(2.6, 1.8, 0.09), STONE * (0.95 + 0.06 * (i % 2)), false, Vector3(0.14, 0, 0))
	k._solid_box(Vector3(8.6, 0.9, -2.7), Vector3(2.7, 1.8, 3.0))
	k.workbench(Vector3(-9.0, 0.06, 4.0), PI)
	k.container(Vector3(-11.5, 0, -11.5), 0.0, Color(0.52, 0.27, 0.18))
	k.box("concrete", Vector3(-11.4, 1.6, 5.75), Vector3(6.0, 3.2, 0.3), Kit.CONC * 0.9)

static func _fuel(k) -> void:
	k.at(-178, 0, 78)
	k.box("concrete", Vector3(0, 0.04, 0), Vector3(26, 0.12, 13), Kit.CONC * 0.7)
	for x in [-9.0, -3.0]:
		k.tank(Vector3(x, 0.1, -1.0), 2.4, 5.2, Color(0.74, 0.71, 0.64), "DIESEL")
	for z in [-5.6, 4.6]:
		k.box("concrete", Vector3(-6, 0.45, z), Vector3(13.4, 0.75, 0.3), Kit.CONC)
	for x in [-12.6, 0.6]:
		k.box("concrete", Vector3(x, 0.45, -0.5), Vector3(0.3, 0.75, 10.4), Kit.CONC)
	k.fuel_pump(Vector3(4.0, 0.1, 0))
	k.fuel_pump(Vector3(4.0, 0.1, 3.0))
	k.generator(Vector3(9.5, 0.05, -3.4))
	k.drums(Vector3(9.5, 0.1, 2.6), 6)
	k.flood(Vector3(12, 0.1, 5), 0.8)
	k.person("work", Vector3(5.2, 0.1, 1.4), PI * 0.5)
	k.at(-167, 0, -75, PI * 0.5)
	k.dumper(Vector3(-8, 0, -3), 0.0, Kit.YELLOW, GRIT)
	k.dumper(Vector3(6, 0, -3), 0.06, Kit.YELLOW, Color(0, 0, 0, 0))
	k.tyres(Vector3(0, 0, 5), 4)
	k.tyres(Vector3(1.6, 0, 5.2), 3)
	k.pallet(Vector3(-3, 0, 5.4), 1)
	k.person("work", Vector3(0.4, 0, 2.2), 1.2)
	k.flood(Vector3(-9, 0, 6), -0.5)

# East rim: three sizes of stone under their stackers, and everything weighed on the way out.
static func _aggregate(k) -> void:
	k.at(178, 0, -40)
	for i in 3:
		var z := -36.0 + i * 25.0
		var tint: Color = STONE * float([1.0, 0.86, 0.72][i])
		k.heap(Vector3(4, 0, z), 9.5, [7.4, 6.4, 5.6][i], tint)
		k.conveyor(Vector3(-14.5, 0.8, z + 11.5), Vector3(3.0, [9.2, 8.2, 7.4][i], z + 1.5), Kit.RUST, tint)
		k.sign_board(["40 MM", "20 MM", "DUST"][i], Vector3(-9.6, 1.7, z - 3.0), -PI * 0.5, 0.5, Kit.YELLOW)
		for s in [-0.9, 0.9]:
			k.box("metal", Vector3(-9.5, 0.7, z - 3.0 + s), Vector3(0.1, 1.5, 0.1), Kit.DARK, false)
	k.digger(Vector3(-9.0, 0, -13.0), PI + 0.5)
	k.dumper(Vector3(-13.0, 0, 34.0), PI * 0.5, Kit.YELLOW, STONE)
	k.person("work", Vector3(-11, 0, 4), -1.0)
	k.at(176, 0, 27)
	k.box("metal", Vector3(-9, 0.08, 0), Vector3(4.2, 0.18, 14), Kit.STEEL * 0.8)
	k.ramp("concrete", Vector3(-9, 0, -11), Vector3(-9, 0.17, -7), 4.2, Kit.CONC)
	k.ramp("concrete", Vector3(-9, 0, 11), Vector3(-9, 0.17, 7), 4.2, Kit.CONC)
	k.ramps.resize(k.ramps.size() - 2)      # a hand's breadth: nothing to test
	k.cabin(Vector3(-1.5, 0, 0), -PI * 0.5, Color(0.62, 0.56, 0.42), "WEIGHBRIDGE")
	k.flood(Vector3(2, 0, 9), PI * 0.5)
	k.barrier(Vector3(-5.6, 0, 8), Vector3(-5.6, 0, 14.5))

# South rim: the wash water, put to settle before it goes back.
static func _ponds(k) -> void:
	k.at(-128, 0, 143)
	k.settler(Vector3(-14, 0, 0), 9.5)
	k.settler(Vector3(12, 0, 0), 9.5)
	k.tube("metal", Vector3(-4, 0.9, 0), Vector3(2, 0.9, 0), 0.4, Kit.RUST, true, 12)
	k.generator(Vector3(-1, 0, -8.5), 0.0, Color(0.24, 0.42, 0.44))
	k.heap(Vector3(-33, 0, 3), 6.0, 2.6, GRIT * 0.8)
	k.person("work", Vector3(-1, 0, -6.6), 0.0)
	k.flood(Vector3(-1, 0, 8.5), 0.0)
	k.at(20, 0, 146)
	k.container(Vector3(-38, 0, 2), 0.05, Color(0.24, 0.38, 0.45))
	k.container(Vector3(-38, 2.62, 2.2), 0.0, Color(0.58, 0.42, 0.18))
	k.container(Vector3(-22, 0, 1), 0.3, Color(0.50, 0.26, 0.17), true)
	k.blocks(Vector3(28, 0, -3), 5, 3, 2, STONE)
	k.dumper(Vector3(-8, 0, -4), 0.3, Kit.YELLOW, GRIT)

# North rim: site offices round a yard with somewhere to eat.
static func _offices(k) -> void:
	k.at(-14, 0, -146)
	k.cabin(Vector3(-13, 0, 0), 0.0, Color(0.70, 0.62, 0.46), "SITE OFFICE")
	k.cabin(Vector3(-3, 0, 0), 0.0, Color(0.42, 0.52, 0.50), "BLASTING  /  PERMITS")
	k.cabin(Vector3(7, 0, 0), 0.0, Color(0.70, 0.62, 0.46), "FIRST AID", false)
	k.shed(Vector3(-3, 0, 9.0), 12.0, 6.0, 3.6, Color(0.42, 0.36, 0.28), "MESS")
	for x in [-6.5, -2.0]:
		k.table(Vector3(x, 0, 9.0), Vector2(2.2, 0.8))
		k.bench(Vector3(x, 0, 9.85), 0.0, 1)
		k.bench(Vector3(x, 0, 8.15), PI, 1)
	k.brazier(Vector3(2.0, 0, 9.0))
	k.person("idle", Vector3(2.4, 0, 7.8), PI)
	k.person("smoke", Vector3(9.4, 0, 4.0), PI - 0.4)
	k.pallet(Vector3(13.4, 0, 1), 0)
	k.pallet(Vector3(13.6, 0, 2.6), 3, 0.2)
	# Core samples laid out for the geologist.
	k.at(35, 0, -146)
	for i in 3:
		k.table(Vector3(0, 0, i * 2.2), Vector2(4.4, 1.0))
		for j in 5:
			k.tube("concrete", Vector3(-2.0, 0.85, i * 2.2 - 0.38 + j * 0.19), Vector3(2.0 - 0.3 * (j % 3), 0.85, i * 2.2 - 0.38 + j * 0.19), 0.065, STONE * (0.7 + 0.1 * ((i + j) % 4)), false, 8)
	k.person("work", Vector3(0.6, 0, 3.4), 0.0)
	# The powder store, well away from everyone, behind its bank.
	k.at(128, 0, -146)
	k.box("concrete", Vector3(0, 1.5, 0), Vector3(6, 3, 5), Kit.CONC)
	k.box("concrete", Vector3(0, 3.1, 0), Vector3(6.8, 0.3, 5.8), Kit.CONC * 0.8)
	k.box("metal", Vector3(0, 1.15, 2.55), Vector3(1.6, 2.2, 0.12), Color(0.62, 0.16, 0.10), false)
	k.sign_board("EXPLOSIVES", Vector3(0, 2.6, 2.62), 0.0, 0.36, Color(1, 0.9, 0.7), Color(0.55, 0.12, 0.08))
	k.heap(Vector3(-11, 0, 1), 6.0, 3.8, GRIT)
	k.heap(Vector3(11, 0, 1), 6.0, 3.8, GRIT)

static func _survey(k) -> void:
	for side in [-1.0, 1.0]:
		k.at(141 * side, 10, 118 * side, 0.0 if side > 0 else PI)
		k.cabin(Vector3(0, 0, 0), PI, Color(0.66, 0.50, 0.34), "SURVEY CAMP")
		k.tank(Vector3(13, 0, -7), 1.6, 3.2, Color(0.35, 0.46, 0.48), "WATER")
		k.pallet(Vector3(6, 0, -2.2), 2)
		k.reel(Vector3(-6.2, 0, 0.5), 0.8, 0.5)
		# The theodolite and whoever is minding it.
		for i in 3:
			k.tube("paint", Vector3(cos(i * 2.1) * 0.5, 0, -6.0 + sin(i * 2.1) * 0.5), Vector3(0, 1.35, -6.0), 0.03, Kit.WOOD, false, 5)
		k.box("metal", Vector3(0, 1.45, -6.0), Vector3(0.2, 0.24, 0.32), Kit.YELLOW, false)
		k.person("work", Vector3(0, 0, -5.2), 0.0)

# The crusher house was a dark box: lamps over the machine, and pipes and trays on its walls.
static func _crusher(k) -> void:
	for side in [-1.0, 1.0]:
		k.at(132 * side, 0, 0, 0.0 if side > 0 else PI)
		for z in [-11.0, 0.0, 11.0]:
			k.light(Vector3(-6, 6.4, z), Vector3(-6, 0, z), 13.0, 4.5, Color(1.0, 0.74, 0.46), 66.0)
			k.light(Vector3(6, 6.4, z), Vector3(6, 0, z), 13.0, 4.5, Color(1.0, 0.74, 0.46), 66.0)
