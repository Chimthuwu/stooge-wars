extends RefCounted
# The walk-up: one block that can be climbed from the street door to a gathering place on its roof, with
# flats, a kitchen, a wash house and a residents' hall on the way. Three 11 m flights sit along the north
# wall; the floors are cut away over them.
const Builder := preload("res://arena_builder.gd")
const Works := preload("res://lowline_works.gd")
const Rooms := preload("res://lowline_rooms.gd")
const Life := preload("res://vice_life.gd")

const STOREY := 14.0 / 3.0
const FOOT := -32.0          # x of the lower end of the flights
const NEAR := 58.2           # z of the first and third flight
const FAR := 60.7            # z of the second
const WELL := 62.0           # south edge of the stairwell

static func build(site, kit, b: Array) -> void:
	var x0: float = b[0]
	var x1: float = b[1]
	var z0: float = b[2]
	var z1: float = b[3]
	var cx := (x0 + x1) * 0.5
	var shell := Works._m(Color("6e5c50"))
	var deck := Works._m(Color("5d5a55"))
	var wall := Works._m(Color("625c50"))
	var iron := Works._m(Color("3c4245"), 0.6, 0.45)
	var bulb := Works._m(Color(1.0, 0.78, 0.5), 0.0, 0.4, 2.0)
	Builder.add_wall(site.root, "TenementS", "z", z1 - 0.6, z1, x0, x1, 0.0, 13.6, [{"lo": cx - 1.6, "hi": cx + 1.6, "top": 3.2}], shell)
	Builder.add_wall(site.root, "TenementN", "z", z0, z0 + 0.6, x0, x1, 0.0, 13.6, [], shell)
	Builder.add_wall(site.root, "TenementW", "x", x0, x0 + 0.6, z0, z1, 0.0, 13.6, [], shell)
	Builder.add_wall(site.root, "TenementE", "x", x1 - 0.6, x1, z0, z1, 0.0, 13.6, [], shell)
	var ix0 := x0 + 0.6
	var ix1 := x1 - 0.6
	for level in [1, 2, 3]:
		var y: float = level * STOREY
		var a := x0 if level == 3 else ix0
		var c := x1 if level == 3 else ix1
		var n := z0 if level == 3 else z0 + 0.6
		var s := z1 if level == 3 else z1 - 0.6
		var mat := deck
		Works._box(site, a, c, y - 0.3, y, n, 57.0, mat)
		Works._box(site, a, FOOT, y - 0.3, y, 57.0, WELL, mat)
		Works._box(site, FOOT + 11.0, c, y - 0.3, y, 57.0, WELL, mat)
		Works._box(site, a, c, y - 0.3, y, WELL, s, mat)
		# Rails round the stairwell, open only where a flight arrives or leaves.
		Works._box(site, FOOT, FOOT + 11.0, y, y + 1.0, WELL, WELL + 0.12, iron)
		if level == 1:
			Works._box(site, FOOT - 0.12, FOOT, y, y + 1.0, 57.0, WELL, iron)
		elif level == 2:
			Works._box(site, FOOT + 11.0, FOOT + 11.12, y, y + 1.0, 57.0, WELL, iron)
		else:
			Works._box(site, FOOT - 0.12, FOOT, y, y + 1.0, z0, WELL, iron)
			Works._box(site, FOOT + 11.0, FOOT + 11.12, y, y + 1.0, 59.5, WELL, iron)
	Works._stairs(site, "TenementA", Vector3(FOOT, 0, NEAR), Vector3(FOOT + 11, STOREY, NEAR), 2.4)
	Works._stairs(site, "TenementB", Vector3(FOOT + 11, STOREY, FAR), Vector3(FOOT, STOREY * 2.0, FAR), 2.4)
	Works._stairs(site, "TenementC", Vector3(FOOT, STOREY * 2.0, NEAR), Vector3(FOOT + 11, 14.0, NEAR), 2.4)

	var rng := RandomNumberGenerator.new()
	rng.seed = 4088
	var kinds := [["shop", "laundry", "repair", "kitchen", "shop", "hall"], ["flats", "flats", "kitchen", "flats", "laundry", "flats"], ["flats", "flats", "hall", "flats", "kitchen", "flats"]]
	var rows := 3
	var front := 65.0
	var depth := (z1 - 0.6 - front) / rows
	for level in 3:
		var y: float = level * STOREY
		var top := y + STOREY - 0.3
		for side in [-1.0, 1.0]:
			var at: float = cx + side * 1.8
			var far: float = ix0 if side < 0.0 else ix1
			var openings: Array = []
			for r in rows:
				var mid := front + depth * (r + 0.5)
				openings.append({"lo": mid - 1.2, "hi": mid + 1.2, "top": y + 3.0})
			Builder.add_wall(site.root, "TenementHall", "x", at - 0.15, at + 0.15, front, z1 - 0.6, y, top, openings, wall)
			for r in rows:
				var zc := front + depth * r
				Works._box(site, minf(at, far), maxf(at, far), y, top, zc - 0.15, zc + 0.15, wall)
				Rooms.furnish(site, kit, rng, minf(at + side * 0.15, far), maxf(at + side * 0.15, far), zc + 0.15, zc + depth - 0.15, y, kinds[level][r * 2 + (0 if side < 0.0 else 1)])
		# The stair lobby: lamps, a number, a bench and whatever people leave on the landings.
		Works._trim(site, cx - 0.7, cx + 0.7, top - 0.09, top - 0.02, 63.3, 63.6, bulb)
		Builder.add_arena_fill(site.root, Vector3(cx, y + 3.2, 61.0), Color(1.0, 0.72, 0.44), 9.0)
		Builder.add_arena_fill(site.root, Vector3(cx, y + 3.2, 76.0), Color(1.0, 0.72, 0.44), 6.0)
		Works._say(site, ["GROUND  -  SHOPS", "FIRST FLOOR", "SECOND FLOOR"][level], Vector3(cx + 6.6, y + 2.7, front - 0.2), PI, 0.34, Color("e8d9a8"))
		kit.prop("pottedPlant", Vector3(ix1 - 0.6, y, 64.2))
		kit.prop("bench", Vector3(ix0 + 0.5, y, 63.6), PI * 0.5)
		kit.prop("cardboardBoxClosed", Vector3(ix1 - 1.4, y, 64.3), 0.3)
		kit.prop("trashcan", Vector3(ix0 + 0.6, y, 61.0))
	Works._say(site, "STAIRS  -  ROOF GARDEN", Vector3(cx, 3.6, z1 + 0.34), 0.0, 0.42, Color("ffd9a0"))
	_roof(site, kit, rng, x0, x1, z0, z1)
	_graph(site, cx, x1, z1)

# The roof: shared tables, a cooking corner, planters and lamps on strings.
static func _roof(site, kit, rng: RandomNumberGenerator, x0: float, x1: float, z0: float, z1: float) -> void:
	var crowd = site.root.get_node("LowlineCivilians")
	var iron := Works._m(Color("3c4245"), 0.6, 0.45)
	var rust := Works._m(Color("6e4a34"), 0.35, 0.75)
	var soil := Works._m(Color("3b2f24"))
	var leaf := Works._m(Color("4d6a3c"))
	var bulb := Works._m(Color(1.0, 0.76, 0.45), 0.0, 0.4, 2.2)
	var cx := (x0 + x1) * 0.5
	Works._box(site, x0, x1, 14.0, 15.0, z1 - 0.3, z1, rust)
	Works._box(site, x0, x0 + 0.3, 14.0, 15.0, 61.0, z1 - 0.3, rust)
	Works._box(site, x1 - 0.3, x1, 14.0, 15.0, 61.0, z1 - 0.3, rust)
	for x in [x0 + 2.0, cx, x1 - 2.0]:
		for z in [65.0, 84.0]:
			Works._box(site, x - 0.07, x + 0.07, 14.0, 17.2, z - 0.07, z + 0.07, iron)
	for z in [65.0, 74.5, 84.0]:
		Works._trim(site, x0 + 2.0, x1 - 2.0, 17.05, 17.07, z - 0.01, z + 0.01, iron)
		var x := x0 + 3.0
		while x < x1 - 2.5:
			Works._trim(site, x - 0.07, x + 0.07, 16.85, 17.02, z - 0.07, z + 0.07, bulb)
			x += 1.7
	for t in [Vector3(cx - 8, 14, 70), Vector3(cx + 7, 14, 72), Vector3(cx - 6, 14, 80)]:
		kit.prop("tableRound", t, 0.0, 0.8)
		kit.solid(t + Vector3(0, 0.4, 0), Vector3(1.2, 0.8, 1.2))
		kit.food("plate-dinner", t + Vector3(0, 0.82, 0), 0.0, 0.4)
		for s in 3:
			var a := TAU * s / 3.0
			var at: Vector3 = t + Vector3(sin(a), 0, cos(a)) * 1.05
			kit.prop("chair", at, a + PI)
			if s < 2:
				crowd.sit(Life._look(rng, rng.randf() < 0.5, false), at + Vector3(0, 0.53, 0), a + PI, false, 0.53)
	kit.prop("loungeSofa", Vector3(cx + 8, 14, 82), PI)
	kit.prop("loungeChair", Vector3(cx + 11, 14, 80), -PI * 0.5)
	kit.prop("tableCoffee", Vector3(cx + 8, 14, 80.4))
	kit.prop("speaker", Vector3(cx + 5.8, 14, 82.4), PI)
	kit.solid(Vector3(cx + 8, 14.45, 82), Vector3(2.15, 0.9, 0.9))
	for k in 3:
		kit.prop("kitchenStove", Vector3(x1 - 1.0, 14, 67.0 + k * 1.0), -PI * 0.5)
		kit.food(["pot-stew", "pan-stew", "steamer"][k], Vector3(x1 - 1.0, 15.0, 67.0 + k * 1.0), 0.0, 0.7)
	kit.solid(Vector3(x1 - 1.0, 14.5, 68.0), Vector3(1.0, 1.0, 3.0))
	crowd.add("work", Life._look(rng, true, false), Vector3(x1 - 2.2, 14, 68.0), PI * 0.5)
	# Planters along the west side.
	for k in 6:
		var z := 66.0 + k * 3.2
		Works._box(site, x0 + 0.5, x0 + 1.5, 14.0, 14.5, z, z + 2.4, rust)
		Works._trim(site, x0 + 0.55, x0 + 1.45, 14.5, 14.55, z + 0.05, z + 2.35, soil)
		for j in 5:
			var pz: float = z + 0.3 + j * 0.45
			Works._trim(site, x0 + 0.7, x0 + 1.3, 14.5, 14.5 + rng.randf_range(0.2, 0.7), pz, pz + 0.3, leaf)
	# Vegetable beds down the middle, washing, a tarp over the sofas and the block's own shed.
	for row in 3:
		var bz := 65.8 + row * 1.7
		Works._box(site, cx - 15.0, cx - 10.6, 14.0, 14.35, bz, bz + 0.9, rust)
		Works._trim(site, cx - 14.95, cx - 10.65, 14.35, 14.39, bz + 0.05, bz + 0.85, soil)
		for j in 8:
			kit.food(["cabbage", "carrot", "pumpkin"][row], Vector3(cx - 14.6 + j * 0.55, 14.38, bz + 0.45), rng.randf() * TAU, 0.8)
	for line in 3:
		var lz := 76.0 + line * 1.4
		Works._trim(site, cx - 12.0, cx - 7.0, 16.0, 16.02, lz, lz + 0.015, iron)
		var lx := cx - 11.8
		while lx < cx - 7.4:
			Works._trim(site, lx, lx + 0.55, 16.0 - rng.randf_range(0.5, 1.0), 16.0, lz, lz + 0.02, Works._m(Works.CLOTH[rng.randi() % Works.CLOTH.size()]))
			lx += 0.72
	for post in [[cx - 12.0, 76.0], [cx - 12.0, 78.8], [cx - 7.0, 76.0], [cx - 7.0, 78.8]]:
		Works._box(site, post[0] - 0.05, post[0] + 0.05, 14.0, 16.05, post[1] - 0.05, post[1] + 0.05, iron)
	for post in [[cx + 4.6, 78.6], [cx + 12.6, 78.6], [cx + 4.6, 84.4], [cx + 12.6, 84.4]]:
		Works._box(site, post[0] - 0.07, post[0] + 0.07, 14.0, 16.6, post[1] - 0.07, post[1] + 0.07, iron)
	Works._trim(site, cx + 4.4, cx + 12.8, 16.6, 16.66, 81.6, 84.6, Works._m(Color("3c4a48")), Vector3(0.08, 0, 0))
	kit.prop("rugRectangle", Vector3(cx + 8.4, 14.02, 80.8), 0.0, 1.3)
	Works._box(site, x0 + 2.6, x0 + 7.0, 14.0, 16.5, 82.0, 85.6, Works._m(Color("5d696c"), 0.5, 0.55))
	Works._trim(site, x0 + 2.3, x0 + 7.3, 16.5, 16.62, 81.7, 86.0, rust, Vector3(0.08, 0, 0))
	Works._trim(site, x0 + 4.2, x0 + 5.4, 14.0, 16.0, 81.95, 82.0, Works._m(Color("654631")))
	for k in 7:
		var at := Vector3(x0 + 8.0 + (k % 3) * 0.75, 14.0 + (k / 3) * 0.6, 85.0 - (k % 2) * 0.35)
		kit.prop("cardboardBoxClosed", at, rng.randf_range(-0.3, 0.3))
		kit.food("barrel", Vector3(x1 - 2.0 - k * 0.8, 14.0, 62.8), 0.0, 1.2)
	Works._say(site, "ROOF GARDEN  -  SHARE THE WATER", Vector3(cx, 14.8, z1 - 0.32), PI, 0.3, Color("e8d9a8"))
	for at in [Vector3(cx - 6, 16.5, 74), Vector3(cx + 8, 16.5, 78)]:
		Builder.add_arena_fill(site.root, at, Color(1.0, 0.72, 0.42), 11.0)

# Street door, up the three flights, and out over the two bridges to the neighbouring roofs.
static func _graph(site, cx: float, x1: float, z1: float) -> void:
	var nodes := {
		"t_out": Vector3(cx, 0.2, z1 + 2.0), "t_door": Vector3(cx, 0.2, z1 - 2.0), "t_lobby": Vector3(cx, 0.2, 63.5),
		"t_west": Vector3(FOOT - 1.6, 0.2, 63.5), "t_foot": Vector3(FOOT - 1.4, 0.2, NEAR),
		"t_a": Vector3(FOOT + 12.2, STOREY + 0.2, NEAR), "t_b0": Vector3(FOOT + 12.2, STOREY + 0.2, FAR),
		"t_b1": Vector3(FOOT - 1.2, STOREY * 2.0 + 0.2, FAR), "t_c0": Vector3(FOOT - 1.2, STOREY * 2.0 + 0.2, NEAR),
		"t_top": Vector3(FOOT + 12.2, 14.2, NEAR), "t_roof": Vector3(FOOT + 13.0, 14.2, 64.0), "t_deck": Vector3(FOOT - 4.0, 14.2, 64.0),
		"br_e0": Vector3(x1 - 2.0, 14.2, 58.75), "br_e1": Vector3(6.0, 14.2, 58.75), "br_w0": Vector3(-42.0, 14.2, 58.75), "br_w1": Vector3(-62.0, 14.2, 58.75),
		"t_se": Vector3(-7.0, 0.2, z1 + 2.0), "t_m1": Vector3(-8.0, 0.2, 72.0), "t_m2": Vector3(-9.0, 0.2, 53.0),
	}
	for id in nodes:
		site.node(id, nodes[id])
	site.chain(["alley_b", "t_m2", "t_m1", "t_se", "t_out", "t_door", "t_lobby", "t_west", "t_foot", "t_a", "t_b0", "t_b1", "t_c0", "t_top", "t_roof", "br_e0", "br_e1"])
	site.chain(["t_roof", "t_deck", "br_w0", "br_w1"])
