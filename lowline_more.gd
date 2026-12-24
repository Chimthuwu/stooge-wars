extends RefCounted
# Lowline's plainer corners, fitted out: the canteen hall, the two motor-pool yards, the viaduct's
# carriageway and the paint on its columns. Solids go through the yard kit (one body, "Yard"), and
# the way in, the stair, the lanes and every spawn are left clear.

const Yard := preload("res://yard_kit.gd")
const Works := preload("res://lowline_works.gd")
const Graffiti := preload("res://graffiti.gd")
const Life := preload("res://vice_life.gd")
const Builder := preload("res://arena_builder.gd")

const TIMBER := Color(0.42, 0.29, 0.18)
const TILE := Color(0.56, 0.60, 0.55)
const GREEN := Color(0.20, 0.34, 0.30)
const PALE := Color(0.70, 0.66, 0.56)

static func build(site, kit) -> RefCounted:
	var y := Yard.new(site.root, 5150)
	_canteen(site, kit, y)
	for k in 2:
		_pool(site, y, k)
	_deck(site)
	return y

# ---------------------------------------------------------------- the canteen

static func _canteen(site, kit, y) -> void:
	var crowd = site.root.get_node("LowlineCivilians")
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	var lamp := Works._m(Color(1.0, 0.76, 0.46), 0.0, 0.4, 2.2)
	var dark := Works._m(Color("1b1e20"), 0.3, 0.6)
	y.at(0, 0, 0)
	# Lino either side of the stairwell, a dado and a rail round the walls, posts and beams.
	for half: Array in [[-29.4, -8.0], [8.0, 29.4]]:
		var x: float = half[0]
		var n := 0
		while x < half[1] - 0.1:
			for j in 12:
				var z := -111.4 + j * 2.9
				Works._trim(site, x, x + 2.14, 0.0, 0.012, z, z + 2.9, Works._m(Color("7f6d55") if (n + j) % 2 else Color("5c5f58")))
			x += 2.14
			n += 1
	for wall: Array in [[-29.38, -111.4, -111.36, 58.8, true], [-29.38, -76.64, -76.6, 26.8, true], [2.6, -76.64, -76.6, 26.8, true],
			[-29.4, -111.4, -76.6, 0.04, false], [29.36, -111.4, -76.6, 0.04, false]]:
		var x0: float = wall[0]
		Works._trim(site, x0, x0 + wall[3], 0.0, 1.25, wall[1], wall[2], Works._m(Color("46655c")))
		Works._trim(site, x0, x0 + wall[3], 1.33, 4.98, wall[1], wall[2], Works._m(Color("b9a27c")))
		Works._trim(site, x0 - 0.01, x0 + wall[3] + 0.01, 1.25, 1.33, wall[1] - 0.01, wall[2] + 0.01, Works._m(Color("654631")))
	Works._trim(site, -29.4, 29.4, 4.96, 4.99, -111.4, -76.6, Works._m(Color("8f8a78")))
	for x: float in [-18.0, -6.0, 6.0, 18.0]:
		for z: float in [-105.5, -94.0, -82.0]:
			if absf(x) < 7.0 and z == -94.0:
				continue
			y.box("concrete", Vector3(x, 2.5, z), Vector3(0.5, 5.0, 0.5), PALE)
			y.box("paint", Vector3(x, 0.65, z), Vector3(0.56, 1.3, 0.56), GREEN, false)
		y.box("concrete", Vector3(x, 4.72, -94.0), Vector3(0.4, 0.5, 34.8), PALE * 0.8, false)
	# The stairwell has a rail round three sides; the fourth is the way down.
	for x: float in [-2.45, 2.45]:
		y.rail(Vector3(x, 0, -104.3), Vector3(x, 0, -83.4), GREEN)
	y.rail(Vector3(-2.45, 0, -104.3), Vector3(2.45, 0, -104.3), GREEN)
	# The kitchen along the north-west, behind a tiled counter with a gap at its east end.
	var line := ["kitchenStove", "kitchenStove", "kitchenCabinet", "kitchenSink", "kitchenCabinet", "kitchenStove", "kitchenFridge"]
	for i in 17:
		var item: String = line[i % line.size()]
		var x := -28.4 + i * 0.98
		kit.prop(item, Vector3(x, 0, -110.85))
		if item == "kitchenStove":
			kit.food("pot-stew" if i % 2 else "pan-stew", Vector3(x, 1.0, -110.85), i * 1.3, 0.75)
		elif item == "kitchenCabinet":
			kit.food("cutting-board" if i % 3 else "steamer", Vector3(x, 1.0, -110.8), 0.0, 0.7)
	y._solid_box(Vector3(-20.5, 0.6, -110.9), Vector3(17.0, 1.2, 0.95))
	y.box("metal", Vector3(-20.5, 2.75, -110.7), Vector3(17.0, 0.5, 1.4), Color(0.6, 0.62, 0.62), false)
	y.tube("metal", Vector3(-24, 3.0, -110.8), Vector3(-24, 5.0, -110.8), 0.28, Color(0.55, 0.57, 0.57))
	y.tube("metal", Vector3(-16, 3.0, -110.8), Vector3(-16, 5.0, -110.8), 0.28, Color(0.55, 0.57, 0.57))
	y.box("concrete", Vector3(-19.0, 0.5, -107.4), Vector3(14.0, 1.0, 0.7), TILE)
	y.box("metal", Vector3(-19.0, 1.03, -107.35), Vector3(14.2, 0.07, 1.0), Color(0.66, 0.68, 0.68), false)
	y.box("metal", Vector3(-19.0, 0.86, -106.75), Vector3(13.6, 0.05, 0.34), Color(0.66, 0.68, 0.68), false)
	for i in 9:
		kit.food(["steamer", "loaf", "bowl-broth", "pan-stew", "plate-dinner", "bread"][i % 6], Vector3(-25.2 + i * 1.5, 1.08, -107.4), i * 0.7, 0.6)
	for i in 5:
		Works._trim(site, -24.6 + i * 2.8, -23.6 + i * 2.8, 2.7, 2.78, -107.5, -107.3, lamp)
		Works._trim(site, -24.12 + i * 2.8, -24.08 + i * 2.8, 2.78, 5.0, -107.42, -107.38, dark)
	y.sign_board("SOUP  2     NOODLES  4     BREAD  1     TEA  FREE", Vector3(-19.0, 3.5, -107.3), 0.0, 0.36)
	for i in 3:
		crowd.add("work", Life._look(rng, i == 1, false), Vector3(-24.5 + i * 5.0, 0, -108.7), PI if i != 1 else 0.0)
	# People waiting with trays, in a line along the rail.
	for i in 4:
		crowd.add(["idle", "phone", "idle", "idle"][i], Life._look(rng, i % 2 == 0, false), Vector3(-13.5 - i * 1.5, 0, -106.0), PI * 0.5 if i else 0.0)
	# Refectory tables, benches both sides, two in every bay.
	var t := 0
	for x: float in [-22.5, -12.0, 23.5]:
		for z: float in [-101.5, -97.5, -89.0, -85.5]:
			if x < -20.0 and z > -101.0 and z < -84.9:
				continue     # the old counter and its shelves
			_board(kit, y, crowd, rng, Vector3(x, 0, z), t)
			t += 1
	for z: float in [-101.0, -105.5]:
		_board(kit, y, crowd, rng, Vector3(12.5, 0, z), t)
		t += 1
	# The corner by the door: settees round a set, a library, a noticeboard.
	kit.prop("loungeSofa", Vector3(24.6, 0, -78.2), PI)
	kit.prop("loungeSofa", Vector3(28.4, 0, -80.4), -PI * 0.5)
	kit.prop("tableCoffee", Vector3(25.6, 0, -80.2))
	kit.prop("cabinetTelevision", Vector3(22.0, 0, -80.4), PI * 0.5)
	kit.prop("televisionVintage", Vector3(22.0, 0.62, -80.4), PI * 0.5)
	kit.prop("lampRoundFloor", Vector3(28.6, 0, -77.6))
	kit.prop("rugRectangle", Vector3(25.4, 0.02, -80.0), 0.0, 1.0)
	for i in 5:
		kit.prop("bookcaseOpen" if i % 2 else "bookcaseClosedWide", Vector3(8.4 + i * 1.7, 0, -77.0), PI)
	y._solid_box(Vector3(11.8, 0.95, -77.0), Vector3(8.4, 1.9, 0.6))
	y._solid_box(Vector3(24.6, 0.35, -78.1), Vector3(2.4, 0.7, 0.9))
	y._solid_box(Vector3(28.5, 0.35, -80.4), Vector3(0.9, 0.7, 2.4))
	kit.prop("pottedPlant", Vector3(4.4, 0, -77.3))
	kit.prop("pottedPlant", Vector3(-4.4, 0, -77.3))
	kit.prop("trashcan", Vector3(-8.6, 0, -105.9))
	y.box("paint", Vector3(-12.0, 2.1, -76.72), Vector3(5.0, 1.6, 0.08), TIMBER * 0.7, false)
	for i in 14:
		y.box("paint", Vector3(-14.1 + (i % 7) * 0.7, 1.75 + (i / 7) * 0.7, -76.78), Vector3(0.46, 0.56 - (i % 3) * 0.1, 0.02),
			[Color(0.85, 0.82, 0.72), Color(0.75, 0.42, 0.3), Color(0.35, 0.55, 0.6), Color(0.86, 0.7, 0.34)][(i * 3) % 4], false)
	y.sign_board("COMMONS NOTICES", Vector3(-12.0, 3.15, -76.72), PI, 0.24)
	# A line of bunting, enamel lamps over the tables, fans between them.
	for x: float in [-23.5, -12.0, 12.0, 23.5]:
		for z: float in [-100.0, -87.5]:
			Works._trim(site, x - 0.45, x + 0.45, 3.05, 3.13, z - 0.45, z + 0.45, dark)
			Works._trim(site, x - 0.3, x + 0.3, 2.99, 3.05, z - 0.3, z + 0.3, lamp)
			Works._trim(site, x - 0.02, x + 0.02, 3.13, 5.0, z - 0.02, z + 0.02, dark)
		Builder.add_arena_fill(site.root, Vector3(x, 2.9, -94.0), Color(1.0, 0.74, 0.46), 13.0)
	for i in 34:
		var x := -28.0 + i * 1.7
		Works._trim(site, x, x + 0.5, 3.55 - 0.18 * absf(sin(i * 0.52)), 3.95 - 0.18 * absf(sin(i * 0.52)), -92.02, -92.0, Works._m(Works.CLOTH[i % Works.CLOTH.size()]))
	Builder.add_arena_fill(site.root, Vector3(-19, 2.4, -108.6), Color(1.0, 0.8, 0.56), 9.0)
	Graffiti.spray(site.root, "piece_chimi", Vector3(20.0, 2.9, -111.4), Vector3.BACK, Vector2(6.0, 2.4))

# A long table laid for a meal, with a bench on each side and some of its places taken.
static func _board(kit, y, crowd, rng: RandomNumberGenerator, at: Vector3, n: int) -> void:
	y.table(at, Vector2(5.4, 1.0), 0.0, TIMBER)
	for side: float in [-1.0, 1.0]:
		var z := at.z + side * 0.95
		y.box("paint", Vector3(at.x, 0.44, z), Vector3(5.2, 0.07, 0.36), TIMBER * 0.85, false)
		for lx: float in [-2.2, 0.0, 2.2]:
			y.box("metal", Vector3(at.x + lx, 0.2, z), Vector3(0.08, 0.4, 0.3), Color(0.2, 0.21, 0.22), false)
		y._solid_box(Vector3(at.x, 0.23, z), Vector3(5.2, 0.44, 0.36))
		for seat in 5:
			var x := at.x - 2.1 + seat * 1.05
			var taken := (seat * 3 + n * 2 + int(side)) % 4 == 0
			if taken or (seat + n) % 3 == 0:
				kit.food(["bowl-soup", "plate-dinner", "cup-coffee", "bowl-broth"][(seat + n) % 4], Vector3(x, 0.8, at.z + side * 0.26), seat * 1.1, 0.42)
			if taken:
				crowd.sit(Life._look(rng, rng.randf() < 0.5, false), Vector3(x, 0.475, z), 0.0 if side > 0.0 else PI, seat % 2 == 0, 0.475, 0.18)

# ---------------------------------------------------------------- the motor pools

static func _pool(site, y, k: int) -> void:
	var out := -1.0 if k == 0 else 1.0
	var cx := 122.0 * out
	var cz := 95.0 if k == 0 else -95.0
	y.at(0, 0, 0)
	var iron := Color(0.24, 0.26, 0.28)
	for side: float in [-1.0, 1.0]:
		var face := cz + side * 11.5
		var into := -side
		var yaw := 0.0 if side < 0.0 else PI
		# Posts, a kerb, a painted band and a coping break the sheet up into bays.
		for i in 8:
			var u := -14.0 + i * 5.8
			y.box("metal", Vector3(cx + out * u, 2.5, face + into * 0.1), Vector3(0.28, 5.0, 0.24), iron, false)
		y.box("concrete", Vector3(cx + out * 6.0, 0.16, face + into * 0.13), Vector3(43.0, 0.32, 0.26), PALE * 0.8, false)
		y.box("paint", Vector3(cx + out * 6.0, 1.3, face + into * 0.02), Vector3(43.0, 0.2, 0.04), Color(0.72, 0.52, 0.16), false)
		y.box("metal", Vector3(cx + out * 6.0, 5.08, face - into * 0.45), Vector3(44.0, 0.16, 1.3), iron, false)
		# The mechanics' side and the stores side, kept against the wall and off the spawns.
		if side < 0.0:
			y.workbench(Vector3(cx + out * -11.0, 0, face + into * 0.55), yaw)
			y.tyres(Vector3(cx + out * -7.6, 0, face + into * 0.6), 4)
			y.tyres(Vector3(cx + out * -6.7, 0, face + into * 0.7), 2)
			y.drums(Vector3(cx + out * 13.2, 0, face + into * 1.0), 4)
			y.person("work", Vector3(cx + out * -11.0, 0, face + into * 1.35), yaw)
		else:
			y.pallet(Vector3(cx + out * 13.2, 0, face + into * 0.9), 1, yaw)
			y.tyres(Vector3(cx + out * 0.4, 0, face + into * 0.6), 5)
			y.tyres(Vector3(cx + out * 1.4, 0, face + into * 0.6), 3)
			y.bench(Vector3(cx + out * -8.5, 0, face + into * 0.5), PI + yaw, 1)
			for i in 6:
				y.box("metal", Vector3(cx + out * (-12.8 + i * 0.52), 0.95, face + into * 0.32), Vector3(0.48, 1.9, 0.44), Color(0.25, 0.38, 0.42) if i % 3 else Color(0.5, 0.33, 0.2))
		# Bay numbers stencilled where the machines stand, and the crews' own work between posts.
		Works._say(site, "POOL %d" % (k * 2 + (1 if side < 0.0 else 2)), Vector3(cx + out * 6.3, 3.3, face + into * 0.03), yaw, 0.7, Color("d9cfa8"))
		var names: Array = [["piece_greedo", "tag_peta"], ["old_dixon", "tag_slooma"], ["piece_gooch", "tag_chimi"], ["old_hellman", "tag_doz"]][k * 2 + int(side > 0.0)]
		Graffiti.spray(site.root, names[0], Vector3(cx + out * 0.4, 3.0, face), Vector3(0, 0, into), Vector2(4.6, 2.6))
		Graffiti.spray(site.root, names[1], Vector3(cx + out * 17.9, 2.5, face), Vector3(0, 0, into), Vector2(3.0, 1.3))
	_lift(site, y, cx - out * 10.5, cz, k)
	# Oil on the slab under each stand.
	for spot in [Vector3(4, 0, 0), Vector3(4, 0, -7), Vector3(4, 0, 7), Vector3(-6, 0, 2)]:
		Works._trim(site, cx + out * spot.x - 0.9, cx + out * spot.x + 0.9, 0.0, 0.012, cz + spot.z - 0.5, cz + spot.z + 0.6, Works._m(Color("15171a"), 0.2, 0.35))
	y.light(Vector3(cx + out * 2.0, 6.2, cz), Vector3(cx + out * 2.0, 0, cz + 1.0), 20.0, 5.0)

# In the dead ground between the stands and the back gate: a tin roof on posts with a car up on the
# lift, its engine out on the hoist, and whoever is under it. The way to the gate stays open round it.
static func _lift(site, y, x: float, z: float, k: int) -> void:
	y.at(x, 0, z, 0.0)
	y.shed(Vector3.ZERO, 8.4, 9.6, 4.9, [Color(0.36, 0.44, 0.42), Color(0.50, 0.30, 0.22)][k], ["LOWLINE MOTOR CO-OP", "NO CREDIT  NO KEYS"][k])
	for s in [-1.0, 1.0]:
		y.box("metal", Vector3(s * 1.55, 1.7, 0), Vector3(0.34, 3.4, 0.5), Color(0.74, 0.52, 0.14))
		y.box("concrete", Vector3(s * 1.55, 0.06, 0), Vector3(0.8, 0.12, 1.1), PALE * 0.7, false)
		for d in [-1.0, 1.0]:
			y.box("metal", Vector3(s * 1.1, 1.86, d * 0.9), Vector3(0.14, 0.12, 1.5), Color(0.22, 0.23, 0.25), false, Vector3(0, s * d * 0.5, 0))
	y.box("metal", Vector3(0, 3.42, 0), Vector3(3.5, 0.14, 0.3), Color(0.74, 0.52, 0.14), false)
	var c = load("res://vault/city_kit.gd").new(site.root, 881 + k, 0.9)
	c.setup(null, null, null)
	c.at(x, 1.94, z, 0.0)
	c.car(Vector3.ZERO, 0.0, [2, 0][k], [3, 5][k], 0.94)
	c.commit()
	y._solid_box(Vector3(0, 2.7, 0), Vector3(1.9, 1.4, 4.2))
	# The engine, on a chain from an A-frame.
	for s in [-0.8, 0.8]:
		for d in [-0.55, 0.55]:
			y.tube("metal", Vector3(-3.0 + d, 0, 2.9 + s), Vector3(-3.0, 2.3, 2.9 + s), 0.05, Color(0.62, 0.20, 0.12), false, 6)
	y.tube("metal", Vector3(-3.0, 2.3, 2.0), Vector3(-3.0, 2.3, 3.8), 0.06, Color(0.62, 0.20, 0.12), false, 6)
	y.tube("metal", Vector3(-3.0, 1.45, 2.9), Vector3(-3.0, 2.3, 2.9), 0.025, Yard.DARK, false, 4)
	y.box("metal", Vector3(-3.0, 1.1, 2.9), Vector3(0.55, 0.6, 0.75), Color(0.30, 0.31, 0.32))
	y.box("metal", Vector3(-3.0, 1.45, 2.9), Vector3(0.36, 0.14, 0.7), Color(0.55, 0.16, 0.10), false)
	y.workbench(Vector3(2.9, 0, -4.1), 0.0)
	y.tyres(Vector3(-3.3, 0, -3.9), 4)
	y.drums(Vector3(3.2, 0, 3.7), 3)
	y.person("work", Vector3(0.0, 0, 0.8), PI)
	y.person("idle", Vector3(-1.9, 0, 3.4), -PI * 0.5)
	y.at(0, 0, 0)

# ---------------------------------------------------------------- the viaduct

static func _deck(site) -> void:
	var y := Works.DECK_Y
	var z0 := Works.DECK_Z - 6.55
	var z1 := Works.DECK_Z + 6.55
	var tar := Works._m(Color("34363a"), 0.0, 0.95)
	var patch := Works._m(Color("25272a"), 0.0, 0.95)
	var worn := Works._m(Color("44464a"), 0.0, 0.95)
	var white := Works._m(Color("b9b6aa"), 0.0, 0.9)
	var grate := Works._m(Color("17191b"), 0.5, 0.6)
	# Tarmac in lengths between the joints, not one pour, with wheel tracks and edge lines.
	var x := -110.0
	var n := 0
	while x < 109.0:
		Works._trim(site, x + 0.05, x + 19.95, y, y + 0.008, z0, z1, tar if n % 2 else Works._m(Color("3a3c3f"), 0.0, 0.95))
		for z: float in [-4.4, -2.5, 2.5, 4.4]:
			Works._trim(site, x + 0.05, x + 19.95, y, y + 0.012, Works.DECK_Z + z - 0.28, Works.DECK_Z + z + 0.28, worn)
		x += 20.0
		n += 1
	for z: float in [-5.7, 5.7]:
		Works._trim(site, -110.0, 110.0, y, y + 0.018, Works.DECK_Z + z - 0.07, Works.DECK_Z + z + 0.07, white)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4410
	for i in 26:
		var px := -104.0 + i * 8.2 + rng.randf_range(-2.0, 2.0)
		var pz := Works.DECK_Z + rng.randf_range(-4.6, 4.6)
		var w := rng.randf_range(0.8, 2.6)
		Works._trim(site, px - w, px + w, y, y + 0.015, pz - 0.6, pz + 0.5, patch)
	for i in 14:
		var gx := -103.0 + i * 16.0
		Works._trim(site, gx - 0.45, gx + 0.45, y, y + 0.02, z1 - 0.42, z1 - 0.06, grate)
	# The parapets have been written on for years. They are waist high, so the work is small.
	for i in 6:
		var near := i % 2 == 0
		Graffiti.spray(site.root, Graffiti.tag(i + 3), Vector3(-90.0 + i * 33.0, y + 0.56, z0 - 0.05 if near else z1 + 0.05), Vector3.BACK if near else Vector3.FORWARD, Vector2(2.6, 0.8))
	# And the columns under it, on the faces away from the ladders and the bay numbers.
	for i in Works.COLUMNS.size():
		if i % 3 != 2:
			Graffiti.spray(site.root, ["tag_gleegack", "old_doz", "tag_skullfuck", "tag_hellman", "stencil_gooch", "tag_2", "tag_dixon", "tag_greedo"][i],
				Vector3(Works.COLUMNS[i], 2.2, Works.DECK_Z - 2.9), Vector3.FORWARD, Vector2(1.6, 1.3))
