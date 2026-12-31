extends "res://vault/streets.gd"
# ZOMBIE HOGPOCALYPSE: one world, built as the map loads (RUNTIME tells vault_builder so).
# Fogbound is the suburban base town at the north end - the whole town, built by vault/fogbound.gd,
# kept exactly as it is. Out of its south edge the highway runs down to a small downtown (the "mainish
# city"), and past the city the road becomes a levee causeway out into the swamplands. At the far end,
# a day's walk from anywhere, sits Bayou Butchery - relocated here from the old swamp map, its barn and
# pens and the fryer's sign with them. The town, the city and the butchery are all one connected nav
# graph, so the waves (and later the hogs) can walk the whole world.
#
# The plan of the land, north to south:
#   z  -105..  105   Fogbound (vault/fogbound.gd builds it; its lake is the north shore)
#   z  -105.. -165   the highway out of town: the gas stop, the creek culvert
#   z  -175.. -300   the city: three avenues, four cross streets, the blocks between
#   z  -310.. -450   the causeway: a levee road through open swamp water
#   z  -450.. -555   Bayou Butchery: the barn, the pens, the fryer shack, the pits

const RUNTIME := true

const FOG := preload("res://vault/fogbound.gd")

const Z_END := -555.0     # the yard meets the refinery road

static func build(s) -> Dictionary:
	var tar = surface("Concrete_Barricade_Texture", "64717a", 6.0)
	var rust = surface("Shed_Corrugated_Texture", "ab7961", 4.0)
	var tile = surface("Concrete_Floor_Texture", "b8ad95", 5.0)
	var dirt = s.m(Color("8a7858") if living else Color("4a4438"), 0.0, 0.96)
	var grass = s.m(Color("56703c") if living else Color("31402c"), 0.0, 0.98)
	var wood = s.m(Color("8c6d4c") if living else Color("5c4632"), 0.0, 0.9)
	var dark = s.m(Color("1c2226"), 0.0, 0.9)
	var cold = s.m(Color("84c8be"), 0.1, 0.6, 0.52)
	var amber = s.m(Color("ff933b"), 0.1, 0.6, 1.5)
	var red = s.m(Color("c33b28"), 0.05, 0.7)
	var swamp = s.m(Color("2c5648") if living else Color("0e2519"), 0.3, 0.3)

	# The town first: geometry, spawns, nav and loot, exactly as Fogbound has always been.
	FOG.build(s, true)

	# ---------------- the highway out of town (z -105 .. -165)
	s.box(-140, 140, -156, -105, -4.2, -0.03, grass)
	s.box(-140, 140, -165, -156, -4.2, -0.03, grass)
	s.box(-9, 9, -165, -105, -4.05, 0, tar)                    # the road itself
	for d in [-1, 1]:
		s.box(d * 9, d * 9.4, -165, -105, 0, 0.8, rust)        # guard rails
		for z in range(-160, -104, 8):
			s.box(d * 11, d * 11.4, z, z + 0.4, 0, 5.2, wood)  # the light poles
			drum(s, Vector3(d * 11.2, 5.4, z + 0.2), 0.34, 0.3, 0.5, amber)
	# The gas stop on the west side: canopy, pumps, the shop behind.
	s.box(-34, -14, -140, -118, -4.0, 0.02, tile)
	for p in [[-31, -136], [-31, -122], [-17, -136], [-17, -122]]:
		s.box(p[0] - 0.3, p[0] + 0.3, p[1] - 0.3, p[1] + 0.3, 0.02, 1.5, red)
	s.box(-33, -15, -139, -119, 4.6, 5.0, rust)
	for c in [-33, -24, -15]:
		s.box(c, c + 0.5, -138, -120, 0.02, 4.6, cold)
	B.add_wall(s.root, "GasShop", "z", -118.5, -118, -34, -14, 0, 4.2, [{"lo": -28, "hi": -22, "top": 2.6}], tile)
	s.box(-34, -14, -118.5, -106, 4.2, 4.5, tile)
	signboard(s, "GAS", Vector3(-24, 5.6, -117.8), 2.2, Color("e8b13a"))
	# The creek: water in a cut, the road carried over a culvert.
	s.box(-140, 140, -156, -148, -4.2, -1.4, swamp)
	s.box(-9, 9, -156, -148, -1.4, 0, tar)
	s.box(-9.6, 9.6, -156.6, -147.4, -2.2, -1.4, tile)         # the culvert's cheek walls
	for d in [-1, 1]:
		s.box(d * 9, d * 140, -156.5, -155.5, -1.4, -0.6, tile)
		s.box(d * 9, d * 140, -148.5, -147.5, -1.4, -0.6, tile)
	vehicle(s, "Pick_Up_1", Vector3(5.5, 0, -128), 0.5)
	vehicle(s, "Van_1", Vector3(-6.2, 0, -112), PI + 0.3)
	s.node("road_a", Vector3(0, 0, -105))
	s.node("road_b", Vector3(0, 0, -134))
	s.node("gas", Vector3(-24, 0, -128))
	s.node("road_c", Vector3(0, 0, -165))
	# Through the arcade's rear door and between the railway piers.
	s.node("underpass", Vector3(0, 0, -68))
	s.node("rail_exit", Vector3(0, 0, -91))
	s.chain(["alley", "underpass", "rail_exit", "road_a", "road_b", "road_c"])
	s.chain(["road_b", "gas"])
	s.chain(["road_c", "c_n"])

	if living:
		s.node("c_n", Vector3(0, 0, -175))
		s.node("c_s", Vector3(0, 0, -300))
	else: _city(s, tar, rust, tile, dark, amber, red, wood, grass)

	# ---------------- the causeway through the swamp (z -310 .. -450)
	s.box(-140, 140, -450, -310, -4.6, -1.8, swamp)            # the water, both sides of the levee
	s.box(-7, 7, -450, -310, -1.5, 0, dirt)                    # the levee road
	for side in [-1, 1]:
		s.box(side * 7, side * 7.8, -450, -310, -1.5, 0.5, wood)  # edges only, no step across the road
	for z in range(-320, -449, -12):
		for d in [-1, 1]:
			s.box(d * 8.2, d * 8.6, z, z + 0.35, 0, 4.4, wood) # the dead pilings
	preload("res://vault/bayou_flora.gd").causeway(s.root, -1.8)
	for w in [] if living else [[-4, -330], [5, -368], [-5, -406], [3, -440]]:
		drum(s, Vector3(w[0], 0.7, w[1]), 1.6, 1.2, 1.2, rust)  # a flooded car's roof, just showing
	s.node("lev_n", Vector3(0, 0, -310))
	s.node("lev1", Vector3(0, 0, -345))
	s.node("lev2", Vector3(0, 0, -390))
	s.node("lev3", Vector3(0, 0, -430))
	s.node("lev_s", Vector3(0, 0, -450))
	s.chain(["c_s", "lev_n", "lev1", "lev2", "lev3", "lev_s"])
	s.spots.append_array([Vector3(0, 0.8, -352), Vector3(0, 0.8, -412)])
	s.pickups.append_array([
		{"pos": Vector3(3, 0.8, -330), "kind": "health"},
		{"pos": Vector3(-3, 0.8, -400), "kind": "launcher", "fixed": true}])

	# ---------------- Bayou Butchery, relocated (z -450 .. -555)
	s.box(-140, -70, Z_END, -450, -4.6, -0.6, swamp)           # the swamp shallows round the yard
	s.box(70, 140, Z_END, -450, -4.6, -0.6, swamp)
	s.box(-70, 70, Z_END, -450, -4.4, -0.1, dirt)              # the dry yard
	s.box(-7, 7, Z_END, -450, -0.9, 0, dirt)                   # the road continues to the gate
	# The barn: big doors facing the road, the killing floor inside, the loft above.
	B.add_wall(s.root, "BarnFront", "z", -492, -491.4, -26, 26, 0, 9,
		[{"lo": -8, "hi": 8, "top": 6.0}, {"lo": 14, "hi": 20, "top": 3.2}], wood)
	s.box(-26, 26, -491.4, -490.9, 6.0, 9, wood)
	B.add_wall(s.root, "BarnBack", "z", -520, -519.4, -26, 26, 0, 9, [{"lo": -2.5, "hi": 2.5, "top": 4.0}], wood)
	for d in [-1, 1]:
		B.add_wall(s.root, "BarnSide", "x", d * 26.3 - 0.3, d * 26.3 + 0.3, -519.4, -491.4, 0, 9, [{"lo": -508, "hi": -503, "top": 3.4}], wood)
	s.box(-27, 27, -520.6, -490.8, 9, 10.4, rust)              # the roof
	s.box(-8, -2, -492, -491, 0, 6, dark)                       # the door leaf, half open
	if not living: s.box(-20, 20, -516, -496, 0, 0.04, red)                   # the killing floor, what it is now
	preload("res://vault/bayou_kit.gd").say(s, "BAYOU BUTCHERY", Vector3(0, 7.5, -490.75), 0.0)
	for x in [-22, -17, -12, 11, 23]:
		s.trim(x, x + 0.34, -491, -490.72, 0, 9.2, rust)
	s.trim(-20, -19, -516, -496, 0.9, 1.0, tile)               # the gutter, still running
	# The pens east of the barn: rails and mud, empty since the herd left.
	for pen in 3:
		var z0 := -508 + pen * 14
		for x in [34, 56]:
			s.box(x, x + 0.3, z0, z0 + 10, 0, 1.4, wood)
		s.box(34, 56, z0, z0 + 0.3, 0, 1.4, wood)
		s.box(34, 56, z0 + 10, z0 + 10.3, 0, 1.4, wood)
		drum(s, Vector3(45, 0.9, z0 + 5), 0.5, 0.45, 1.6, rust)
	# The fryer shack, and the sign that still hums.
	s.box(-64, -50, -470, -456, -0.1, 3.6, tile)
	s.box(-64, -50, -470, -456, 3.6, 3.9, rust)
	B.add_wall(s.root, "FryerShop", "z", -456, -455.6, -64, -50, 0, 3.6, [{"lo": -60, "hi": -54, "top": 2.4}], tile)
	preload("res://vault/bayou_kit.gd").say(s, "BAYOU BUTCHERY", Vector3(-57, 5.2, -455.4), 0.0)
	preload("res://vault/bayou_kit.gd").say(s, "LAST POOPIES STANDING", Vector3(-57, 2.6, -455.4), 0.0)
	# The pits behind the barn, and the pyre they stopped using.
	for p in [[-40, -530], [-30, -536], [-20, -531]]:
		s.box(p[0] - 3, p[0] + 3, p[1] - 3, p[1] + 3, -0.14, -0.02, dark)
	for d in [[8, -528], [14, -534]]:
		drum(s, Vector3(d[0], 0.5, d[1]), 0.4, 0.36, 1.0, rust)
		drum(s, Vector3(d[0], 1.05, d[1]), 0.42, 0.38, 0.1, amber)
	s.node("gate", Vector3(0, 0, -470))
	s.node("barn", Vector3(0, 0, -496))
	s.node("yard", Vector3(-45, 0, -478))
	s.node("pens", Vector3(45, 0, -498))
	s.node("back", Vector3(0, 0, -524))
	s.node("pits", Vector3(-30, 0, -532))
	s.chain(["lev_s", "gate", "barn", "back"])
	s.chain(["gate", "yard", "pits"])
	s.chain(["barn", "pens"])
	s.spawns.append_array([Vector3(0, 0.2, -500), Vector3(-45, 0.2, -474), Vector3(40, 0.2, -530)])
	s.spots.append_array([Vector3(-18, 0.8, -494), Vector3(45, 0.8, -508), Vector3(-57, 0.8, -450)])
	s.pickups.append_array([
		{"pos": Vector3(-14, 0.8, -500), "kind": "health"},
		{"pos": Vector3(20, 0.8, -512), "kind": "sniper", "fixed": true},
		{"pos": Vector3(-57, 0.8, -452), "kind": "health"}])

	preload("res://vault/fogbound_works.gd").extend(s)
	if living:
		tile_boxes(s.root)
		s.join_static(s.root, 90, false)
		return {}
	var county := preload("res://vault/hog_county.gd").build(s)
	tile_boxes(s.root)
	s.join_static(s.root, 90, false)
	preload("res://vault/hog_blocks.gd").build(s)      # already in batches, in colours a join would drop
	return county


static func _city(s, tar, rust, tile, dark, amber, red, wood, grass) -> void:
	# ---------------- the city (z -175 .. -300)
	s.box(-140, 140, -310, -165, -4.2, -0.03, grass)
	s.box(-95, 95, -310, -165, -4.05, 0, tar)                  # the city ground: streets and blocks alike
	# Avenues (east-west) at z -190, -230, -270; cross streets (north-south) at x -80, -27, 27, 80.
	for z in [-190, -230, -270]:
		for x in range(-90, 91, 6):
			s.trim(x, x + 3.4, z - 0.14, z + 0.14, 0.04, 0.07, s.m(Color("c8b26a"), 0.0, 0.8))
	for x in [-80, -27, 27, 80]:
		for z in range(-298, -166, 6):
			s.trim(x - 0.14, x + 0.14, z, z + 3.4, 0.04, 0.07, s.m(Color("c8b26a"), 0.0, 0.8))
	# The blocks: buildings with lit shopfronts on the avenue side, dark windows above.
	var blocks := [
		[-72, -34, -214, -196], [-20, -6, -214, -196], [6, 20, -214, -196], [34, 72, -214, -196],
		[-72, -34, -254, -236], [-20, -6, -254, -236], [6, 20, -254, -236], [34, 72, -254, -236],
	]
	# Each lot is [west, east, south, north]. Give both avenues a way
	# through the shops, with the windows facing out towards the rally.
	var pane: StandardMaterial3D = s.m(Color("17252a"), 0.3, 0.4)
	var sick: StandardMaterial3D = s.m(Color("98c7b9"), 0.0, 0.3, 0.66)
	for b in blocks.size():
		var r: Array = blocks[b]
		var columns := 3 if r[1] - r[0] > 20 else 1
		var step: float = (r[1] - r[0]) / float(columns)
		var z0: float = r[2] + 0.6
		var z1: float = r[3] - 0.6
		for col in columns:
			var x: float = r[0] + step * col
			var end := x + step - 1.0
			var mid := (x + end) * 0.5
			var high := 10.0 + posmod(3 * b + 5 * col, 4) * 3.5
			var doors := [{"lo": mid - 2.1, "hi": mid + 2.1, "top": 3.0}]
			B.add_wall(s.root, "CityBuilding", "z", z0, z0 + 0.5, x, end, 0, high, doors, tile)
			B.add_wall(s.root, "CityBuilding", "z", z1 - 0.5, z1, x, end, 0, high, doors, tile)
			s.box(x, x + 0.5, z0, z1, 0, high, tile)
			s.box(end - 0.5, end, z0, z1, 0, high, tile)
			s.box(x, end, z0, z1, high, high + 0.6, rust)
			s.trim(x, end, z1, z1 + 1.05, 3.1, 3.4, rust)
			s.trim(x, end, z1, z1 + 0.2, 0, 0.12, dark)
			s.trim(mid - 1.6, mid + 1.6, z1 + 0.78, z1 + 0.92, 3.01, 3.1, sick if b % 2 else red)
			for side in [-1, 1]:
				frame_window(s, mid + side * 3.9, 0.8, z1, 2.3, 1.6, dark, pane)
				for j in 3:
					var at := Vector3(mid + side * 3.9, 1.05 + j * 0.52, z1 + 0.34)
					B.add_detail(s.root, "Boards", at, Vector3(3.1, 0.2, 0.1), wood, Vector3(0, 0, side * (j - 1) * 0.2))
			for floor_index in 5:
				var y := 5.0 + 3.5 * floor_index
				if y + 1.8 > high: break
				for w in 3:
					var lit := posmod(b * 13 + col * 7 + floor_index * 5 + w, 8)
					frame_window(s, mid + (w - 1) * 3.45, y, z1, 2.4, 1.6, dark, amber if lit == 0 else sick if lit == 3 else pane)
				for wall in [x, end]:
					for j in 4:
						var z := z0 + 2.4 + j * 4.0
						s.trim(wall - 0.1, wall + 0.1, z - 1.1, z + 1.1, y, y + 1.55, pane if (j + floor_index + b) % 5 else sick)
	# Street furniture: lamps on the avenues, a few abandoned cars, litter drums, signs.
	for z in [-190, -230, -270]:
		for x in range(-84, 85, 24):
			street_light(s, x, z + 3.4, Color("ffd9a0"))
	var rides := ["Car_1_R", "Van_1", "Pick_Up_1"]
	for c in [[-52, -180, 0], [17, -188, 1], [-40, -226, 2], [66, -224, 0], [-8, -282, 1], [44, -262, 2], [90, -186, 1], [-88, -266, 0]]:
		vehicle(s, rides[c[2]], Vector3(c[0] + 3.0, 0, c[1] + 1.0), 0.4 * (c[2] - 1.0))
	for p in [[-60, -220], [30, -240], [-14, -276]]:
		drum(s, Vector3(p[0], 0.5, p[1]), 0.4, 0.36, 1.0, rust)
		drum(s, Vector3(p[0], 1.05, p[1]), 0.42, 0.38, 0.1, red)
	signboard(s, "QUARANTINE ZONE", Vector3(0, 4.2, -173), 1.6, Color("d8d2c0"))
	signboard(s, "DO NOT ENTER - DEAD INSIDE", Vector3(-80, 4.2, -172.6), 1.1, Color("c8b26a"))
	s.node("c_n", Vector3(0, 0, -175))
	s.node("c_nw", Vector3(-80, 0, -175))
	s.node("c_ne", Vector3(80, 0, -175))
	s.node("c1w", Vector3(-80, 0, -190))
	s.node("c1e", Vector3(80, 0, -190))
	s.node("c1", Vector3(0, 0, -190))
	s.node("c2w", Vector3(-80, 0, -230))
	s.node("c2e", Vector3(80, 0, -230))
	s.node("c2", Vector3(0, 0, -230))
	s.node("c3w", Vector3(-80, 0, -270))
	s.node("c3e", Vector3(80, 0, -270))
	s.node("c3", Vector3(0, 0, -270))
	s.node("c_s", Vector3(0, 0, -300))
	s.node("c_sw", Vector3(-80, 0, -300))
	s.node("c_se", Vector3(80, 0, -300))
	for row in [["c_n", "c_nw", "c1w"], ["c_n", "c_ne", "c1e"], ["c_n", "c1"], ["c1w", "c1", "c1e"],
			["c1", "c2"], ["c1w", "c2w"], ["c1e", "c2e"], ["c2w", "c2", "c2e"], ["c2", "c3"],
			["c2w", "c3w"], ["c2e", "c3e"], ["c3w", "c3", "c3e"], ["c3", "c_s"], ["c3w", "c_sw"], ["c3e", "c_se"]]:
		s.chain(row)
	s.spawns.append_array([Vector3(0, 0.2, -190), Vector3(-60, 0.2, -230), Vector3(60, 0.2, -270), Vector3(-80, 0.2, -270)])
	s.spots.append_array([Vector3(-40, 0.8, -196), Vector3(40, 0.8, -224), Vector3(-14, 0.8, -264),
		Vector3(66, 0.8, -276), Vector3(-84, 0.8, -236), Vector3(10, 0.8, -176)])
	s.pickups.append_array([
		{"pos": Vector3(-36, 0.8, -186), "kind": "health"},
		{"pos": Vector3(52, 0.8, -234), "kind": "shotgun", "fixed": true},
		{"pos": Vector3(-70, 0.8, -266), "kind": "health"},
		{"pos": Vector3(12, 0.8, -296), "kind": "flak"}])
