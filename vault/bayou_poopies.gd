extends RefCounted
# Last Poopies Standing: the fried chicken restaurant the family took over, fortified and then turned to
# their own uses. It faces the highway (+z). The name is one line here.

const B := preload("res://arena_builder.gd")
const Props := preload("res://destruction/props.gd")
const Streets := preload("res://vault/streets.gd")

const BRAND := "POOPIES"
const SLOGAN := "LOUISIANA KITCHEN"
const ROOF := 4.4

static func compound(s, kit) -> void:
	var orange: StandardMaterial3D = kit.plaster(s, Color(0.80, 0.36, 0.10))
	var red: StandardMaterial3D = kit.plaster(s, Color(0.46, 0.08, 0.06))
	var cream: StandardMaterial3D = kit.plaster(s, Color(0.74, 0.66, 0.52))
	_shell(s, kit, orange, red, cream)
	_dining(s, kit, red, cream)
	_kitchen(s, kit)
	_back_rooms(s, kit, cream)
	_roof(s, kit, orange, red)
	_lot(s, kit, orange, red, cream)
	_farm(s, kit)
	_walks(kit)

static func _shell(s, kit, orange, red, cream) -> void:
	# The floor, a step proud of the yard.
	s.trim(-17.8, 17.8, -15.8, 5.8, 0.0, 0.04, kit.tiles(s, Color(0.55, 0.42, 0.34)))
	kit.wall(s, "z", 6.0, -18.0, 18.0, 0.0, ROOF, orange, [[-3.0, 1.0]], [[-15.0, -10.5], [-9.0, -4.5], [4.0, 8.5], [11.0, 15.0]])
	kit.wall(s, "z", -16.0, -18.0, 18.0, 0.0, ROOF, orange, [[-12.0, -9.0], [13.0, 15.5]])
	kit.wall(s, "x", -18.0, -16.0, 6.0, 0.0, ROOF, orange, [[-1.0, 2.0]], [[-11.0, -8.5]])
	kit.wall(s, "x", 18.0, -16.0, 6.0, 0.0, ROOF, orange, [[-4.0, -1.5]])
	# The red band and the awnings, as every one of them has.
	s.trim(-18.25, 18.25, 6.15, 6.3, 3.5, 4.4, red)
	for x in [-18.3, 18.15]:
		s.trim(x, x + 0.15, -16.2, 6.2, 3.5, 4.4, red)
	for x in range(-14, 15, 4):
		B.add_detail(s.root, "Awning", Vector3(x, 3.25, 6.75), Vector3(3.4, 0.08, 1.2), red if x % 8 else cream, Vector3(0.45, 0, 0))

static func supper(s, kit) -> void:
	# The family has turned the front awnings into a meat rail. Keep the
	# centre aisle and high windows clear, with a drag trail to the pass.
	for x in [-10.0, -3.85, 2.0, 10.0]:
		var hook := Vector3(x, 2.85, 6.72)
		B.add_detail_cylinder(s.root, "Hook", hook + Vector3.UP * 0.2, 0.024, 0.024, 0.44, kit.steel(s))
		kit.carcass(s, hook, 0.91 if x < 0 else 1.05)
		kit.stain(s, Vector3(x, 0, 6.72), 1.55)
	for i in 12:
		var z := 5.2 + i * 0.65
		kit.stain(s, Vector3(-1.0 + sin(i * 0.35) * 0.85, 0.04 if z < 5.8 else 0.0, z), 1.35 - i * 0.073, i)

static func _dining(s, kit, red, cream) -> void:
	var seat: StandardMaterial3D = s.m(Color("6b1410"), 0.1, 0.6)
	# The counter, its pass into the kitchen, and the menu over it.
	s.box(-17.8, -0.2, -4.3, -3.6, 0.0, 1.1, red)
	s.box(3.2, 5.9, -4.3, -3.6, 0.0, 1.1, red)
	s.trim(-17.8, -0.2, -4.35, -3.5, 1.1, 1.18, kit.steel(s))
	s.trim(-17.8, 5.9, -4.2, -4.0, 3.0, ROOF, cream)
	for i in 3:
		var x := -14.5 + i * 5.4
		s.trim(x - 2.3, x + 2.3, -3.98, -3.92, 3.05, 4.25, kit.glow(s, Color("ffb35a"), 0.5 if i != 1 else 0.12))
		kit.say(s, ["THE FAMILY BOX\n8 PC  .  2 SIDES\nDONT ASK", "BISCUITS\nRED BEANS\nSLOP (LARGE)", "KIDS EAT\nWHAT THEY\nARE GIVEN"][i], Vector3(x, 3.65, -3.9), 0.0, 0.22, Color("2a0b05"))
	for x in [-15.0, -11.0, -7.0]:
		s.box(x - 0.35, x + 0.35, -4.1, -3.75, 1.18, 1.55, kit.dark(s))
	# Booths down the front, some of them pushed over against the windows.
	for i in 4:
		var x := -14.5 + i * 3.9 if i < 3 else 11.5
		var tipped := i == 1
		kit.table(s, Vector3(x, 0, 2.4), 1.7, 1.0, tipped)
		if not tipped:
			for side in [-1.0, 1.0]:
				var mark := Props.begin(s)
				B.add_box(s.root, "Seat", Vector3(x, 0.25, 2.4 + side * 0.95), Vector3(1.8, 0.5, 0.5), seat)
				B.add_box(s.root, "SeatBack", Vector3(x, 0.8, 2.4 + side * 1.18), Vector3(1.8, 0.7, 0.14), seat)
				Props.end(mark, "furniture")
	kit.table(s, Vector3(-13.0, 0, -1.6), 1.6, 0.9, true)
	kit.table(s, Vector3(-6.5, 0, -1.2), 1.6, 0.9)
	kit.crate(s, Vector3(-16.6, 0, 4.6), 1.0, 0.3)
	kit.crate(s, Vector3(-16.4, 0, 3.4), 0.8, 0.9)
	# Somebody made a shrine of the drinks machine.
	s.box(-17.7, -16.5, -3.4, -2.2, 0.0, 1.9, kit.rust(s))
	for k in 3:
		B.add_detail_cylinder(s.root, "Candle", Vector3(-16.3, 0.2 + k * 0.06, -3.2 + k * 0.4), 0.04, 0.05, 0.35, kit.glow(s, Color("ffc36a"), 2.2))
	kit.picture(s, "portrait4", Vector3(-17.78, 2.6, -2.8), PI / 2, 0.9, 1.15)
	kit.say(s, "WE DONT SERVE OUTSIDERS\nWE SERVE THEM", Vector3(-17.8, 2.4, 4.0), PI / 2, 0.3, Color("5c0d08"))
	kit.stain(s, Vector3(-2.0, 0.04, 0.4), 1.6, 1)
	kit.stain(s, Vector3(1.4, 0.04, -3.0), 1.0, 2)
	kit.spots.append_array([Vector3(-10.0, 0.9, 0.0), Vector3(9.0, 0.9, 0.0)])
	s.pickups.append({"kind": "shotgun", "pos": Vector3(-9.0, 1.75, -3.95), "fixed": true})

static func _kitchen(s, kit) -> void:
	var steel: StandardMaterial3D = kit.steel(s)
	var grease: StandardMaterial3D = s.m(Color("3a2a08"), 0.4, 0.2)
	# The fryers, still going.
	for i in 4:
		var x := -16.6 + i * 1.5
		s.box(x - 0.6, x + 0.6, -15.7, -14.6, 0.0, 1.0, steel)
		s.trim(x - 0.45, x + 0.45, -15.5, -14.8, 1.0, 1.02, kit.glow(s, Color("c97c12"), 0.55) if i < 3 else grease)
	B.add_detail(s.root, "Hood", Vector3(-14.4, 2.9, -15.0), Vector3(6.4, 0.7, 1.6), steel)
	B.add_detail(s.root, "Duct", Vector3(-14.4, 3.9, -15.2), Vector3(1.0, 1.3, 0.8), steel)
	# Prep tables with what is on them.
	for spot: Vector3 in [Vector3(-13.0, 0, -9.0), Vector3(-6.0, 0, -9.0)]:
		kit.table(s, spot, 2.6, 1.1, false, steel)
		for k in 3:
			B.add_detail(s.root, "Cut", spot + Vector3(-0.8 + k * 0.75, 0.93, 0.1), Vector3(0.45, 0.18, 0.32), s.m(Color("7a3128"), 0.1, 0.45), Vector3(0, k * 0.7, 0))
		B.add_detail(s.root, "Cleaver", spot + Vector3(0.9, 0.87, -0.3), Vector3(0.4, 0.03, 0.18), steel, Vector3(0, 0.6, 0))
		kit.stain(s, spot + Vector3(0.4, 0.04, 0.8), 1.2, 5)
	for i in 3:
		s.box(-2.0 + i * 1.6, -0.7 + i * 1.6, -15.7, -14.9, 0.0, 1.9, kit.rust(s))
	# Hooks on a rail where the baskets used to hang.
	s.trim(-9.0, 1.0, -12.05, -11.95, 3.3, 3.42, kit.dark(s))
	for i in 6:
		var x := -8.4 + i * 1.8
		s.trim(x - 0.015, x + 0.015, -12.02, -11.98, 2.4, 3.3, steel)
		if i % 2 == 0:
			kit.carcass(s, Vector3(x, 2.4, -12.0), 0.55)
	kit.say(s, "EMPLOYEES MUST\nWASH THE EVIDENCE", Vector3(5.82, 2.4, -12.5), -PI / 2, 0.26, Color("1c1a16"))

static func _back_rooms(s, kit, cream) -> void:
	var tile: StandardMaterial3D = kit.tiles(s)
	var steel: StandardMaterial3D = kit.steel(s)
	kit.wall(s, "x", 6.0, -15.8, 5.8, 0.0, ROOF, cream, [[1.0, 4.0], [-7.5, -4.5]])
	kit.wall(s, "z", -1.0, 6.2, 17.8, 0.0, ROOF, cream)
	kit.wall(s, "z", -9.0, 6.2, 17.8, 0.0, ROOF, cream, [[10.0, 13.0]])
	# Restrooms.
	for i in 2:
		var z := 0.6 + i * 2.4
		s.box(14.2, 17.8, z + 1.0, z + 1.1, 0.0, 2.2, tile)
		s.box(16.8, 17.6, z - 0.2, z + 0.5, 0.0, 0.45, s.m(Color("c9c3ac"), 0.1, 0.25))
		kit.stain(s, Vector3(15.2, 0.04, z), 1.0, 9 + i)
	s.box(9.0, 12.5, 5.0, 5.8, 0.75, 0.95, tile)
	s.trim(9.2, 12.3, 5.82, 5.85, 1.3, 2.4, s.m(Color("31393a"), 0.9, 0.08))
	kit.say(s, "HE IS IN THE WALLS", Vector3(10.7, 1.9, 5.8), PI, 0.24, Color("5c0d08"))
	# Storage.
	for i in 3:
		var x := 14.0 + i * 1.3
		for k in 3:
			s.trim(x - 0.55, x + 0.55, -8.7, -8.0, 0.55 + k * 0.8, 0.62 + k * 0.8, kit.rust(s))
			B.add_detail(s.root, "Tin", Vector3(x, 0.82 + k * 0.8, -8.35), Vector3(0.7, 0.36, 0.45), kit.planks(s, Color(0.6, 0.5, 0.34)))
		s.box(x - 0.6, x + 0.6, -8.8, -8.6, 0.0, 2.6, kit.rust(s))
	kit.crate(s, Vector3(7.4, 0, -2.2), 1.0, 0.2)
	kit.barrel(s, Vector3(8.8, 0, -8.2))
	# The walk-in freezer: white walls, dead compressor, and what hangs in it.
	s.trim(6.2, 17.8, -15.8, -15.7, 0.0, ROOF - 0.4, steel)
	s.trim(17.7, 17.8, -15.8, -9.2, 0.0, ROOF - 0.4, steel)
	s.trim(6.2, 17.8, -9.25, -9.18, 3.0, ROOF - 0.4, steel)
	s.trim(6.4, 17.6, -12.55, -12.45, 3.5, 3.6, kit.dark(s))
	for i in 5:
		var x := 7.6 + i * 2.3
		s.trim(x - 0.02, x + 0.02, -12.52, -12.48, 2.7, 3.5, steel)
		kit.carcass(s, Vector3(x, 2.7, -12.5), 0.95)
	s.box(6.4, 7.6, -15.6, -14.4, 0.0, 1.1, steel)
	kit.say(s, "COUSINS", Vector3(12.0, 3.1, -15.66), 0.0, 0.4, Color("1c1a16"))
	s.pickups.append({"kind": "launcher", "pos": Vector3(16.6, 0.9, -14.6), "fixed": true})
	s.pickups.append({"kind": "health", "pos": Vector3(12.0, 0.8, -3.0)})
	kit.spots.append(Vector3(11.0, 0.9, 2.0))

static func _roof(s, kit, orange, red) -> void:
	var tar: StandardMaterial3D = kit.concrete(s, Color(0.24, 0.23, 0.22))
	s.box(-18.2, 18.2, -16.2, 6.2, ROOF, ROOF + 0.3, tar)
	var top := ROOF + 0.3
	# A parapet to crouch behind, open where the back stair comes up.
	s.box(-18.3, 18.3, 5.9, 6.3, top, top + 0.8, orange)
	s.box(-18.3, 18.3, -16.3, -15.9, top, top + 0.8, orange)
	s.box(-18.3, -17.9, -15.9, 5.9, top, top + 0.8, orange)
	s.box(17.9, 18.3, -15.9, -7.2, top, top + 0.8, orange)
	s.box(17.9, 18.3, -3.8, 5.9, top, top + 0.8, orange)
	for spot: Vector3 in [Vector3(-10, top, -10), Vector3(8, top, -6)]:
		s.box(spot.x - 1.4, spot.x + 1.4, spot.z - 1.0, spot.z + 1.0, top, top + 1.1, kit.steel(s))
		B.add_detail_cylinder(s.root, "Fan", spot + Vector3(0, 1.14, 0), 0.6, 0.6, 0.08, kit.dark(s))
	# The roof board, half its tubes out.
	s.box(-8.0, 8.0, 4.6, 5.0, top + 0.8, top + 3.4, red)
	kit.say(s, BRAND, Vector3(0, top + 2.35, 5.05), 0.0, 1.6, Color("ffb02e"))
	kit.say(s, SLOGAN, Vector3(0, top + 1.2, 5.05), 0.0, 0.55, Color("ffe6b4"))
	for x in [-7.4, 7.4]:
		s.trim(x - 0.1, x + 0.1, 4.7, 4.9, top, top + 0.8, kit.dark(s))
	# Sandbags and a chair where somebody kept watch.
	for i in 5:
		s.box(-16.8 + i * 0.9, -16.0 + i * 0.9, 4.6, 5.5, top, top + 0.55, kit.planks(s, Color(0.52, 0.46, 0.32)))
	s.box(21.8, 21.9, -7.2, -3.8, ROOF, ROOF + 1.1, kit.rust(s))
	s.box(18.0, 21.8, -7.2, -3.8, ROOF, top, kit.planks(s))
	s.flight("Roof stairs", Vector3(20.0, 0.0, 8.0), Vector3(20.0, top, -3.8), 2.6, kit.planks(s))
	s.pickups.append({"kind": "sniper", "pos": Vector3(-14.0, top + 0.8, 3.0), "fixed": true})
	s.pickups.append({"kind": "health", "pos": Vector3(12.0, top + 0.8, -12.0)})
	kit.spots.append(Vector3(2.0, top + 0.9, -4.0))

static func _lot(s, kit, orange, red, cream) -> void:
	var tar: StandardMaterial3D = Streets.surface("Concrete_Floor_Texture", "5a5750", 5.0)
	s.trim(-34.0, 34.0, 6.4, 35.0, 0.005, 0.025, tar)
	s.trim(-32.0, -18.4, -20.0, 6.4, 0.005, 0.025, tar)
	for x in range(-12, 13, 6):
		s.trim(x - 0.07, x + 0.07, 16.0, 21.0, 0.026, 0.03, cream)
	# The tall sign by the road.
	var post: StandardMaterial3D = kit.rust(s)
	s.box(-31.3, -30.7, 28.7, 29.3, 0.0, 12.0, post)
	s.box(-35.6, -26.4, 28.6, 29.4, 12.0, 16.4, red)
	s.trim(-35.3, -26.7, 29.4, 29.45, 12.3, 16.1, kit.glow(s, Color("ff7a14"), 0.55))
	s.trim(-35.3, -26.7, 28.55, 28.6, 12.3, 16.1, kit.glow(s, Color("ff7a14"), 0.55))
	for face in [[29.5, 0.0], [28.5, PI]]:
		kit.say(s, BRAND, Vector3(-31.0, 14.9, face[0]), face[1], 2.1, Color("fff3d6"))
		kit.say(s, SLOGAN, Vector3(-31.0, 13.1, face[0]), face[1], 0.7, Color("3a0803"))
	kit.say(s, "NOW SERVING: YOU", Vector3(-31.0, 11.4, 29.5), 0.0, 0.55, Color("c9ffd0"))
	# The drive-through: speaker board and canopy over the window.
	s.box(-27.4, -26.8, -5.0, -4.6, 0.0, 2.3, post)
	s.box(-27.6, -26.6, -5.1, -4.5, 1.1, 2.3, red)
	s.trim(-26.55, -26.5, -5.0, -4.6, 1.3, 2.1, kit.glow(s, Color("9dff8a"), 0.6))
	kit.say(s, "ORDER HERE\nOR ELSE", Vector3(-26.48, 1.75, -4.8), PI / 2, 0.22, Color("041a06"))
	s.box(-21.4, -18.0, -12.4, -7.2, 3.1, 3.3, red)
	s.box(-21.4, -21.2, -12.4, -12.2, 0.0, 3.1, post)
	s.box(-21.4, -21.2, -7.4, -7.2, 0.0, 3.1, post)
	kit.say(s, "DRIVE THRU\nDONT STOP", Vector3(-21.45, 3.65, -9.8), -PI / 2, 0.42, Color("ffd36b"))
	# What nobody came back for.
	Streets.vehicle(s, "Pick_Up_1", Vector3(-10.0, 0.0, 17.5), 0.25)
	Streets.vehicle(s, "Car_1_R", Vector3(8.5, 0.0, 19.0), PI - 0.5)
	Streets.vehicle(s, "Van_1", Vector3(30.0, 0.0, 24.0), PI / 2 + 0.2)
	for x in [-2.0, 3.0]:
		var mark := Props.begin(s)
		B.add_box(s.root, "Bin", Vector3(x * 4.0, 0.65, 8.2), Vector3(0.9, 1.3, 0.9), s.m(Color("2c3a26"), 0.3, 0.6))
		Props.end(mark, "bin")
	# The barricade across the lot.
	for i in 6:
		var x := -26.0 + i * 3.1 if i < 3 else 13.0 + (i - 3) * 3.1
		kit.barrel(s, Vector3(x, 0, 32.0), Color("6a2412") if i % 2 else Color("3f4632"))
		B.add_box(s.root, "Sheet", Vector3(x + 1.5, 0.7, 32.0), Vector3(2.2, 1.4, 0.12), kit.tin(s), Vector3(0.1, 0.06 * (i % 3 - 1), 0))
	s.pickups.append({"kind": "nailer", "pos": Vector3(-24.0, 0.8, -10.0)})
	s.pickups.append({"kind": "health", "pos": Vector3(24.0, 0.8, 31.0)})

static func _farm(s, kit) -> void:
	var straw: StandardMaterial3D = kit.planks(s, Color(0.72, 0.60, 0.28))
	var tin: StandardMaterial3D = kit.tin(s)
	var post: StandardMaterial3D = kit.planks(s, Color(0.40, 0.32, 0.24))
	# Hog pens, east. Their gates stand open.
	for row in 2:
		var z := -24.0 + row * 13.0
		kit.fence(s, Vector3(26, 0, z), Vector3(42, 0, z))
		kit.fence(s, Vector3(42, 0, z), Vector3(42, 0, z + 9))
		kit.fence(s, Vector3(26, 0, z + 9), Vector3(42, 0, z + 9))
		kit.fence(s, Vector3(34, 0, z), Vector3(34, 0, z + 9))
		kit.fence(s, Vector3(26, 0, z), Vector3(26, 0, z + 3))
		s.box(35.0, 40.0, z + 0.6, z + 1.4, 0.0, 0.5, tin)
		s.trim(35.2, 39.8, z + 0.75, z + 1.25, 0.5, 0.54, s.m(Color("4a3a1c"), 0.1, 0.3))
		for k in 4:
			s.trim(27.5 + k * 3.4, 29.6 + k * 3.4, z + 5.0, z + 7.6, 0.0, 0.07 + k * 0.01, straw)
		kit.stain(s, Vector3(38.0, 0.02, z + 5.0), 2.0, row)
	kit.say(s, "PEN 1: GOOD BOYS\nPEN 2: NEPHEWS", Vector3(25.8, 1.6, -15.5), -PI / 2, 0.3, Color("e8dcc0"))
	# The feed shed.
	s.box(28.0, 42.0, 10.0, 10.3, 0.0, 3.6, tin)
	s.box(41.7, 42.0, 10.3, 18.0, 0.0, 3.6, tin)
	for x in [28.2, 35.0]:
		s.box(x - 0.15, x + 0.15, 17.7, 18.0, 0.0, 3.6, post)
	s.box(27.6, 42.4, 9.6, 18.6, 3.6, 3.75, tin)
	for i in 5:
		var mark := Props.begin(s)
		B.add_box(s.root, "Sack", Vector3(30.0 + i * 2.1, 0.45, 11.4), Vector3(1.4, 0.9, 1.0), straw, Vector3(0, i * 0.4, 0))
		Props.end(mark, "crate")
	kit.say(s, "FEED\n(FORMERLY THE MANAGER)", Vector3(35.0, 2.7, 10.45), 0.0, 0.3, Color("e8dcc0"))
	kit.spots.append(Vector3(36.0, 0.9, 14.0))
	# The processing shed, west.
	kit.wall(s, "z", -26.0, -42.0, -28.0, 0.0, 3.6, tin, [], [])
	kit.wall(s, "z", -14.0, -42.0, -28.0, 0.0, 3.6, tin, [[-37.0, -33.0]])
	kit.wall(s, "x", -42.0, -26.0, -14.0, 0.0, 3.6, tin)
	kit.wall(s, "x", -28.0, -26.0, -14.0, 0.0, 3.6, tin, [[-22.0, -18.0]])
	s.box(-42.4, -27.6, -26.4, -13.6, 3.6, 3.8, tin)
	kit.table(s, Vector3(-36.0, 0, -22.0), 3.0, 1.2, false, kit.steel(s))
	kit.stain(s, Vector3(-36.0, 0.02, -20.4), 2.4, 4)
	for i in 4:
		s.trim(-40.5 + i * 2.6, -40.4 + i * 2.6, -24.6, -24.5, 1.9, 3.6, kit.steel(s))
	s.pickups.append({"kind": "health", "pos": Vector3(-39.0, 0.8, -17.0)})
	# Generators behind the kitchen, and their fuel.
	for i in 2:
		var x := -5.0 + i * 4.2
		s.box(x, x + 2.8, -23.4, -21.6, 0.0, 1.5, s.m(Color("5b5a22"), 0.45, 0.5))
		s.trim(x + 0.3, x + 1.3, -21.62, -21.58, 0.7, 1.3, kit.dark(s))
		B.add_detail_cylinder(s.root, "Exhaust", Vector3(x + 2.4, 2.0, -22.5), 0.09, 0.09, 1.0, kit.dark(s))
		for k in 3:
			s.trim(x + 0.2 + k * 0.25, x + 0.35 + k * 0.25, -21.58, -21.54, 1.0, 1.15, kit.glow(s, Color("7dff6a"), 1.4))
	for i in 4:
		kit.barrel(s, Vector3(5.6 + i * 0.95, 0, -23.0 + (i % 2) * 0.7), Color("7a1d10"))
	# A tractor left where it stopped.
	_tractor(s, kit, Vector3(14.0, 0, -26.0))
	# The perimeter, broken in places.
	kit.fence(s, Vector3(-45, 0, -30), Vector3(-6, 0, -30))
	kit.fence(s, Vector3(6, 0, -30), Vector3(24, 0, -30))
	kit.fence(s, Vector3(45, 0, -30), Vector3(45, 0, -8))
	kit.fence(s, Vector3(45, 0, 4), Vector3(45, 0, 34))
	kit.fence(s, Vector3(-45, 0, -8), Vector3(-45, 0, 34))

static func _tractor(s, kit, at: Vector3) -> void:
	var green: StandardMaterial3D = s.m(Color("31461f"), 0.45, 0.55)
	s.box(at.x - 1.9, at.x + 1.4, at.z - 0.6, at.z + 0.6, 0.7, 1.5, green)
	s.box(at.x + 0.2, at.x + 1.6, at.z - 0.8, at.z + 0.8, 1.5, 1.7, green)
	for dx in [0.3, 1.5]:
		for dz in [-0.75, 0.75]:
			s.trim(at.x + dx - 0.05, at.x + dx + 0.05, at.z + dz - 0.05, at.z + dz + 0.05, 1.7, 3.0, kit.dark(s))
	s.box(at.x + 0.1, at.x + 1.7, at.z - 0.95, at.z + 0.95, 3.0, 3.1, green)
	for spec in [[Vector3(1.1, 0.85, -0.95), 0.85], [Vector3(1.1, 0.85, 0.95), 0.85], [Vector3(-1.5, 0.45, -0.75), 0.45], [Vector3(-1.5, 0.45, 0.75), 0.45]]:
		B.add_detail_cylinder(s.root, "Wheel", at + spec[0], spec[1], spec[1], 0.42, kit.dark(s), Vector3(PI / 2, 0, 0))
	B.add_detail_cylinder(s.root, "Pipe", at + Vector3(-1.0, 2.1, 0.35), 0.08, 0.08, 1.3, kit.rust(s))

static func _walks(kit) -> void:
	var up := ROOF + 0.3
	kit.walks.append_array([
		[Vector3(0, 0.2, 40), Vector3(-1, 0.2, 24), Vector3(-1, 0.2, 9), Vector3(-1, 0.2, 4), Vector3(-1, 0.2, -1), Vector3(1.5, 0.2, -2.5), Vector3(1.5, 0.2, -6.5), Vector3(-9.5, 0.2, -6.5), Vector3(-10.5, 0.2, -13), Vector3(-10.5, 0.2, -18), Vector3(-10, 0.2, -27), Vector3(0, 0.2, -30)],
		[Vector3(1.5, 0.2, -6.5), Vector3(4, 0.2, -6), Vector3(8, 0.2, -6), Vector3(11.5, 0.2, -6), Vector3(11.5, 0.2, -12), Vector3(11.5, 0.2, -10.5)],
		[Vector3(-1, 0.2, -1), Vector3(3, 0.2, 2.5), Vector3(9, 0.2, 2.5)],
		[Vector3(8, 0.2, -6), Vector3(14, 0.2, -2.75), Vector3(20, 0.2, -2.75)],
		[Vector3(-1, 0.2, 4), Vector3(-9, 0.2, 0.5), Vector3(-15, 0.2, 0.5), Vector3(-21, 0.2, 0.5), Vector3(-24, 0.2, 8), Vector3(-24, 0.2, 24), Vector3(-1, 0.2, 24)],
		[Vector3(-1, 0.2, 9), Vector3(20, 0.2, 10), Vector3(20, 0.2, 8.6), Vector3(20, up + 0.2, -4.4), Vector3(20, up + 0.2, -5.5), Vector3(14, up + 0.2, -5.5), Vector3(0, up + 0.2, -5), Vector3(-14, up + 0.2, 0)],
		[Vector3(-24, 0.2, 8), Vector3(-25, 0.2, -12), Vector3(-25, 0.2, -20), Vector3(-25, 0.2, -20), Vector3(-30, 0.2, -20), Vector3(-35, 0.2, -18), Vector3(-35, 0.2, -11), Vector3(-25, 0.2, -12)],
		[Vector3(-30, 0.2, -20), Vector3(-10, 0.2, -27)],
		[Vector3(20, 0.2, 10), Vector3(24, 0.2, 7), Vector3(24, 0.2, -8), Vector3(24, 0.2, -19), Vector3(30, 0.2, -19.5), Vector3(38, 0.2, -19.5)],
		[Vector3(24, 0.2, -8), Vector3(30, 0.2, -6.5), Vector3(38, 0.2, -6.5)],
		[Vector3(24, 0.2, 7), Vector3(34, 0.2, 14), Vector3(34, 0.2, 22), Vector3(20, 0.2, 24), Vector3(-1, 0.2, 24)],
		[Vector3(0, 0.2, -30), Vector3(24, 0.2, -28), Vector3(44, 0.2, -26)],
		[Vector3(-10, 0.2, -27), Vector3(-44, 0.2, -26)],
	])
