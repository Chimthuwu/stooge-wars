extends RefCounted
# Swine Country round the compound: Southern Discomfort (the family home), Porkatory (where the
# processing is done), the Hog Gospel chapel, the Deliverance fishing camp, The Hills Have Hogs on the
# levee, the roadside and the boardwalks. Each adds its own walks and weapon spots to the kit.

const B := preload("res://arena_builder.gd")
const Props := preload("res://destruction/props.gd")
const Streets := preload("res://vault/streets.gd")

# ---------------------------------------------------------------- Southern Discomfort
static func homestead(s, kit) -> void:
	var wood: StandardMaterial3D = kit.planks(s, Color(0.50, 0.52, 0.48))
	var pale: StandardMaterial3D = kit.planks(s, Color(0.66, 0.64, 0.56))
	var tin: StandardMaterial3D = kit.tin(s)
	var post: StandardMaterial3D = kit.planks(s, Color(0.34, 0.28, 0.22))
	var floor_y := 1.8
	# Up on posts, out of the floods.
	s.box(-146.0, -121.0, -38.0, -14.0, floor_y - 0.3, floor_y, pale)
	for x in [-145.6, -137.0, -129.0, -121.4]:
		for z in [-37.6, -26.0, -14.4]:
			s.box(x - 0.18, x + 0.18, z - 0.18, z + 0.18, 0.0, floor_y - 0.3, post)
	var top := floor_y + 3.6
	kit.wall(s, "x", -126.0, -36.0, -18.0, floor_y, top, wood, [[-28.5, -25.5]], [[-34.0, -31.0], [-23.0, -20.0]])
	kit.wall(s, "x", -144.0, -36.0, -18.0, floor_y, top, wood, [], [[-31.0, -27.0]])
	kit.wall(s, "z", -36.0, -144.0, -126.0, floor_y, top, wood, [], [[-139.0, -135.0]])
	kit.wall(s, "z", -18.0, -144.0, -126.0, floor_y, top, wood, [[-137.0, -134.0]])
	kit.wall(s, "x", -136.0, -36.0, -18.0, floor_y, top, wood, [[-24.0, -21.0]])
	s.box(-144.2, -125.8, -36.2, -17.8, top, top + 0.15, wood)
	kit.gable(s, -144.0, -126.0, -36.0, -18.0, top + 0.15, 2.6, tin)
	# The porch, the rockers and the boards nobody fixed.
	s.box(-126.0, -120.8, -38.0, -14.0, top - 0.5, top - 0.35, tin)
	for z in [-37.6, -30.0, -22.0, -14.4]:
		s.box(-121.2, -121.0, z - 0.1, z + 0.1, floor_y, top - 0.5, post)
	for z in [-37.6, -22.0]:
		s.box(-121.15, -121.05, z, z + 7.6, floor_y + 0.85, floor_y + 0.95, post)
	for z in [-33.0, -20.0]:
		_rocker(s, kit, Vector3(-123.4, floor_y, z))
	kit.say(s, "SOUTHERN DISCOMFORT", Vector3(-120.75, top - 0.05, -26.0), PI / 2, 0.42, Color("e8dcc0"))
	s.flight("Porch stairs", Vector3(-113.0, 0.0, -27.0), Vector3(-121.0, floor_y, -27.0), 3.4, pale)
	s.flight("Back stairs", Vector3(-135.5, 0.0, -8.0), Vector3(-135.5, floor_y, -14.0), 2.6, pale)
	# The family, on the wall, getting more like themselves every generation.
	for i in 5:
		var x := -134.2 + i * 1.7
		kit.picture(s, "portrait%d" % i, Vector3(x, floor_y + 2.2, -35.82), 0.0, 1.05, 1.35)
		kit.say(s, ["1889", "1921", "1954", "1987", "BABY"][i], Vector3(x, floor_y + 1.3, -35.8), 0.0, 0.18, Color("e8dcc0"))
	kit.table(s, Vector3(-131.0, floor_y, -27.0), 2.8, 1.3)
	for k in 4:
		B.add_detail_cylinder(s.root, "Plate", Vector3(-132.0 + k * 0.7, floor_y + 0.87, -27.0 + (k % 2) * 0.3 - 0.15), 0.18, 0.18, 0.03, s.m(Color("b9b4a2"), 0.1, 0.3))
	B.add_detail_cylinder(s.root, "Candle", Vector3(-131.0, floor_y + 1.05, -27.0), 0.05, 0.06, 0.4, kit.glow(s, Color("ffc36a"), 2.4))
	_cradle(s, kit, Vector3(-141.0, floor_y, -22.0))
	_cradle(s, kit, Vector3(-141.0, floor_y, -32.0))
	kit.say(s, "BLESS THIS LITTER", Vector3(-143.8, floor_y + 2.6, -24.0), PI / 2, 0.3, Color("e8dcc0"))
	_hoofprints(s, kit, Vector3(-131.0, floor_y + 0.01, -23.0), Vector3(-123.0, floor_y + 0.01, -27.0))
	_hoofprints(s, kit, Vector3(-119.0, 0.02, -26.0), Vector3(-108.0, 0.02, -34.0))
	# The yard: a garden gone to seed and the family's other bedrooms.
	for i in 3:
		var z := -50.0 + i * 3.0
		s.box(-134.0, -122.0, z, z + 1.4, 0.0, 0.14, kit.mud(s))
		for k in 7:
			B.add_detail_cylinder(s.root, "Gourd", Vector3(-133.0 + k * 1.6, 0.3, z + 0.7), 0.12, 0.3, 0.34, s.m(Color("6a5a18") if (k + i) % 3 else Color("3f2410"), 0.0, 0.8))
	kit.fence(s, Vector3(-152, 0, -2), Vector3(-152, 0, -14))
	kit.fence(s, Vector3(-152, 0, -14), Vector3(-140, 0, -14))
	kit.fence(s, Vector3(-140, 0, -2), Vector3(-140, 0, -8))
	s.box(-151.0, -147.0, -5.0, -3.0, 0.0, 0.5, tin)
	kit.say(s, "JUNIOR", Vector3(-139.85, 1.2, -5.0), PI / 2, 0.3, Color("e8dcc0"))
	Streets.vehicle(s, "Pick_Up_1", Vector3(-116.0, 0.0, -44.0), 0.9)
	kit.barrel(s, Vector3(-118.0, 0, -13.0))
	s.pickups.append({"kind": "shotgun", "pos": Vector3(-140.0, floor_y + 0.8, -19.5)})
	s.pickups.append({"kind": "health", "pos": Vector3(-129.0, floor_y + 0.8, -33.0)})
	kit.spots.append_array([Vector3(-139.0, floor_y + 0.9, -27.0), Vector3(-123.4, floor_y + 0.9, -26.0)])
	kit.walks.append_array([
		[Vector3(-110, 0.2, -27), Vector3(-113, 0.2, -27), Vector3(-121.4, floor_y + 0.2, -27), Vector3(-128, floor_y + 0.2, -27), Vector3(-135.5, floor_y + 0.2, -22.5), Vector3(-135.5, floor_y + 0.2, -14.6), Vector3(-135.5, 0.2, -7), Vector3(-120, 0.2, -6), Vector3(-110, 0.2, -10)],
		[Vector3(-135.5, floor_y + 0.2, -22.5), Vector3(-140, floor_y + 0.2, -24)],
		[Vector3(-110, 0.2, -30), Vector3(-116, 0.2, -38), Vector3(-108, 0.2, -34)],
	])

static func _rocker(s, kit, at: Vector3) -> void:
	var wood: StandardMaterial3D = kit.planks(s, Color(0.42, 0.30, 0.18))
	var mark := Props.begin(s)
	B.add_box(s.root, "Seat", at + Vector3(0, 0.5, 0), Vector3(0.8, 0.1, 0.8), wood)
	B.add_detail(s.root, "Back", at + Vector3(-0.42, 1.05, 0), Vector3(0.09, 1.1, 0.8), wood, Vector3(0, 0, 0.16))
	for dz in [-0.36, 0.36]:
		B.add_detail(s.root, "Runner", at + Vector3(0, 0.06, dz), Vector3(1.3, 0.09, 0.07), wood, Vector3(0, 0, 0.05))
		for dx in [-0.34, 0.34]:
			B.add_detail(s.root, "Leg", at + Vector3(dx, 0.28, dz), Vector3(0.07, 0.45, 0.07), wood)
	Props.end(mark, "furniture")

static func _cradle(s, kit, at: Vector3) -> void:
	var wood: StandardMaterial3D = kit.planks(s, Color(0.62, 0.52, 0.40))
	var mark := Props.begin(s)
	B.add_box(s.root, "Base", at + Vector3(0, 0.35, 0), Vector3(1.3, 0.12, 0.8), wood)
	for dz in [-0.42, 0.42]:
		B.add_detail(s.root, "Side", at + Vector3(0, 0.62, dz), Vector3(1.3, 0.45, 0.07), wood)
	for dx in [-0.68, 0.68]:
		B.add_detail(s.root, "End", at + Vector3(dx, 0.72, 0), Vector3(0.08, 0.66, 0.86), wood)
	B.add_detail(s.root, "Straw", at + Vector3(0, 0.46, 0), Vector3(1.1, 0.12, 0.66), kit.planks(s, Color(0.78, 0.66, 0.30)))
	Props.end(mark, "furniture")

# Cloven prints, two by two, walking from one spot to another. Some are far too big.
static func _hoofprints(s, kit, from: Vector3, to: Vector3) -> void:
	var muck: StandardMaterial3D = s.m(Color("170f08"), 0.2, 0.4)
	var along := (to - from).normalized()
	var side := along.cross(Vector3.UP).normalized()
	var yaw := atan2(along.x, along.z)
	for i in int(from.distance_to(to) / 0.7):
		var at := from + along * i * 0.7 + side * (0.22 if i % 2 else -0.22)
		for half in [-0.07, 0.07]:
			B.add_detail(s.root, "Hoof", at + side * half, Vector3(0.09, 0.008, 0.22), muck, Vector3(0, yaw + half, 0))

# ---------------------------------------------------------------- Porkatory
static func porkatory(s, kit) -> void:
	var tin: StandardMaterial3D = kit.tin(s, Color(0.50, 0.46, 0.42))
	var steel: StandardMaterial3D = kit.steel(s)
	var rust: StandardMaterial3D = kit.rust(s)
	var x0 := 118.0
	var x1 := 152.0
	var z0 := -58.0
	var z1 := -16.0
	var h := 7.0
	s.trim(x0 + 0.2, x1 - 0.2, z0 + 0.2, z1 - 0.2, 0.0, 0.035, kit.concrete(s, Color(0.36, 0.33, 0.30)))
	kit.wall(s, "x", x0, z0, z1, 0.0, h, tin, [[-40.0, -34.0]], [[-52.0, -49.0], [-26.0, -23.0]], 0.4)
	kit.wall(s, "x", x1, z0, z1, 0.0, h, tin, [[-30.0, -27.0]], [[-44.0, -40.0]], 0.4)
	kit.wall(s, "z", z1, x0, x1, 0.0, h, tin, [[132.0, 138.0]], [[122.0, 126.0], [144.0, 148.0]], 0.4)
	kit.wall(s, "z", z0, x0, x1, 0.0, h, tin, [[144.0, 147.0]], [], 0.4)
	s.box(x0 - 0.3, x1 + 0.3, z0 - 0.3, z1 + 0.3, h, h + 0.2, tin)
	kit.gable(s, x0, x1, z0, z1, h + 0.2, 4.0, tin)
	kit.say(s, "PORKATORY", Vector3(x0 - 0.25, 5.6, -30.0), -PI / 2, 1.3, Color("c8301c"))
	kit.say(s, "ABANDON HOPE\nALL WHO ENTREE", Vector3(x0 - 0.25, 4.1, -37.0), -PI / 2, 0.5, Color("e8dcc0"))
	# The kill floor: a drain down the middle and everything that leads to it.
	s.trim(x0 + 2.0, x1 - 2.0, -37.5, -36.5, 0.036, 0.042, kit.dark(s))
	for i in 24:
		var x := x0 + 2.4 + i * 1.3
		s.trim(x, x + 0.12, -37.5, -36.5, 0.043, 0.06, rust)
	for i in 7:
		kit.stain(s, Vector3(124.0 + i * 3.8, 0.04, -36.0 + sin(i * 2.1) * 3.0), 2.6, i)
	# The overhead rail, its chains and hooks, some of them busy.
	for z in [-31.0, -43.0]:
		s.trim(x0 + 1.0, x1 - 1.0, z - 0.1, z + 0.1, 5.3, 5.5, rust)
		for i in 9:
			var x := x0 + 3.0 + i * 3.6
			var long := 1.4 + ((i * 7) % 5) * 0.28
			s.trim(x - 0.02, x + 0.02, z - 0.02, z + 0.02, 5.3 - long, 5.3, steel)
			B.add_detail(s.root, "Hook", Vector3(x + 0.1, 5.3 - long, z), Vector3(0.26, 0.05, 0.05), steel, Vector3(0, 0, 0.5))
			if i % 3 != 1:
				kit.carcass(s, Vector3(x + 0.1, 5.3 - long, z), 1.05)
	# Two dead conveyors and the saw at the end of them.
	for z in [-24.0, -33.0]:
		s.box(124.0, 140.0, z - 0.8, z + 0.8, 0.8, 1.05, steel)
		for x in [124.4, 132.0, 139.6]:
			s.box(x - 0.12, x + 0.12, z - 0.7, z + 0.7, 0.0, 0.8, rust)
		for i in 20:
			B.add_detail_cylinder(s.root, "Roller", Vector3(124.4 + i * 0.8, 1.1, z), 0.1, 0.1, 1.5, rust, Vector3(PI / 2, 0, 0))
	s.box(141.0, 143.4, -34.2, -31.8, 0.0, 1.6, rust)
	B.add_detail_cylinder(s.root, "Saw", Vector3(142.2, 2.2, -33.0), 0.95, 0.95, 0.04, steel, Vector3(PI / 2, 0, 0))
	for spot: Vector3 in [Vector3(125.0, 0, -19.5), Vector3(146.0, 0, -36.0)]:
		kit.table(s, spot, 2.4, 1.1, false, steel)
		kit.stain(s, spot + Vector3(0, 0.04, 1.0), 1.8, 7)
	# The cold room.
	kit.wall(s, "z", -48.0, x0, x1, 0.0, 4.2, kit.tiles(s, Color(0.70, 0.74, 0.74)), [[124.0, 127.0], [142.0, 145.0]])
	s.box(x0, x1, -58.0, -47.9, 4.2, 4.4, steel)
	for i in 8:
		var x := 123.0 + i * 3.5
		s.trim(x - 0.02, x + 0.02, -53.02, -52.98, 3.0, 4.2, steel)
		kit.carcass(s, Vector3(x, 3.1, -53.0), 1.0)
	# A loft along the south wall to fight from.
	s.box(128.0, 151.8, -20.2, -16.2, 3.4, 3.6, kit.planks(s))
	s.flight("Loft stairs", Vector3(150.0, 0.0, -29.5), Vector3(150.0, 3.6, -20.2), 2.4, rust)
	for i in 8:
		s.trim(128.0 + i * 3.0, 128.1 + i * 3.0, -20.25, -20.15, 3.6, 4.5, rust)
	s.trim(128.0, 148.6, -20.25, -20.15, 4.4, 4.5, rust)
	# The nursery, round the side. Small beds, straw, a mobile of wrenches.
	kit.wall(s, "z", -64.0, 120.0, 134.0, 0.0, 3.2, tin)
	kit.wall(s, "x", 120.0, -64.0, -58.4, 0.0, 3.2, tin)
	kit.wall(s, "x", 134.0, -64.0, -58.4, 0.0, 3.2, tin, [[-62.5, -59.8]])
	s.box(119.6, 134.4, -64.4, -58.2, 3.2, 3.35, tin)
	for i in 4:
		_cradle(s, kit, Vector3(122.2 + i * 2.6, 0, -62.6))
	kit.say(s, "NURSERY\nWIPE YOUR TROTTERS", Vector3(134.25, 2.5, -61.0), PI / 2, 0.28, Color("e8dcc0"))
	s.pickups.append({"kind": "launcher", "pos": Vector3(148.0, 4.4, -18.2), "fixed": true})
	s.pickups.append({"kind": "nailer", "pos": Vector3(128.0, 0.8, -55.0)})
	s.pickups.append({"kind": "health", "pos": Vector3(147.0, 0.8, -52.0)})
	s.pickups.append({"kind": "health", "pos": Vector3(122.0, 0.8, -20.0)})
	kit.spots.append_array([Vector3(130.0, 0.9, -37.0), Vector3(140.0, 4.5, -18.2), Vector3(135.0, 0.9, -53.0)])
	kit.walks.append_array([
		[Vector3(110, 0.2, -37), Vector3(116, 0.2, -37), Vector3(122, 0.2, -37), Vector3(130, 0.2, -28), Vector3(135, 0.2, -20), Vector3(135, 0.2, -13), Vector3(120, 0.2, -10), Vector3(110, 0.2, -10)],
		[Vector3(122, 0.2, -37), Vector3(125.5, 0.2, -44), Vector3(125.5, 0.2, -51), Vector3(135, 0.2, -55.5), Vector3(143.5, 0.2, -51), Vector3(143.5, 0.2, -44), Vector3(145, 0.2, -39), Vector3(150, 0.2, -31), Vector3(150, 3.8, -20), Vector3(132, 3.8, -18)],
		[Vector3(145, 0.2, -39), Vector3(149, 0.2, -28.5), Vector3(156, 0.2, -28.5), Vector3(156, 0.2, -10), Vector3(135, 0.2, -13)],
		[Vector3(143.5, 0.2, -51), Vector3(145.5, 0.2, -55), Vector3(145.5, 0.2, -61), Vector3(138, 0.2, -61), Vector3(132, 0.2, -61), Vector3(125, 0.2, -60)],
	])

# ---------------------------------------------------------------- the Hog Gospel
static func gospel(s, kit) -> void:
	var board: StandardMaterial3D = kit.plaster(s, Color(0.56, 0.54, 0.48))
	var wood: StandardMaterial3D = kit.planks(s, Color(0.40, 0.28, 0.18))
	var tin: StandardMaterial3D = kit.tin(s, Color(0.36, 0.34, 0.34))
	var x0 := -122.0
	var x1 := -102.0
	var z0 := 90.0
	var z1 := 120.0
	var h := 6.0
	s.trim(x0 + 0.2, x1 - 0.2, z0 + 0.2, z1 - 0.2, 0.0, 0.04, wood)
	kit.wall(s, "z", z0, x0, x1, 0.0, h, board, [[-114.0, -110.0]], [], 0.4)
	kit.wall(s, "z", z1, x0, x1, 0.0, h, board, [[-106.0, -103.5]], [], 0.4)
	for side in [x0, x1]:
		kit.wall(s, "x", side, z0, z1, 0.0, h, board, [], [[95.0, 98.0], [102.0, 105.0], [109.0, 112.0]], 0.4)
	kit.gable_z(s, x0, x1, z0, z1, h, 4.4, tin)
	# Broken stained glass: what is left is mostly pink.
	var panes := [Color("a0203a"), Color("c8801e"), Color("2f7a55"), Color("b0567a"), Color("6a3a86")]
	for side in [x0 - 0.06, x1 + 0.06]:
		for i in 3:
			for k in 9:
				if (k * 5 + i * 3) % 4 != 0:
					var z := 95.3 + i * 7.0 + (k % 3) * 0.8
					var y := 3.0 + (k / 3) * 0.5
					s.trim(side - 0.03, side + 0.03, z, z + 0.7, y, y + 0.44, kit.glow(s, panes[(k + i) % 5], 0.7))
	# The bell tower over the door.
	for x in [-114.5, -109.5]:
		for z in [z0 - 0.2, z0 + 3.0]:
			s.box(x - 0.25, x + 0.25, z - 0.25, z + 0.25, h, h + 8.0, board)
	s.box(-115.0, -109.0, z0 - 0.7, z0 + 3.5, h + 6.0, h + 6.2, wood)
	s.box(-115.2, -108.8, z0 - 0.9, z0 + 3.7, h + 8.0, h + 8.3, tin)
	B.add_detail_cylinder(s.root, "Spire", Vector3(-112.0, h + 10.1, z0 + 1.4), 0.05, 2.8, 3.6, tin)
	B.add_detail_cylinder(s.root, "Bell", Vector3(-112.0, h + 7.0, z0 + 1.4), 0.35, 0.95, 1.2, s.m(Color("6e5a22"), 0.8, 0.35))
	_snout(s, kit, Vector3(-112.0, 5.0, z0 - 0.35), 0.8)
	kit.say(s, "THE HOG GOSPEL", Vector3(-112.0, 3.7, z0 - 0.3), PI, 0.7, Color("e8dcc0"))
	kit.say(s, "SUNDAY SERVICE . BRING A SIDE\nOR BE ONE", Vector3(-112.0, 3.0, z0 - 0.3), PI, 0.3, Color("c8301c"))
	# Pews, some of them matchwood.
	for row in 6:
		var z := 96.0 + row * 2.6
		for side in [-117.0, -107.0]:
			var broken := (row * 3 + int(side)) % 5 == 0
			var mark := Props.begin(s)
			B.add_box(s.root, "Pew", Vector3(side, 0.45, z), Vector3(5.4, 0.12, 0.6), wood, Vector3(0, 0, 0.09) if broken else Vector3.ZERO)
			B.add_box(s.root, "PewBack", Vector3(side, 0.95, z - 0.34), Vector3(5.4, 0.9, 0.1), wood, Vector3(0.18, 0.12, 0) if broken else Vector3.ZERO)
			for dx in [-2.5, 2.5]:
				B.add_detail(s.root, "PewEnd", Vector3(side + dx, 0.55, z - 0.15), Vector3(0.12, 1.1, 0.7), wood)
			Props.end(mark, "bench")
	kit.stain(s, Vector3(-112.0, 0.045, 113.0), 3.0, 3)
	# The altar, and him on it.
	s.box(-116.0, -108.0, 115.0, 118.0, 0.0, 0.7, wood)
	B.add_detail_cylinder(s.root, "EffigyBody", Vector3(-112.0, 2.0, 117.0), 0.6, 1.2, 2.6, kit.planks(s, Color(0.72, 0.58, 0.28)))
	_snout(s, kit, Vector3(-112.0, 3.9, 116.6), 1.5)
	for d in [-1, 1]:
		B.add_detail(s.root, "Arm", Vector3(-112.0 + d * 1.6, 2.6, 117.0), Vector3(2.2, 0.25, 0.25), wood, Vector3(0, 0, d * 0.35))
	for i in 14:
		var x := -115.5 + i * 0.55
		B.add_detail_cylinder(s.root, "Candle", Vector3(x, 0.7 + 0.14 + (i % 3) * 0.06, 115.3), 0.05, 0.06, 0.28 + (i % 3) * 0.12, kit.glow(s, Color("ffb44e"), 2.4))
	# The organ, against the back wall.
	s.box(-121.6, -117.2, 117.6, 119.6, 0.0, 1.5, wood)
	for i in 9:
		B.add_detail_cylinder(s.root, "Pipe", Vector3(-121.2 + i * 0.48, 2.3 + (4 - absi(i - 4)) * 0.28, 119.2), 0.16, 0.16, 1.6 + (4 - absi(i - 4)) * 0.56, s.m(Color("8d7f52"), 0.75, 0.35))
	s.trim(-121.0, -117.8, 117.35, 117.6, 0.9, 1.0, s.m(Color("d8cfb4"), 0.1, 0.4))
	# The cemetery, west: family only.
	var stone: StandardMaterial3D = kit.concrete(s, Color(0.44, 0.46, 0.40))
	for row in 4:
		for i in 4:
			var at := Vector3(-139.0 + i * 3.6 + (row % 2) * 0.7, 0, 94.0 + row * 6.0)
			var mark := Props.begin(s)
			B.add_box(s.root, "Stone", at + Vector3(0, 0.55, 0), Vector3(1.0, 1.1, 0.24), stone, Vector3((i + row) % 3 * 0.07 - 0.07, 0, (i * row) % 3 * 0.09 - 0.09))
			B.add_detail_cylinder(s.root, "Crown", at + Vector3(0, 1.12, 0), 0.5, 0.5, 0.23, stone, Vector3(PI / 2, 0, 0))
			Props.end(mark, "barrier")
			s.trim(at.x - 0.6, at.x + 0.6, at.z + 0.3, at.z + 2.4, 0.0, 0.14, kit.mud(s))
	kit.say(s, "HERE LIES MAMAW\nAND MOST OF PAWPAW", Vector3(-139.0, 0.75, 93.86), PI, 0.13, Color("141a10"))
	s.pickups.append({"kind": "rail", "pos": Vector3(-105.0, 0.8, 117.0), "fixed": true})
	s.pickups.append({"kind": "health", "pos": Vector3(-119.0, 0.8, 93.0)})
	s.pickups.append({"kind": "nailer", "pos": Vector3(-133.0, 0.8, 118.0)})
	kit.spots.append_array([Vector3(-112.0, 0.9, 104.0), Vector3(-130.0, 0.9, 100.0)])
	kit.walks.append_array([
		[Vector3(-90, 0.2, 82), Vector3(-97, 0.2, 86), Vector3(-112, 0.2, 86), Vector3(-112, 0.2, 93), Vector3(-112, 0.2, 111), Vector3(-104.7, 0.2, 112), Vector3(-104.7, 0.2, 122), Vector3(-98, 0.2, 122), Vector3(-92, 0.2, 100), Vector3(-97, 0.2, 86)],
		[Vector3(-112, 0.2, 86), Vector3(-127, 0.2, 88), Vector3(-127.5, 0.2, 100), Vector3(-127.5, 0.2, 114), Vector3(-134, 0.2, 121)],
	])

static func _snout(s, kit, at: Vector3, size: float) -> void:
	var skin: StandardMaterial3D = s.m(Color("a8695c"), 0.05, 0.6)
	var face := Vector3(0, 0, -1)
	B.add_detail_cylinder(s.root, "Head", at, size * 0.55, size * 0.55, size * 0.5, skin, Vector3(PI / 2, 0, 0))
	B.add_detail_cylinder(s.root, "Snout", at + face * size * 0.34 + Vector3(0, -size * 0.1, 0), size * 0.28, size * 0.28, size * 0.3, s.m(Color("8a4a44"), 0.05, 0.55), Vector3(PI / 2, 0, 0))
	for d in [-1, 1]:
		B.add_detail_cylinder(s.root, "Nostril", at + face * size * 0.5 + Vector3(d * size * 0.11, -size * 0.1, 0), size * 0.07, size * 0.07, 0.03, kit.dark(s), Vector3(PI / 2, 0, 0))
		B.add_detail_cylinder(s.root, "Eye", at + face * size * 0.27 + Vector3(d * size * 0.24, size * 0.2, 0), size * 0.08, size * 0.08, 0.04, kit.glow(s, Color("ffd21e"), 2.2), Vector3(PI / 2, 0, 0))
		B.add_detail(s.root, "Ear", at + Vector3(d * size * 0.52, size * 0.5, 0), Vector3(size * 0.34, size * 0.46, size * 0.12), skin, Vector3(0, 0, -d * 0.6))
		B.add_detail(s.root, "Tusk", at + face * size * 0.4 + Vector3(d * size * 0.34, -size * 0.3, 0), Vector3(size * 0.08, size * 0.34, size * 0.08), s.m(Color("d6cca8"), 0.1, 0.4), Vector3(0, 0, -d * 0.5))

# ---------------------------------------------------------------- Deliverance fishing camp
static func deliverance(s, kit) -> void:
	var wood: StandardMaterial3D = kit.planks(s, Color(0.54, 0.46, 0.36))
	var post: StandardMaterial3D = kit.planks(s, Color(0.34, 0.28, 0.22))
	var tin: StandardMaterial3D = kit.tin(s)
	# The bait shop and two shacks.
	for spec in [[84.0, 94.0, 100.0, 110.0, "BAIT"], [116.0, 126.0, 88.0, 96.0, "BUNKS"], [116.0, 128.0, 102.0, 111.0, "SMOKE"]]:
		var x0: float = spec[0]
		var x1: float = spec[1]
		var z0: float = spec[2]
		var z1: float = spec[3]
		kit.wall(s, "z", z0, x0, x1, 0.0, 3.4, wood, [[x0 + 2.0, x0 + 4.6]], [[x1 - 4.0, x1 - 1.6]])
		kit.wall(s, "z", z1, x0, x1, 0.0, 3.4, wood, [], [[x0 + 2.0, x0 + 4.0]])
		kit.wall(s, "x", x0, z0, z1, 0.0, 3.4, wood)
		kit.wall(s, "x", x1, z0, z1, 0.0, 3.4, wood, [[z0 + 2.5, z0 + 5.0]])
		kit.gable(s, x0, x1, z0, z1, 3.4, 1.8, tin)
		s.box(x0, x1, z0, z1, 3.4, 3.55, tin)
		kit.say(s, spec[4], Vector3((x0 + x1) * 0.5, 3.0, z0 - 0.2), PI, 0.5, Color("e8dcc0"))
		kit.table(s, Vector3(x0 + 3.0, 0, z1 - 2.0), 2.0, 0.9)
	kit.say(s, "DELIVERANCE\nBAIT . AIRBOATS . NO REFUNDS", Vector3(96.0, 5.6, 98.0), PI, 0.8, Color("ffc36a"))
	for x in [88.0, 104.0]:
		s.box(x - 0.15, x + 0.15, 97.9, 98.2, 0.0, 6.6, post)
	s.box(87.0, 105.0, 98.1, 98.25, 4.7, 6.5, kit.planks(s, Color(0.30, 0.20, 0.14)))
	# The landing and two docks out into the black water.
	s.box(94.0, 112.0, 113.0, 118.0, -0.2, 0.08, wood)
	for x in [97.0, 109.0]:
		s.box(x - 1.6, x + 1.6, 118.0, 136.0, -0.2, 0.08, wood)
		for k in 7:
			for d in [-1.55, 1.55]:
				s.box(x + d - 0.14, x + d + 0.14, 119.0 + k * 2.7, 119.3 + k * 2.7, -0.9, 0.6, post)
	_airboat(s, kit, Vector3(103.0, -0.1, 124.0), 0.0)
	_airboat(s, kit, Vector3(91.0, -0.1, 122.0), 0.5)
	for spot: Vector3 in [Vector3(114.0, -0.25, 126.0), Vector3(84.0, -0.25, 130.0)]:
		s.box(spot.x - 1.2, spot.x + 1.2, spot.z - 3.0, spot.z + 3.0, spot.y, spot.y + 0.3, post)
		for d in [-1.2, 1.2]:
			s.box(spot.x + d - 0.1, spot.x + d + 0.1, spot.z - 3.0, spot.z + 3.0, spot.y + 0.3, spot.y + 0.75, wood)
	# Nets, floats and the day's catch.
	for i in 6:
		s.trim(128.2 + i * 0.02, 128.24 + i * 0.02, 101.0 + i * 1.6, 101.05 + i * 1.6, 0.2, 3.0, kit.dark(s))
	for i in 7:
		B.add_detail_cylinder(s.root, "Float", Vector3(86.0 + i * 1.3, 2.4 - (i % 2) * 0.25, 99.7), 0.2, 0.2, 0.3, s.m(Color("a8481c"), 0.2, 0.5))
	for i in 4:
		kit.barrel(s, Vector3(108.0 + i * 1.0, 0, 90.0), Color("2f4a44"))
		kit.crate(s, Vector3(98.0 + i * 1.3, 0, 89.0), 1.0, i * 0.4)
	Streets.vehicle(s, "Van_1", Vector3(84.0, 0.0, 90.0), 0.4)
	s.pickups.append({"kind": "shotgun", "pos": Vector3(86.0, 0.8, 108.0)})
	s.pickups.append({"kind": "sniper", "pos": Vector3(109.0, 0.9, 134.0), "fixed": true})
	s.pickups.append({"kind": "health", "pos": Vector3(122.0, 0.8, 92.0)})
	kit.spots.append_array([Vector3(97.0, 0.9, 130.0), Vector3(122.0, 0.9, 106.0), Vector3(100.0, 0.9, 104.0)])
	kit.walks.append_array([
		[Vector3(96, 0.2, 86), Vector3(100, 0.2, 96), Vector3(103, 0.2, 108), Vector3(103, 0.2, 115), Vector3(97, 0.3, 117), Vector3(97, 0.3, 133)],
		[Vector3(103, 0.2, 115), Vector3(109, 0.3, 117), Vector3(109, 0.3, 133)],
		[Vector3(103, 0.2, 108), Vector3(92, 0.2, 98.5), Vector3(87, 0.2, 98.5), Vector3(87, 0.2, 104)],
		[Vector3(100, 0.2, 96), Vector3(112, 0.2, 90), Vector3(119, 0.2, 86.5), Vector3(119, 0.2, 93)],
		[Vector3(103, 0.2, 108), Vector3(113, 0.2, 100), Vector3(119, 0.2, 100), Vector3(119, 0.2, 106)],
	])

static func _airboat(s, kit, at: Vector3, yaw: float) -> void:
	var steel: StandardMaterial3D = kit.steel(s)
	var hull: StandardMaterial3D = s.m(Color("3d4a3a"), 0.45, 0.45)
	var turn := Basis(Vector3.UP, yaw)
	B.add_box(s.root, "Hull", at + Vector3(0, 0.25, 0), Vector3(2.6, 0.5, 5.0), hull, Vector3(0, yaw, 0))
	B.add_detail(s.root, "Bow", at + turn * Vector3(0, 0.45, -2.8), Vector3(2.4, 0.25, 1.0), hull, Vector3(-0.3, yaw, 0))
	B.add_box(s.root, "Engine", at + turn * Vector3(0, 0.95, 1.3), Vector3(1.0, 0.9, 1.0), kit.rust(s), Vector3(0, yaw, 0))
	B.add_detail(s.root, "Chair", at + turn * Vector3(0, 1.5, 0.3), Vector3(0.8, 0.1, 0.7), kit.planks(s), Vector3(0, yaw, 0))
	B.add_detail(s.root, "ChairBack", at + turn * Vector3(0, 1.95, 0.62), Vector3(0.8, 0.8, 0.08), kit.planks(s), Vector3(0, yaw, 0))
	B.add_detail(s.root, "ChairPost", at + turn * Vector3(0, 1.0, 0.3), Vector3(0.12, 1.0, 0.12), steel)
	var fan := at + turn * Vector3(0, 1.75, 2.3)
	for i in 14:
		var a := TAU * i / 14.0
		B.add_detail(s.root, "Cage", fan + turn * Vector3(cos(a) * 1.25, sin(a) * 1.25, 0), Vector3(0.58, 0.07, 0.3), steel, Vector3(0, yaw, a + PI / 2))
	for i in 3:
		B.add_detail(s.root, "Blade", fan, Vector3(2.3, 0.2, 0.05), kit.dark(s), Vector3(0, yaw, i * PI / 3.0))
	for dx in [-0.9, 0.9]:
		B.add_detail(s.root, "Stay", at + turn * Vector3(dx, 1.0, 2.25), Vector3(0.08, 1.2, 0.08), steel)

# ---------------------------------------------------------------- The Hills Have Hogs
static func hills(s, kit) -> void:
	var wood: StandardMaterial3D = kit.planks(s, Color(0.46, 0.38, 0.28))
	var post: StandardMaterial3D = kit.planks(s, Color(0.30, 0.24, 0.18))
	var cloth: StandardMaterial3D = s.m(Color("3f4128"), 0.0, 0.95)
	var top := 5.0
	# Hunting stands, up a stair from the crest.
	for spec in [[-62.0, 1.0], [58.0, -1.0]]:
		var x: float = spec[0]
		var way: float = spec[1]
		var deck := top + 3.6
		s.box(x - 2.5, x + 2.5, -138.0, -133.0, deck - 0.2, deck, wood)
		for dx in [-2.3, 2.3]:
			for dz in [-137.8, -133.2]:
				s.box(x + dx - 0.15, x + dx + 0.15, dz - 0.15, dz + 0.15, 1.0, deck + 2.3, post)
		s.box(x - 2.7, x + 2.7, -138.2, -132.8, deck + 2.3, deck + 2.45, kit.tin(s))
		s.box(x - 2.5, x + 2.5, -138.0, -137.85, deck, deck + 1.0, wood)
		s.box(x - way * 2.5 - 0.08, x - way * 2.5 + 0.08, -138.0, -133.0, deck, deck + 1.0, wood)
		s.flight("Stand stairs", Vector3(x + way * 11.5, top, -135.0), Vector3(x + way * 2.5, deck, -135.0), 1.8, wood)
		s.pickups.append({"kind": "sniper", "pos": Vector3(x, deck + 0.8, -136.0), "fixed": true})
		kit.walks.append([Vector3(x + way * 14, top + 0.2, -125), Vector3(x + way * 13, top + 0.2, -135), Vector3(x + way * 11.5, top + 0.2, -135), Vector3(x + way * 2.0, deck + 0.2, -135), Vector3(x, deck + 0.2, -135)])
	# Camps in the trees below the crest: hide tents, a cold fire, what they keep.
	for spot: Vector3 in [Vector3(-32.0, top, -135.0), Vector3(26.0, top, -135.0)]:
		for d in [-1.0, 1.0]:
			B.add_box(s.root, "Tent", spot + Vector3(-2.0 + d * 0.8, 0.9, 0), Vector3(0.1, 2.4, 2.8), cloth, Vector3(0, 0, d * 0.7))
		for i in 8:
			var a := TAU * i / 8.0
			B.add_detail(s.root, "Stone", spot + Vector3(2.0 + cos(a) * 0.8, 0.12, sin(a) * 0.8), Vector3(0.36, 0.24, 0.36), kit.concrete(s, Color(0.3, 0.3, 0.28)), Vector3(0, a, 0))
		B.add_detail(s.root, "Embers", spot + Vector3(2.0, 0.08, 0), Vector3(0.7, 0.1, 0.7), kit.glow(s, Color("e8480c"), 1.4))
		kit.crate(s, spot + Vector3(4.2, 0, -1.0), 1.0, 0.5)
		for i in 3:
			s.box(spot.x + 0.4 + i * 1.2 - 0.06, spot.x + 0.4 + i * 1.2 + 0.06, spot.z + 2.4, spot.z + 2.52, spot.y, spot.y + 1.7, post)
			B.add_detail(s.root, "Skull", Vector3(spot.x + 0.4 + i * 1.2, spot.y + 1.85, spot.z + 2.46), Vector3(0.34, 0.3, 0.46), s.m(Color("c4bb9c"), 0.0, 0.7))
		s.pickups.append({"kind": "health", "pos": spot + Vector3(0.6, 0.8, -1.6)})
		kit.walks.append([Vector3(spot.x, top + 0.2, -125), Vector3(spot.x + 1.0, top + 0.2, -132)])
	s.pickups.append({"kind": "shotgun", "pos": Vector3(-90.0, top + 0.8, -125.0)})
	s.pickups.append({"kind": "rail", "pos": Vector3(20.0, top + 0.8, -125.0), "fixed": true})
	kit.say(s, "THE HILLS HAVE HOGS", Vector3(-8.0, 8.4, -130.4), 0.0, 0.8, Color("e8dcc0"))
	for x in [-14.0, -2.0]:
		s.box(x - 0.14, x + 0.14, -130.7, -130.4, top, 9.2, post)
	s.box(-14.2, -1.8, -130.6, -130.45, 7.7, 9.1, wood)

# ---------------------------------------------------------------- along the road
static func fuel(s, kit) -> void:
	var post: StandardMaterial3D = kit.rust(s)
	var pale: StandardMaterial3D = kit.plaster(s, Color(0.68, 0.62, 0.50))
	kit.wall(s, "z", 68.0, -68.0, -50.0, 0.0, 3.8, pale, [[-58.0, -55.0]])
	kit.wall(s, "z", 60.0, -68.0, -50.0, 0.0, 3.8, pale, [[-61.0, -57.0]], [[-67.0, -63.0], [-55.0, -51.5]])
	for x in [-68.0, -50.0]:
		kit.wall(s, "x", x, 60.0, 68.0, 0.0, 3.8, pale)
	s.box(-68.4, -49.6, 59.6, 68.4, 3.8, 4.1, kit.tin(s))
	kit.say(s, "GAS . BAIT . AMMO . KIN", Vector3(-59.0, 3.4, 59.75), PI, 0.55, Color("5c1008"))
	s.box(-66.0, -52.0, 49.0, 56.0, 4.4, 4.7, pale)
	for x in [-65.0, -53.0]:
		s.box(x - 0.18, x + 0.18, 52.3, 52.7, 0.0, 4.4, post)
	for x in [-62.0, -56.0]:
		var mark := Props.begin(s)
		B.add_box(s.root, "Pump", Vector3(x, 0.85, 52.5), Vector3(0.8, 1.7, 0.6), s.m(Color("8a2410"), 0.5, 0.45))
		Props.end(mark, "vending")
	kit.table(s, Vector3(-63.0, 0, 64.0), 2.4, 1.0)
	s.pickups.append({"kind": "nailer", "pos": Vector3(-64.0, 0.8, 66.0)})
	kit.walks.append([Vector3(-53, 0.2, 40), Vector3(-59, 0.2, 48), Vector3(-59, 0.2, 58), Vector3(-59, 0.2, 63), Vector3(-56.5, 0.2, 68.6), Vector3(-56.5, 0.2, 72)])

# The diner that lost the war.
static func diner(s, kit) -> void:
	var pale: StandardMaterial3D = kit.plaster(s, Color(0.68, 0.62, 0.50))
	kit.wall(s, "z", 68.0, 34.0, 56.0, 0.0, 3.6, pale)
	kit.wall(s, "z", 56.0, 34.0, 56.0, 0.0, 3.6, pale, [[43.0, 47.0]], [[36.0, 41.0], [49.0, 54.0]])
	for x in [34.0, 56.0]:
		kit.wall(s, "x", x, 56.0, 68.0, 0.0, 3.6, pale, [[60.0, 63.0]])
	s.box(33.6, 56.4, 55.6, 68.4, 3.6, 3.9, kit.tin(s))
	kit.say(s, "CAJUN DINER\nTODAYS SPECIAL: TOURIST", Vector3(45.0, 4.6, 55.7), PI, 0.55, Color("ffd36b"))
	for i in 3:
		kit.table(s, Vector3(38.0 + i * 6.5, 0, 60.0), 1.4, 1.4, i == 1)
	s.box(36.0, 54.0, 65.0, 66.0, 0.0, 1.1, kit.planks(s))
	s.pickups.append({"kind": "health", "pos": Vector3(45.0, 0.8, 63.0)})
	kit.walks.append([Vector3(43, 0.2, 40), Vector3(45, 0.2, 52), Vector3(45, 0.2, 62)])

static func tower(s, kit) -> void:
	var post: StandardMaterial3D = kit.rust(s)
	for dx in [-4.0, 4.0]:
		for dz in [-4.0, 4.0]:
			s.box(71.0 + dx - 0.25, 71.0 + dx + 0.25, -54.0 + dz - 0.25, -54.0 + dz + 0.25, 0.0, 15.0, post)
	for y in [5.0, 10.0]:
		s.trim(67.0, 75.0, -58.1, -57.9, y, y + 0.14, post)
		s.trim(67.0, 75.0, -50.1, -49.9, y, y + 0.14, post)
	B.add_detail_cylinder(s.root, "Tank", Vector3(71.0, 18.0, -54.0), 5.6, 5.6, 6.0, kit.tin(s, Color(0.62, 0.62, 0.60)))
	B.add_detail_cylinder(s.root, "Cap", Vector3(71.0, 22.2, -54.0), 0.3, 6.0, 2.4, post)
	for face in [[Vector3(71.0, 18.4, -48.3), 0.0], [Vector3(65.3, 18.4, -54.0), -PI / 2]]:
		kit.say(s, "SWINE\nCOUNTRY", face[0], face[1], 1.5, Color("5c1008"))
	kit.walks.append([Vector3(64, 0.2, -43), Vector3(71, 0.2, -54)])

static func trailers(s, kit) -> void:
	for spec in [[Vector3(-64.0, 0, -62.0), 0.25], [Vector3(-52.0, 0, -52.0), PI / 2 + 0.2]]:
		var at: Vector3 = spec[0]
		var yaw: float = spec[1]
		var turn := Basis(Vector3.UP, yaw)
		B.add_box(s.root, "Trailer", at + Vector3(0, 1.75, 0), Vector3(7.0, 2.5, 2.8), kit.tin(s, Color(0.72, 0.70, 0.62)), Vector3(0, yaw, 0))
		B.add_detail(s.root, "Stripe", at + Vector3(0, 1.4, 0), Vector3(7.05, 0.34, 2.85), s.m(Color("6a2a20"), 0.2, 0.6), Vector3(0, yaw, 0))
		for dx in [-2.0, 1.6]:
			B.add_detail(s.root, "Window", at + turn * Vector3(dx, 2.3, 1.43), Vector3(1.0, 0.7, 0.06), kit.glow(s, Color("ffb45a"), 0.9) if dx > 0 else kit.dark(s), Vector3(0, yaw, 0))
		for dx in [-2.6, 2.6]:
			B.add_detail_cylinder(s.root, "Wheel", at + turn * Vector3(dx, 0.42, 1.3), 0.42, 0.42, 0.3, kit.dark(s), Vector3(PI / 2, yaw, 0))
	s.pickups.append({"kind": "health", "pos": Vector3(-60.0, 0.8, -55.0)})
	kit.walks.append([Vector3(-56, 0.2, -52), Vector3(-60, 0.2, -55)])

# Signs and the poles along the road.
static func roadside(s, kit) -> void:
	var post: StandardMaterial3D = kit.rust(s)
	for spec in [[Vector3(-106.0, 0, 33.0), -PI / 2, "WELCOME TO\nSWINE COUNTRY\nPOP. YES"], [Vector3(106.0, 0, 47.5), PI / 2, "YOU ARE LEAVING\nSWINE COUNTRY\nNO YOU ARENT"],
			[Vector3(-20.0, 0, 47.5), 0.0, "ALLIGATORS\nDO NOT FEED\nTHE ALLIGATORS COUSINS"], [Vector3(70.0, 0, 33.0), PI, "THE HOGFATHER\nSEES YOU"]]:
		var at: Vector3 = spec[0]
		var yaw: float = spec[1]
		var turn := Basis(Vector3.UP, yaw)
		var mark := Props.begin(s)
		for dx in [-1.8, 1.8]:
			B.add_box(s.root, "Leg", at + turn * Vector3(dx, 1.2, 0), Vector3(0.16, 2.4, 0.16), post)
		B.add_box(s.root, "Board", at + Vector3(0, 2.8, 0), Vector3(4.4, 1.8, 0.12), kit.plaster(s, Color(0.20, 0.30, 0.18)), Vector3(0, yaw, 0))
		kit.say(s, spec[2], at + turn * Vector3(0, 2.8, 0.09), yaw, 0.36, Color("e8dcc0"))
		Props.end(mark, "road_sign")
	# Leaning poles and the wire between them, the length of the road.
	var wire: StandardMaterial3D = kit.dark(s)
	var last := Vector3.ZERO
	for i in 12:
		var at := Vector3(-105.0 + i * 19.0, 0, 46.6)
		if at.x > -58.0 and at.x < -26.0 or at.x > 8.0 and at.x < 46.0 or absf(at.x - 62.0) < 5.0 or absf(at.x) < 4.0:
			last = Vector3.ZERO
			continue
		var mark := Props.begin(s)
		B.add_box(s.root, "Pole", at + Vector3.UP * 4.0, Vector3(0.28, 8.0, 0.28), kit.planks(s, Color(0.30, 0.24, 0.18)), Vector3(0, 0, sin(i * 5.3) * 0.04))
		B.add_detail(s.root, "Crossbar", at + Vector3.UP * 7.6, Vector3(0.14, 0.14, 1.8), wire)
		Props.end(mark, "pole")
		var top := at + Vector3.UP * 7.7
		if last != Vector3.ZERO:
			Streets.wire(s, last, top, wire, 0.9)
		last = top

# ---------------------------------------------------------------- the boardwalks
static func boardwalks(s, kit) -> void:
	var wood: StandardMaterial3D = kit.planks(s, Color(0.44, 0.38, 0.28))
	var post: StandardMaterial3D = kit.planks(s, Color(0.26, 0.21, 0.16))
	# From the chapel to the fishing camp across open water, and down to it from the road.
	for run in [[Vector2(-54, 74), Vector2(48, 74)], [Vector2(0, 42), Vector2(0, 74)]]:
		var from: Vector2 = run[0]
		var to: Vector2 = run[1]
		var along := (to - from).normalized()
		var across := along.orthogonal()
		var long := from.distance_to(to)
		var k := 0.0
		while k < long - 0.01:
			var a := from + along * k
			var b := from + along * minf(k + 4.0, long)
			var mid := (a + b) * 0.5
			var size := Vector3(absf(b.x - a.x) + absf(across.x) * 3.2, 0.14, absf(b.y - a.y) + absf(across.y) * 3.2)
			B.add_box(s.root, "Walk", Vector3(mid.x, 0.02 + sin(k * 1.7) * 0.012, mid.y), size, wood)
			for side in [-1.7, 1.7]:
				var p: Vector2 = a + across * side
				s.box(p.x - 0.12, p.x + 0.12, p.y - 0.12, p.y + 0.12, -1.0, 0.75 if int(k) % 8 == 0 else 0.2, post)
			k += 4.0
	# Lanterns on the long walk.
	for x in [-38.0, -18.0, 18.0, 38.0]:
		s.box(x - 0.08, x + 0.08, 75.7, 75.86, 0.0, 2.4, post)
		B.add_detail(s.root, "Lantern", Vector3(x, 2.5, 75.78), Vector3(0.3, 0.4, 0.3), kit.glow(s, Color("ffc36a"), 2.0))
	s.pickups.append({"kind": "launcher", "pos": Vector3(-30.0, 0.9, 74.0), "fixed": true})
	s.pickups.append({"kind": "health", "pos": Vector3(34.0, 0.9, 74.0)})
	s.pickups.append({"kind": "nailer", "pos": Vector3(0.0, 0.9, 58.0)})
	kit.spots.append_array([Vector3(0, 0.9, 74), Vector3(40, 0.9, 74), Vector3(-40, 0.9, 74)])
	kit.walks.append_array([
		[Vector3(0, 0.2, 40), Vector3(0, 0.25, 48), Vector3(0, 0.25, 74), Vector3(-20, 0.25, 74), Vector3(-40, 0.25, 74), Vector3(-56, 0.2, 74)],
		[Vector3(0, 0.25, 74), Vector3(20, 0.25, 74), Vector3(40, 0.25, 74), Vector3(50, 0.2, 72), Vector3(58, 0.2, 72.5)],
	])
