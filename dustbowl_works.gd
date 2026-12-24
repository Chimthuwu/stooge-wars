extends RefCounted
# Who lives off the Divide: a truck stop, a railhead with an ore train, a caravan camp, a solar farm,
# a water farm, a breaker's yard and a row of rooms for the night. Each stands on ground none of the
# roads, foot routes, spawns or towns use, on slabs levelled to the land.
const Kit := preload("res://yard_kit.gd")
const Dust := preload("res://dustbowl_divide.gd")
const Graffiti := preload("res://graffiti.gd")
const ORE := Color(0.62, 0.40, 0.27)
const ADOBE := Color(0.74, 0.58, 0.42)

static func build(root: Node3D) -> Array:
	var k := Kit.new(root, 7070, 1.0)
	_truck_stop(k, root)
	_railhead(k)
	_caravans(k)
	_solar(k)
	_water_farm(k)
	_breakers(k, root)
	_rooms(k)
	k.commit()
	return k.ramps

static func _land(x: float, z: float) -> float:
	return Dust.ground(x, z)

# Things that stand straight on the sand, one by one.
static func _on(k, x: float, z: float, yaw := 0.0) -> void:
	k.at(x, _land(x, z), z, yaw)

static func _truck_stop(k, root: Node3D) -> void:
	k.pad(211, -65, 30, 22, _land)
	k.diner(Vector3(-5, 0, -5.5), "HALFWAY EATS")
	k.shed(Vector3(5.5, 0, 6.0), 14.0, 7.0, 4.6, Color(0.60, 0.20, 0.13), "FUEL")
	for x in [2.0, 9.0]:
		k.box("concrete", Vector3(x, 0.09, 6.0), Vector3(3.2, 0.18, 1.2), Kit.CONC)
		k.fuel_pump(Vector3(x - 0.7, 0.18, 6.0))
		k.fuel_pump(Vector3(x + 0.7, 0.18, 6.0))
	k.tank(Vector3(11.6, 0, -6.5), 1.7, 3.4, Color(0.78, 0.70, 0.56), "FUEL")
	k.bench(Vector3(-10.8, 0, 0.2), PI, 2)
	k.table(Vector3(-10.8, 0, 1.2), Vector2(1.8, 0.7))
	k.person("work", Vector3(3.6, 0, 7.6), 0.3)
	k.person("idle", Vector3(-3.4, 0, 1.6), PI + 0.4)
	k.person("phone", Vector3(-1.8, 0, 2.4), 1.4)
	k.person("walk", Vector3(-12, 0, 4.0), 0.0, Vector3(-1, 0, 3.2), 1.1)
	k.box("concrete", Vector3(-14.2, 1.1, 5), Vector3(0.3, 2.2, 9), ADOBE)
	Graffiti.spray(root, "piece_peta", k.frame * Vector3(-14.04, 1.15, 5), Vector3.RIGHT, Vector2(4.6, 1.9), Vector3.UP, 0.05)
	Graffiti.spray(root, "tag_greedo", k.frame * Vector3(-14.36, 1.2, 6), Vector3.LEFT, Vector2(3.0, 1.4), Vector3.UP, 0.05)
	# The board you see from the road.
	k.tube("metal", Vector3(13.6, 0, 9.6), Vector3(13.6, 9.5, 9.6), 0.2, Kit.RUST, true)
	k.sign_board("EAT", Vector3(13.6, 9.6, 9.9), 0.0, 1.3, Color(1.0, 0.85, 0.55), Color(0.60, 0.18, 0.12))
	k.sign_board("LAST FUEL", Vector3(13.6, 7.6, 9.9), 0.0, 0.7, Color(1.0, 0.95, 0.8), Color(0.18, 0.40, 0.40))
	_on(k, 214, -88, 0.3)
	k.dumper(Vector3.ZERO, 0.0, Color(0.72, 0.30, 0.16), ORE)

# West plain: the ore comes down by belt and leaves by rail.
static func _railhead(k) -> void:
	k.pad(-230, -86, 14, 66, _land, Color(0.66, 0.54, 0.42))
	var keep: Transform3D = k.frame
	k.frame = keep * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(3.2, 0, 0))
	k.track(65.0)
	for x in [-9.0, -1.6, 5.8]:
		k.wagon(Vector3(x, 0.2, 0), Kit.RUST, ORE)
	# A shunter at the head of them.
	k.box("metal", Vector3(14.2, 1.7, 0), Vector3(4.6, 1.5, 1.9), Color(0.22, 0.44, 0.44))
	k.box("metal", Vector3(17.6, 2.2, 0), Vector3(2.2, 2.5, 2.3), Color(0.24, 0.48, 0.47))
	k.box("paint", Vector3(17.6, 2.8, 0), Vector3(2.24, 0.8, 2.34), Color(0.10, 0.14, 0.16), false)
	k.box("metal", Vector3(17.6, 3.55, 0), Vector3(2.6, 0.15, 2.6), Kit.DARK, false)
	k.box("metal", Vector3(15.4, 0.8, 0), Vector3(7.0, 0.5, 2.0), Kit.DARK, false)
	for x in [12.8, 14.4, 16.6, 18.2]:
		for s in [-0.72, 0.72]:
			k.tube("metal", Vector3(x, 0.58, s - 0.08), Vector3(x, 0.58, s + 0.08), 0.42, Kit.DARK * 1.4, false, 12)
	k.tube("metal", Vector3(12.8, 2.4, 0), Vector3(12.8, 3.4, 0), 0.16, Kit.RUST)
	for s in [-32.0, 32.0]:
		k.box("paint", Vector3(s, 0.7, 0), Vector3(0.5, 1.2, 2.4), Kit.RUST)
	k.frame = keep
	# Hopper over the track, fed from the heap.
	for z in [1.6, 7.6]:
		for x in [0.9, 5.5]:
			k.box("metal", Vector3(x, 2.6, z), Vector3(0.3, 5.2, 0.3), Kit.RUST)
	k.box("metal", Vector3(3.2, 6.3, 4.6), Vector3(5.2, 2.4, 6.6), Kit.RUST * 1.1)
	k.box("metal", Vector3(3.2, 4.8, 4.6), Vector3(2.6, 0.9, 3.4), Kit.DARK)
	k.cabin(Vector3(-3.6, 0, 22), PI * 0.5, Color(0.70, 0.40, 0.26), "RAILHEAD")
	k.bench(Vector3(-0.2, 0, 15), PI * 0.5 + PI, 2)
	k.person("idle", Vector3(-1.4, 0, 12.6), -PI * 0.5)
	k.person("work", Vector3(0.6, 0, -8.6), -PI * 0.5)
	k.person("walk", Vector3(0.0, 0, -24), 0.0, Vector3(0.0, 0, 8), 1.0)
	k.pallet(Vector3(-4.6, 0, -4), 3)
	k.pallet(Vector3(-4.6, 0, -6), 0)
	k.pallet(Vector3(-4.4, 0, -8), 1, 0.2)
	var mouth: Vector3 = k.frame * Vector3(3.6, 7.9, 4.6)
	k.at(-207, _land(-207, -62), -62)
	k.heap(Vector3.ZERO, 8.0, 4.8, ORE)
	k.at(0, 0, 0)
	k.conveyor(Vector3(-213.0, _land(-213, -67) + 0.8, -67.0), mouth, Kit.RUST, ORE)
	_on(k, -216, -55, 2.6)
	k.digger(Vector3.ZERO, 0.0)
	_on(k, -214, -114, 1.4)
	k.dumper(Vector3.ZERO, 0.0, Kit.YELLOW, ORE)

# On the west mesa: people who came for a season and stayed for the view.
static func _caravans(k) -> void:
	var spots := [[-226.0, -170.0, 0.3, Color(0.58, 0.66, 0.62)], [-210.0, -164.0, -0.7, Color(0.76, 0.56, 0.38)], [-205.0, -146.0, -1.7, Color(0.66, 0.68, 0.70)],
		[-231.0, -147.0, 1.5, Color(0.72, 0.40, 0.30)], [-193.0, -157.0, 2.9, Color(0.50, 0.60, 0.48)]]
	for i in spots.size():
		var s: Array = spots[i]
		k.pad(s[0], s[1], 9.0, 9.0, _land, Color(0.70, 0.58, 0.44))
		k.frame = k.frame * Transform3D(Basis(Vector3.UP, s[2]), Vector3.ZERO)
		k.trailer(Vector3(0, 0, -1.4), 0.0, s[3])
		k.bench(Vector3(-1.2, 0, 2.2), PI, 1)
		if i % 2 == 0:
			k.person("idle", Vector3(1.9, 0, 1.6), PI)
		else:
			k.drums(Vector3(2.9, 0, 2.6), 3)
			k.person("smoke", Vector3(0.9, 0, 1.4), PI + 0.5)
	# The fire they all come out to.
	k.pad(-218, -153, 8, 8, _land, Color(0.62, 0.50, 0.38))
	k.brazier(Vector3.ZERO)
	for i in 4:
		var a := i * PI * 0.5 + 0.4
		k.bench(Vector3(sin(a) * 2.6, 0, cos(a) * 2.6), a, 1 + i % 2)
	k.person("talk", Vector3(1.1, 0, 0.9), 0.8)
	k.person("dance", Vector3(-1.2, 0, 0.7), 1.0)

static func _solar(k) -> void:
	for r in 3:
		for c in 5:
			var x := -240.0 + c * 9.0
			var z := 66.0 + r * 11.0
			_on(k, x, z)
			for s in [-2.6, 2.6]:
				k.box("metal", Vector3(s, 0.8, 0), Vector3(0.16, 2.6, 0.16), Kit.DARK * 1.5, false)
			k.box("paint", Vector3(0, 2.0, 0), Vector3(7.2, 0.1, 3.8), Color(0.07, 0.11, 0.20), true, Vector3(0.5, 0, 0))
			for i in 7:
				k.box("metal", Vector3(-3.6 + i * 1.2, 2.0, 0), Vector3(0.05, 0.13, 3.84), Kit.STEEL * 1.3, false, Vector3(0.5, 0, 0))
			for i in 3:
				k.box("metal", Vector3(0, 2.0 - sin(0.5) * (-1.9 + i * 1.9), cos(0.5) * (-1.9 + i * 1.9)), Vector3(7.2, 0.13, 0.05), Kit.STEEL * 1.3, false, Vector3(0.5, 0, 0))
	k.pad(-206, 104, 16, 9, _land)
	k.container(Vector3(-0.5, 0, -2.4), 0.0, Color(0.80, 0.76, 0.66))
	k.generator(Vector3(4.6, 0, 2.2), 0.0, Color(0.80, 0.76, 0.66))
	k.sign_board("DIVIDE POWER CO-OP", Vector3(-0.5, 2.1, -1.06), 0.0, 0.42)
	k.workbench(Vector3(-5.2, 0, 2.6), PI)
	k.person("work", Vector3(-5.2, 0, 1.7), PI)
	k.person("work", Vector3(4.6, 0, 3.8), 0.0)
	_on(k, -217.5, 71.5)
	k.person("idle", Vector3.ZERO, 0.4)

static func _water_farm(k) -> void:
	k.pad(222, 84, 22, 30, _land)
	k.tank(Vector3(-6.5, 0, -10), 2.6, 4.4, Color(0.42, 0.56, 0.56), "WATER")
	k.tank(Vector3(0.0, 0, -10), 2.6, 4.4, Color(0.42, 0.56, 0.56), "WATER")
	k.tube("metal", Vector3(-6.5, 0.6, -7.2), Vector3(-6.5, 0.6, 9), 0.12, Kit.STEEL, false)
	# Growing tunnels: hoops and green rows.
	for t in 2:
		var x := -4.5 + t * 9.0
		for i in 6:
			var z := -4.0 + i * 3.2
			for h in 8:
				var a := PI * h / 8.0
				var b := PI * (h + 1) / 8.0
				k.tube("metal", Vector3(x - cos(a) * 3.0, sin(a) * 2.7, z), Vector3(x - cos(b) * 3.0, sin(b) * 2.7, z), 0.05, Kit.CONC * 1.3, false, 5)
		k.tube("metal", Vector3(x, 2.7, -4), Vector3(x, 2.7, 12), 0.05, Kit.CONC * 1.3, false, 5)
		for s in [-1.7, 1.7]:
			k.box("paint", Vector3(x + s, 0.4, 4), Vector3(1.3, 0.8, 15.5), Kit.WOOD)
			for i in 20:
				var z := -3.4 + i * 0.78
				var tall := 0.35 + 0.16 * float((i * 7 + t) % 4)
				var green := Color(0.20, 0.44, 0.18) * (0.8 + 0.12 * float(i % 4))
				var root := Vector3(x + s + 0.24 * sin(i * 2.0), 0.78, z)
				k.drum("paint", root, 0.12, 0.36, tall * 0.6, green * 0.85, false, 7)
				k.drum("paint", root + Vector3.UP * tall * 0.6, 0.36, 0.14, tall * 0.5, green, false, 7)
		k.box("glow", Vector3(x, 2.6, 4), Vector3(0.12, 0.05, 12), Color(1.0, 0.72, 0.86), false)
		k.light(Vector3(x, 2.6, 4), Vector3(x, 0, 4), 8.0, 2.5, Color(1.0, 0.72, 0.80), 72.0)
		k.person("work", Vector3(x, 0, 1.0 + t * 4), PI * 0.5)
	k.person("walk", Vector3(0, 0, -6.0), 0.0, Vector3(0, 0, 11), 0.8)
	k.pallet(Vector3(8.6, 0, -11), 2)
	k.pallet(Vector3(8.6, 0, -9.4), 0)
	k.sign_board("GREEN MILE  PRODUCE", Vector3(4.6, 2.2, -13.0), PI, 0.5, Color(0.95, 0.9, 0.7), Color(0.18, 0.36, 0.2))
	for x in [2.0, 7.2]:
		k.box("paint", Vector3(x, 1.2, -12.9), Vector3(0.14, 2.4, 0.14), Kit.WOOD)

static func _breakers(k, root: Node3D) -> void:
	k.pad(-39, 32, 34, 20, _land, Color(0.64, 0.52, 0.40))
	k.shed(Vector3(-9, 0, -4), 14.0, 8.0, 4.8, Color(0.50, 0.32, 0.22), "BREAKER'S")
	k.workbench(Vector3(-13.5, 0, -6.5))
	k.person("work", Vector3(-13.5, 0, -5.6), 0.0)
	# A hull with its panels off, and a stack of what others left.
	k.box("metal", Vector3(-7, 1.0, -4), Vector3(4.4, 0.7, 1.9), Color(0.30, 0.44, 0.50), true, Vector3(0, 0.2, 0))
	k.box("metal", Vector3(-6.9, 1.5, -4), Vector3(2.0, 0.6, 1.6), Kit.DARK, false, Vector3(0, 0.2, 0))
	for s in [-1.5, 1.5]:
		k.box("concrete", Vector3(-7 + s, 0.32, -4), Vector3(0.5, 0.64, 1.4), Kit.CONC, false)
	k.person("work", Vector3(-7.2, 0, -2.2), 0.0)
	for i in 3:
		for j in 3 - i % 2:
			var hue: Color = [Kit.RUST, Color(0.40, 0.46, 0.42), Color(0.66, 0.44, 0.20)][(i + j) % 3]
			var p := Vector3(4 + i * 5.4, 0.55 + j * 1.05, -5.6)
			k.box("metal", p, Vector3(4.3, 0.62, 1.8), hue, true, Vector3(0.03 * (j - 1), 0.08 * (i - j), 0))
			k.box("metal", p + Vector3(0.2, 0.42, 0), Vector3(2.1, 0.42, 1.55), hue * 0.8, false, Vector3(0, 0.08 * (i - j), 0))
	for i in 5:
		k.tyres(Vector3(-15.4 + i * 1.3, 0, 7.6 + 0.3 * (i % 2)), 2 + (i * 3) % 4)
	k.container(Vector3(9.5, 0, 6.6), 0.0, Color(0.34, 0.48, 0.44), true)
	k.digger(Vector3(-1.5, 0, 5.5), 0.3, Color(0.78, 0.48, 0.18))
	k.box("metal", Vector3(16.8, 1.1, 0), Vector3(0.12, 2.2, 14), Kit.RUST * 1.1)
	k.box("metal", Vector3(16.7, 1.1, 0), Vector3(0.05, 2.1, 13.6), Kit.RUST * 0.9, false)
	Graffiti.spray(root, "old_gleegack", k.frame * Vector3(16.87, 1.1, 2), Vector3.RIGHT, Vector2(5.0, 1.8), Vector3.UP, 0.05)
	k.bench(Vector3(2.6, 0, 8.4), 0.0, 2)
	k.person("talk", Vector3(2.4, 0, 6.6), PI)

# On the east mesa: four rooms and an office under one roof.
static func _rooms(k) -> void:
	k.pad(218, -152, 40, 12, _land)
	for i in 4:
		k.cabin(Vector3(-15 + i * 10.0, 0, -3.4), 0.0, [ADOBE, ADOBE * 1.06][i % 2], ["OFFICE", "ROOM 1", "ROOM 2", "ROOM 3"][i], i == 0)
	k.box("metal", Vector3(0, 3.1, 0.2), Vector3(39, 0.12, 3.6), Color(0.60, 0.24, 0.15))
	for i in 9:
		k.tube("metal", Vector3(-19 + i * 4.75, 0, 1.8), Vector3(-19 + i * 4.75, 3.1, 1.8), 0.08, Kit.WOOD, true)
	for x in [-16.5, 3.5, 13.5]:
		k.bench(Vector3(x, 0, -0.9), PI, 1)
	k.person("idle", Vector3(-9.8, 0, 0.4), PI)
	k.person("smoke", Vector3(8.0, 0, 0.6), PI - 0.4)
	k.person("walk", Vector3(-18, 0, 3.6), 0.0, Vector3(18, 0, 3.6), 1.1)
	k.tube("metal", Vector3(-19.2, 0, 5), Vector3(-19.2, 6.4, 5), 0.16, Kit.RUST, true)
	k.sign_board("DIVIDE MOTEL", Vector3(-15.6, 6.0, 5.2), 0.0, 0.8, Color(1.0, 0.82, 0.55), Color(0.18, 0.40, 0.40))
	k.sign_board("VACANCY", Vector3(-17.0, 4.6, 5.2), 0.0, 0.5, Color(1.0, 0.45, 0.3), Kit.DARK)
