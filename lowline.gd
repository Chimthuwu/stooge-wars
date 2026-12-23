extends RefCounted
# LOWLINE: a lived-in housing district under an expressway, 420 m by 360 m of play, at night.
# Original layout for the hover car, the hover bike and people on foot.
#
#   x west (-) to east (+), z north (-) to south (+). Street 0 m, walkway 7 m, roofs 14 m.
#
#   boulevard   a 16 m loop on x = +-158 and z = +-125, corners cut, enclosed by a perimeter wall
#   bus depot   a 12 m roofed cut across the middle (z -48) joining both sides of the boulevard,
#               with an office behind each of its two pedestrian doors
#   night market  (-52, 24): stalls round the edge, crates in the middle, and an 8 m alley north
#               of it that only a bike or a person is meant to take (it is not in the vehicle graph)
#   court       (54, 42): low cover round a caged court, an apartment on three sides and two
#               parallel foot alleys back to the market
#   radio roof  (77, -13) at 14 m: a walkway at 7 m with stairs at both ends, then two separate
#               routes up (the walkway's own stair, and a balcony stair on the east face)
#   motor pools (-122, 95) and (122, -95): walled yards, a car and two bikes each, with a service
#               lane to the boulevard and a separate foot exit toward the middle
#
# Everything here is plain boxes with box collision, laid out deterministically.

const Builder := preload("res://arena_builder.gd")
const Kit := preload("res://lowline_kit.gd")
const Works := preload("res://lowline_works.gd")
const Navigation := preload("res://arena_navigation.gd")
const Layout := preload("res://arena_site.gd")
const Art := preload("res://arena_art.gd")
const Civilians := preload("res://civilians.gd")
const Life := preload("res://vice_life.gd")
const LowlineTransit := preload("res://lowline_transit.gd")

const EDGE := Vector2(208.0, 178.0)
const VOID_Y := -16.0
const ROOF := 14.0
const WALK := 7.0

const ASPHALT := Color(0.13, 0.14, 0.16)
const CONCRETE := Color(0.20, 0.21, 0.23)
const PATCH := Color(0.27, 0.27, 0.28)
const BRICK := Color(0.26, 0.19, 0.17)
const DOOR := Color(0.18, 0.30, 0.30)
const STEELC := Color(0.16, 0.17, 0.19)
const AMBER := Color(1.0, 0.62, 0.22)
const CYAN := Color(0.30, 0.85, 1.0)
const MURAL := [Color(0.62, 0.20, 0.30), Color(0.20, 0.45, 0.55), Color(0.70, 0.52, 0.18), Color(0.34, 0.26, 0.55)]

# Each run of four blocks is painted as one street, so the district reads as a row of different
# buildings instead of one material cut four ways: soot brick, teal render, ochre, lime wash,
# violet pebbledash, dirty cream. All of them are night-dark; the sodium light does the work.
const BLOCK_PAINT := [
	Color(0.31, 0.20, 0.17), Color(0.22, 0.33, 0.32), Color(0.40, 0.30, 0.19),
	Color(0.42, 0.40, 0.35), Color(0.28, 0.26, 0.32), Color(0.37, 0.33, 0.26),
]

static func _block_paint(i: int) -> Color:
	return BLOCK_PAINT[int(i / 4.0) % BLOCK_PAINT.size()]

# Apartment block footprints: x0, x1, z0, z1, height.
const BLOCKS := [
	[66, 92, -28, -2, 14],        # radio block
	[-138, -100, -110, -70, 14], [-138, -100, -30, 10, 14], [-138, -100, 40, 70, 14],
	[-100, -84, 4, 46, 14],
	[-66, -56, -36, -2, 14], [-48, -38, -36, -2, 14],
	[-100, -60, 56, 88, 14], [-44, -10, 56, 88, 14],
	[38, 70, 56, 80, 14], [74, 100, 28, 60, 14], [4, 30, 40, 66, 14],
	[118, 138, -30, 0, 14], [104, 138, 20, 60, 14], [104, 138, 70, 105, 14],
	[-100, -60, -112, -76, 14], [-30, 30, -112, -76, 14], [50, 100, -112, -76, 14],
]

static var _mats := {}

static func grade() -> Dictionary:
	return {
		"sky_energy": 1.0, "ambient": Color(0.62, 0.62, 0.78), "fog": Color(0.2, 0.14, 0.18), "fog_density": 0.0018,
		"exposure": 1.2, "glow": 0.55, "light_a": Color(0.8, 0.78, 1.0), "light_energy": 1.5,
		"light_rotation": Vector3(-42.0, 40.0, 0.0),
		# Sodium windows against a cold moon: keep both, do not neutralise them.
		"identity": 0.58, "exposure_mul": 0.92, "key_mul": 0.88, "sky_mul": 0.6,
	}

static func sky() -> Texture2D:
	return Art.sky("lowline")

static func _m(color: Color, metallic: float = 0.1, rough: float = 0.85, glow: float = 0.0) -> StandardMaterial3D:
	var key := [color, metallic, rough, glow]
	if not _mats.has(key):
		_mats[key] = Builder.create_material(color, metallic, rough, color if glow > 0.0 else Color.BLACK, glow)
	return _mats[key]

class Site extends RefCounted:
	var root: Node3D
	var spawns: Array = []
	var pickups: Array = []
	var spots: Array = []
	var ramps: Array = []
	var stairs: Array = []
	var nav: Dictionary = {}
	var edges: Array = []
	var vnodes: Dictionary = {}
	var vedges: Array = []
	var vspawns: Array = []
	var n := 0

	func node(id: String, at: Vector3) -> void:
		nav[id] = at

	func chain(ids: Array) -> void:
		for i in ids.size() - 1:
			edges.append([ids[i], ids[i + 1]])

	func vnode(id: String, at: Vector3) -> void:
		vnodes[id] = at

	func vchain(ids: Array) -> void:
		for i in ids.size() - 1:
			vedges.append([ids[i], ids[i + 1]])

# ------------------------------------------------------------------ the build

static func build(root: Node3D) -> Dictionary:
	var site := Site.new()
	site.root = root
	_ground(site)
	_blocks(site)
	_architecture(site)
	_occupation(site)
	_fronts(site)
	_living(site)
	_home_residents(site)
	LowlineTransit.build(site, root.get_node("LowlineCivilians"))
	_depot(site)
	_market(site)
	_market_dress(site)
	_market_infill(site)
	_court(site)
	_court_dress(site)
	_radio(site)
	_radio_dress(site)
	for k in 2:
		_pool(site, k)
	_expressway(site)
	_expressway_dress(site)
	_neighbours(site)
	_graphs(site)
	Works.viaduct(site)
	Works.under_viaduct(site)
	Works.roof_links(site)
	Works.interiors(site, BLOCKS)
	Works.market_cover(site)
	Works.street_works(site, BLOCKS)
	Works.ambience(site)
	_loot(site)
	var kit := Kit.new(site.root)
	Works.ground_fronts(site, kit, BLOCKS)
	Works.infill(site, kit, BLOCKS)
	kit.commit()
	_lamps(site)
	_skyline(site)
	_water_tower(site)
	Art.dress(root, "lowline", Layout.road_segments(site.vnodes, site.vedges))
	_street_life(root)
	Layout.join_static(root, 120.0)
	var fence := Builder.Fence.new()
	fence.name = "Fence"
	fence.half = EDGE
	fence.top = 60.0
	root.add_child(fence)
	var spawn_list: Array = site.spawns
	return {
		"player_spawn": spawn_list[0], "bot_spawn": spawn_list[1], "spawn_points": spawn_list,
		"gravity": 15.0, "jump": 7.6, "air_jump": 7.6,
		"dodge_speed": 10.0, "dodge_time": 0.20, "dodge_cooldown": 0.8,
		"jump_pads": [],
		"ramps": site.ramps, "stairs": site.stairs,
		"pickups": site.pickups,
		"portal_spot": Vector3(0, 0.8, 20),
		"weapon_spots": site.spots,
		"nav_reach": 1.6, "nav_replan": 0.5,
		"nav_nodes": site.nav, "nav_edges": site.edges,
		"strict_nav_graph": true,
		"void_y": VOID_Y,
		"bot_speed": Navigation.BOT_SPEED, "bot_strafe_speed": Navigation.BOT_STRAFE_SPEED,
		"vehicle_spawns": site.vspawns,
		"vehicle_nodes": site.vnodes, "vehicle_edges": site.vedges,
		"vehicle_jumps": [],
		"vehicle_respawn": 20.0,
		"large": true,
		# Cars stop at the road: a bot goes the rest of the way on foot when the target is on another level.
		"road_only": true,
	}

static func _box(site: Site, x0: float, x1: float, z0: float, z1: float, y0: float, y1: float, mat: StandardMaterial3D) -> void:
	site.n += 1
	Builder.add_box(site.root, "Lowline%d" % site.n, Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5),
		Vector3(x1 - x0, y1 - y0, z1 - z0), mat)

static func _trim(site: Site, x0: float, x1: float, z0: float, z1: float, y0: float, y1: float, mat: StandardMaterial3D) -> void:
	site.n += 1
	Builder.add_detail(site.root, "LowlineTrim%d" % site.n, Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5),
		Vector3(x1 - x0, y1 - y0, z1 - z0), mat)

# Four walls and a roof round a room, with one door gap in the named side ("n","s","e","w").
static func _room(site: Site, x0: float, x1: float, z0: float, z1: float, h: float, side: String, c: float, w: float, mat: StandardMaterial3D) -> void:
	var t := 0.6
	var openings := func(s: String) -> Array:
		return [{"lo": c - w * 0.5, "hi": c + w * 0.5, "top": 3.2}] if s == side else []
	Builder.add_wall(site.root, "RoomN", "z", z0, z0 + t, x0, x1, 0.0, h, openings.call("n"), mat)
	Builder.add_wall(site.root, "RoomS", "z", z1 - t, z1, x0, x1, 0.0, h, openings.call("s"), mat)
	Builder.add_wall(site.root, "RoomW", "x", x0, x0 + t, z0, z1, 0.0, h, openings.call("w"), mat)
	Builder.add_wall(site.root, "RoomE", "x", x1 - t, x1, z0, z1, 0.0, h, openings.call("e"), mat)
	_box(site, x0, x1, z0, z1, h, h + 0.4, mat)

static func _ground(site: Site) -> void:
	# Leave an opening for the cellar stairs and floor.
	for slab in [[-210, -20, -180, 180], [20, 210, -180, 180], [-20, 20, -180, -106], [-20, 20, -80, 180]]:
		_box(site, slab[0], slab[1], slab[2], slab[3], -1, 0, _m(ASPHALT, 0.2, 0.55))
	for patch in [Vector4(-20, 70, 14, 9), Vector4(60, 100, 10, 7), Vector4(-90, -20, 12, 8), Vector4(20, 10, 9, 14)]:
		_trim(site, patch.x - patch.z, patch.x + patch.z, patch.y - patch.w, patch.y + patch.w, 0.0, 0.025, _m(PATCH, 0.4, 0.3))
	# Zebra crossings where the side streets meet the boulevard: worn bars over each lane, at the
	# two depot junctions (the cut runs east-west) and the two motor-pool junctions (loop road).
	var zebra := _m(Color(0.74, 0.73, 0.68), 0.0, 0.8)
	for c: Vector2 in [Vector2(158, -40), Vector2(-158, -40), Vector2(-158, 88), Vector2(158, -88)]:
		for k in 4:
			var cz := c.y - 1.7 + k * 1.15
			_trim(site, c.x - 6.4, c.x + 6.4, cz, cz + 0.5, 0.008, 0.032, zebra)
	for c: Vector2 in [Vector2(146, -48), Vector2(-146, -48)]:
		for k in 4:
			var cx := c.x - 1.7 + k * 1.15
			_trim(site, cx, cx + 0.5, c.y - 6.4, c.y + 6.4, 0.008, 0.032, zebra)
	# The perimeter wall, outside the boulevard.
	var wall := _m(CONCRETE)
	_box(site, -176, 176, -142, -138, 0, 12, wall)
	_box(site, -176, 176, 138, 142, 0, 12, wall)
	_box(site, -176, -172, -138, 138, 0, 12, wall)
	_box(site, 172, 176, -138, 138, 0, 12, wall)
	# Murals on the wall's inner face: one flat colour field each.
	for i in 8:
		var x := -140.0 + i * 40.0
		_trim(site, x, x + 22, -137.9, -137.8, 2.0, 7.0, _m(MURAL[i % 4], 0.0, 0.9))
		_trim(site, x, x + 22, 137.8, 137.9, 2.0, 7.0, _m(MURAL[(i + 2) % 4], 0.0, 0.9))

# Street-facing details keep the facade shader's upper windows exposed.
static func _street_life(root: Node3D) -> void:
	var iron := _m(STEELC, 0.52, 0.52)
	var enamel := _m(Color("698c87"), 0.36, 0.56)
	var bulb := _m(AMBER, 0, 0.45, 1.3)
	var tube := _m(CYAN, 0, 0.45, 1.2)
	var cream := _m(Color("d5bd8c"))
	for i in BLOCKS.size():
		var b: Array = BLOCKS[i]
		var width: float = b[1] - b[0]
		var f := Layout.Facade.new(root, Vector3((b[0] + b[1]) * 0.5, 0, b[3]))
		f.panel(0, 3.32, 0.12, width, 0.34, 0.36, enamel)
		f.panel(0, 13.6, 0.13, width, 0.5, 0.44, iron)
		for side in [-1, 1]:
			f.panel(side * (width * 0.5 - 0.6), 7, 0.08, 0.65, 14, 0.22, iron)
		# Projecting window bays, with mismatched shades and sill repairs.
		for bay in range(4, int(width) - 3, 8):
			var x := bay - width * 0.5
			var y := 5.2 if (bay + i) % 3 else 11.3
			f.panel(x, y, 0.12, 5, 2.9, 0.33, iron)
			f.panel(x, y, 0.31, 4.4, 2.15, 0.08, bulb if (bay + i) % 5 == 0 else enamel)
			f.panel(x, y, 0.4, 0.16, 2.3, 0.19, iron)
			f.panel(x, y - 1.25, 0.35, 5.4, 0.32, 0.79, cream)
	for side: int in [-1, 1]:
		var depot := Layout.Facade.new(root, Vector3(40 * side, 0, -48), side * PI / 2)
		depot.panel(0, 6.28, 0.1, 15, 0.6, 0.44, iron)
		depot.sign_text("LOWLINE   /   TRANSIT", Vector3(0, 6.3, 0.35), 0.63, CYAN)
		for x in range(4, 40, 8):
			depot.panel(0, 5.8, x - 40, 13, 0.32, 0.48, iron)
			depot.panel(0, 5.59, x - 40, 8, 0.14, 0.18, tube)
		# Slatted sunset and a painted row of rooftops on the boulevard.
		for j in 7:
			var wall := Layout.Facade.new(root, Vector3(172 * side, 0, -114 + j * 38), -side * PI / 2)
			wall.panel(0, 4, 0.05, 32, 7, 0.14, _m(MURAL[j % 4]))
			for row in range(-5, 6):
				wall.panel(-6, 4 + row * 0.52, 0.16, sqrt(36 - row * row), 0.42, 0.09, cream)
			for col in 14:
				var h := 1.1 + posmod(5 * col + j, 9) * 0.4
				wall.panel(-13 + col * 2, 0.5 + h * 0.5, 0.23, 1.96, h, 0.08, iron)
			wall.panel(0, 7.7, 0.25, 33, 0.38, 0.62, enamel)
			wall.panel(0, 7.47, 0.43, 9, 0.13, 0.18, tube)
		for i in 7:
			var stall := Layout.Facade.new(root, Vector3(-78 if side > 0 else -26, 0, 8 + i * 6), side * PI / 2)
			var paint := _m(MURAL[(i + side) % 4])
			stall.panel(0, 1.46, 0.035, 3.8, 1.8, 0.12, iron)
			stall.panel(0, 0.85, 0.16, 3.9, 0.16, 0.39, enamel)
			for j in 8:
				stall.panel(j * 0.44 - 1.54, 1.16, 0.15, 0.29, 0.42, 0.12, paint if j % 3 else cream)
				stall.panel(j * 0.62 - 2.17, 2.48, 2, 0.61, 0.51, 0.09, paint if j % 2 else cream)
			stall.panel(0, 2.26, 0.17, 3.65, 0.1, 0.22, bulb)
			stall.sign_text(["NOODLES", "REPAIRS", "TEA", "RADIO"][i % 4], Vector3(0, 1.84, 0.12), 0.46, AMBER)
	var court := Layout.Facade.new(root, Vector3(54, 0.06, 42))
	court.panel(0, 0, 0, 0.15, 0.018, 19, cream)
	for sign_x in [-1, 1]:
		court.panel(0, 0, sign_x * 9.6, 29, 0.018, 0.18, cream)
		court.panel(12 * sign_x, 3.62, 0, 0.14, 1.07, 2.1, cream)
		for z in [-3, 3]:
			court.panel(11 * sign_x, 0, z, 7, 0.018, 0.15, cream)

static func _blocks(site: Site) -> void:
	var i := 0
	for b in BLOCKS:
		var mat := _m(_block_paint(i).darkened(0.05 * float(i % 4)))
		if i == 16:
			# A public house in place of the solid block; its cellar is below the street.
			_room(site, b[0], b[1], b[2], b[3], 5.0, "s", 0.0, 5.0, mat)
			_box(site, b[0], b[1], b[2], b[3], 5.4, b[4], mat)
		elif i == 0:
			_box(site, b[0], b[1], b[2], b[3], 0, b[4], mat)
		else:
			_home(site, b, mat, i)
		# Lit windows are drawn by the facade surface (arena_art.gd); here only the sign.
		i += 1


# Ground-level homes open onto the south side of each block.
static func _home(site: Site, b: Array, wall: StandardMaterial3D, index: int) -> void:
	var x0: float = b[0]
	var x1: float = b[1]
	var z0: float = b[2]
	var z1: float = b[3]
	var cx := (x0 + x1) * 0.5
	_room(site, x0, x1, z0, z1, 4.4, "s", cx, 3.2, wall)
	# Upper storeys retain their silhouette; the inhabited room has its own ceiling.
	_box(site, x0, x1, z0, z1, 4.8, b[4], wall)
	var wood := _m(Color("654631"))
	var cloth := _m(MURAL[index % 4])
	_box(site, x0 + 1.2, x0 + 4.2, z0 + 1.2, z0 + 3.2, 0, 0.45, wood)
	_trim(site, x0 + 1.3, x0 + 4.1, z0 + 1.3, z0 + 3.1, 0.45, 0.7, cloth)
	_box(site, x1 - 3.2, x1 - 1.0, z0 + 1.0, z0 + 2.2, 0, 1.0, wood)
	_box(site, x1 - 3.5, x1 - 1.5, z0 + 4.0, z0 + 5.5, 0, 0.75, wood)
	_trim(site, x0 + 1, x0 + 4, z0 + 0.65, z0 + 0.8, 2.4, 2.55, _m(AMBER, 0, 0.5, 1.3))
	if index % 3 == 0:
		_box(site, x1 - 4.5, x1 - 1.2, z1 - 3.0, z1 - 1.0, 0, 0.9, wood)
		_trim(site, x1 - 4.2, x1 - 1.5, z1 - 3.1, z1 - 2.95, 1.2, 2.6, cloth)
	elif index % 3 == 1:
		_box(site, x0 + 1.0, x0 + 2.0, z1 - 5.0, z1 - 1.0, 0, 2.1, wood)
		for j in 3:
			_trim(site, x0 + 1.9, x0 + 2.05, z1 - 4.7, z1 - 1.3, 0.65 + j * 0.5, 0.75 + j * 0.5, cloth)
	else:
		_box(site, x1 - 4.0, x1 - 1.0, z1 - 3.0, z1 - 1.2, 0, 0.75, cloth)
		_box(site, x1 - 3.2, x1 - 1.8, z1 - 4.6, z1 - 3.5, 0, 0.6, wood)
	if index % 2 == 0:
		Builder.add_arena_fill(site.root, Vector3(cx, 3.6, z0 + 4), Color(1.0, 0.68, 0.38), 10.0)


# A neighbourhood canteen above a communal cellar, reached by a gentle flight.
static func _living(site: Site) -> void:
	var wall := _m(CONCRETE)
	var wood := _m(Color("654631"))
	var lamp := _m(AMBER, 0.0, 0.5, 1.5)
	# Restore the canteen floor around the cellar opening.
	# Stop the slab at the inner face of the transit door so the transit stair meets it flush.
	_box(site, -20, 19, -106, -80, -4.4, -4.0, wall)
	_box(site, -20, -8, -106, -80, -1, 0, wall)
	_box(site, 8, 20, -106, -80, -1, 0, wall)
	_box(site, -8, 8, -106, -104, -1, 0, wall)
	_box(site, -8, 8, -82, -80, -1, 0, wall)
	# Leave only the four-metre stair opening exposed in the dining-room floor.
	_box(site, -8, -2.2, -104, -82, -1, 0, wall)
	_box(site, 2.2, 8, -104, -82, -1, 0, wall)
	_stairs(site, "CellarStairs", Vector3(0, -4, -103), Vector3(0, 0, -83), 4.0)
	_box(site, -20, -19, -106, -80, -4, 0, wall)
	Builder.add_wall(site.root, "CellarTransitDoor", "x", 19, 20, -106, -80, -4, 0, [{"lo": -99.0, "hi": -95.0, "sill": -4.0, "top": -1.0}], wall)
	for z in [-105.5, -80.5]:
		_box(site, -20, 20, z - 0.5, z + 0.5, -4, 0, wall)
	# Counter and tables leave the entrance and stairs clear.
	_box(site, -26, -23, -100, -85, 0, 1.1, wood)
	for x in [12.0, 16.0]:
		for z in [-96.0, -89.0]:
			_box(site, x - 1, x + 1, z - 0.7, z + 0.7, 0, 0.8, wood)
	# A serving hatch and shelves give the long west wall a clear purpose.
	_trim(site, -29.85, -29.7, -101, -85, 0.9, 2.8, _m(Color("382b25")))
	for z in [-100.0, -96.0, -92.0, -88.0]:
		_trim(site, -29.65, -29.45, z, z + 2.8, 1.4, 1.53, wood)
		for i in 5:
			_trim(site, -29.43, -29.21, z + i * 0.48, z + i * 0.48 + 0.18, 1.53, 1.91, _m([Color("b98a47"), Color("738b69"), Color("9a6859")][i % 3]))
	for z in [-103.0, -84.0]:
		_trim(site, -27, -21, z, z + 0.12, 3.1, 3.8, _m(Color("d4a562"), 0.0, 0.7, 1.0))
	# Storage and shared work surfaces give the cellar a purpose.
	_box(site, 14, 18, -105, -103.5, -4, -2.7, wood)
	_box(site, -18, -15, -104, -102, -4, -3.0, wood)
	_box(site, -18, -14, -88, -86, -4, -3.2, wood)
	for z in [-100.0, -90.0]:
		_trim(site, -18, -17, z, z + 3, -0.15, -0.05, lamp)
	var crowd := Civilians.new()
	crowd.name = "LowlineCivilians"
	site.root.add_child(crowd)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8124
	crowd.add("work", Life._look(rng, false, false), Vector3(-27, 0, -93), -PI / 2)
	crowd.add("idle", Life._look(rng, true, false), Vector3(11, 0, -85), PI)
	crowd.add("walk", Life._look(rng, false, false), Vector3(12, -4, -102), 0, {"b": Vector3(12, -4, -85), "speed": 1.0})
	crowd.add("idle", Life._look(rng, true, false), Vector3(-12, -4, -99), 0)
	for z in [-96.0, -89.0]:
		_box(site, 13.4, 14.0, z - 0.3, z + 0.3, 0, 0.5, wood)
		crowd.sit(Life._look(rng, z < -90, false), Vector3(13.7, 0.5, z), -PI * 0.5, true, 0.5)
	var sign := Label3D.new()
	sign.text = "LOWLINE COMMONS  •  FOOD & TEA"
	sign.font_size = 48
	sign.pixel_size = 0.013
	sign.position = Vector3(0, 4.5, -75.9)
	site.root.add_child(sign)
	Builder.add_arena_fill(site.root, Vector3(-15, 3.8, -93), Color(1.0, 0.68, 0.38), 14.0)
	Builder.add_arena_fill(site.root, Vector3(0, -1.2, -97), Color(0.62, 0.70, 0.84), 12.0)
	site.node("canteen_door", Vector3(0, 0.2, -74))
	site.node("canteen_stair", Vector3(0, 0.2, -83))
	site.node("cellar_stair", Vector3(0, -3.8, -103))
	site.node("cellar", Vector3(12, -3.8, -100))
	site.chain(["off_n", "canteen_door", "canteen_stair", "cellar_stair", "cellar"])

static func _home_residents(site: Site) -> void:
	var crowd = site.root.get_node("LowlineCivilians")
	var rng := RandomNumberGenerator.new()
	rng.seed = 4721
	for i in BLOCKS.size():
		if i == 0 or i == 16:
			continue
		var b: Array = BLOCKS[i]
		crowd.add("idle", Life._look(rng, i % 2 == 0, false), Vector3(b[1] - 4.5, 0, b[2] + 4), 0)


static func _depot(site: Site) -> void:
	var mat := _m(CONCRETE)
	# Two long walls with a door each, a roof 6 m up, open at both ends to the boulevard.
	Builder.add_wall(site.root, "DepotN", "z", -55.5, -54.5, -40, 40, 0.0, 6.0, [{"lo": -30.0, "hi": -26.0, "top": 3.2}], mat)
	Builder.add_wall(site.root, "DepotS", "z", -41.5, -40.5, -40, 40, 0.0, 6.0, [{"lo": 28.0, "hi": 32.0, "top": 3.2}], mat)
	_box(site, -40, 40, -55.5, -40.5, 6.0, 6.6, mat)
	# Offices behind the doors.
	_room(site, -38, -22, -66, -55.5, 4.0, "s", -28.0, 4.0, mat)
	_room(site, 22, 38, -40.5, -30, 4.0, "n", 30.0, 4.0, mat)
	for x in [-30.0, -10.0, 10.0, 30.0]:
		_trim(site, x - 1.5, x + 1.5, -47.2, -46.8, 5.6, 5.8, _m(Color(0.75, 0.82, 0.9), 0.0, 0.4, 1.8))

static func _market(site: Site) -> void:
	var stall := _m(Color(0.30, 0.22, 0.18))
	var awn := _m(Color(0.55, 0.22, 0.30), 0.0, 0.9)
	# Stalls down the west and east edges and along the south, with a 5 m lane through the middle.
	for k in 7:
		var z := 6.0 + k * 6.0
		_box(site, -82, -79.5, z, z + 4, 0, 1.05, stall)
		_trim(site, -83, -76, z - 0.5, z + 4.5, 2.4, 2.7, awn)
		_box(site, -24.5, -22, z, z + 4, 0, 1.05, stall)
		_trim(site, -28, -21, z - 0.5, z + 4.5, 2.4, 2.7, awn)
		for j in 5:
			var produce := _m([Color("c66b43"), Color("82a15c"), Color("d5ad58")][(j + k) % 3])
			_trim(site, -81.5, -80.5, z + 0.3 + j * 0.7, z + 0.8 + j * 0.7, 1.05, 1.35, produce)
			_trim(site, -23.5, -22.5, z + 0.3 + j * 0.7, z + 0.8 + j * 0.7, 1.05, 1.35, produce)
	# Crates in the middle, offset so the lane bends: a chicane for a bike.
	_box(site, -62, -57, 14, 18, 0, 1.4, stall)
	_box(site, -47, -42, 22, 26, 0, 1.4, stall)
	_box(site, -62, -57, 30, 34, 0, 1.4, stall)
	_box(site, -47, -42, 38, 42, 0, 1.4, stall)
	_box(site, -60, -56, 4, 6, 0, 2.0, stall)

static func _court(site: Site) -> void:
	var cover := _m(Color(0.26, 0.28, 0.30))
	# Low cover round the court with four 6 m entrances, and the court's own floor.
	_trim(site, 38, 70, 31, 53, 0.0, 0.04, _m(Color(0.20, 0.34, 0.30), 0.3, 0.5))
	for e in [[38, 70, 31, 32], [38, 70, 52, 53]]:
		_box(site, e[0], e[0] + 12, e[2], e[3], 0, 1.3, cover)
		_box(site, e[1] - 12, e[1], e[2], e[3], 0, 1.3, cover)
	_box(site, 38, 39, 31, 40, 0, 1.3, cover)
	_box(site, 38, 39, 44, 53, 0, 1.3, cover)
	_box(site, 69, 70, 31, 40, 0, 1.3, cover)
	_box(site, 69, 70, 44, 53, 0, 1.3, cover)
	# Hoops, standing as posts.
	for x in [42.0, 66.0]:
		_trim(site, x - 0.15, x + 0.15, 41.85, 42.15, 0, 3.4, _m(STEELC, 0.6, 0.4))
		_trim(site, x - 0.9, x + 0.9, 41.9, 42.1, 3.3, 3.5, _m(Color(0.9, 0.9, 0.9)))

static func _stairs(site: Site, label: String, bottom: Vector3, top: Vector3, width: float) -> void:
	Builder.add_stairs(site.root, label, bottom, top, width, _m(CONCRETE.lightened(0.1)))
	site.stairs.append({"entry": bottom, "landing": top})

static func _radio(site: Site) -> void:
	var deck := _m(CONCRETE.lightened(0.08))
	# The walkway at 7 m on three posts, with its pad beside the radio block.
	_box(site, 14, 56, -14, -10, WALK - 0.4, WALK, deck)
	_box(site, 56, 66, -20, -3, WALK - 0.4, WALK, deck)
	for x in [24.0, 40.0, 60.0]:
		_box(site, x - 0.4, x + 0.4, -12.4, -11.6, 0, WALK - 0.4, _m(STEELC, 0.5, 0.5))
	_box(site, 56, 57, -20, -19, 0, WALK - 0.4, _m(STEELC, 0.5, 0.5))
	_box(site, 65, 66, -4, -3, 0, WALK - 0.4, _m(STEELC, 0.5, 0.5))
	# West end down to the street, and the pad's own stair down, south.
	_stairs(site, "WalkwayWestStairs", Vector3(-2, 0, -12), Vector3(14, WALK, -12), 3.0)
	_stairs(site, "PadSouthStairs", Vector3(58, 0, 13), Vector3(58, WALK, -3), 3.0)
	# Route 1 to the roof: up from the pad, onto a landing at 14 m flush with the roof's edge.
	_box(site, 56, 66, -34, -20.5, ROOF - 0.5, ROOF, deck)
	_box(site, 56, 57, -34, -33, 0, ROOF - 0.5, _m(STEELC, 0.5, 0.5))
	_stairs(site, "RoofStairsA", Vector3(62, WALK, -4.5), Vector3(62, ROOF, -20.5), 3.0)
	# Route 2: a balcony on the east face, reached from the street, then its own stair.
	_box(site, 92, 98, -22, -3, WALK - 0.4, WALK, deck)
	_box(site, 97, 98, -22, -21, 0, WALK - 0.4, _m(STEELC, 0.5, 0.5))
	_box(site, 97, 98, -4, -3, 0, WALK - 0.4, _m(STEELC, 0.5, 0.5))
	_stairs(site, "BalconyStairs", Vector3(114, 0, -10), Vector3(98, WALK, -10), 3.0)
	_box(site, 92, 98, -34, -20.5, ROOF - 0.5, ROOF, deck)
	_box(site, 97, 98, -34, -33, 0, ROOF - 0.5, _m(STEELC, 0.5, 0.5))
	_stairs(site, "RoofStairsB", Vector3(95, WALK, -4.5), Vector3(95, ROOF, -20.5), 3.0)
	# Parapet with gaps for the stair landings, and the mast.
	var para := _m(CONCRETE)
	_box(site, 66, 92, -28, -27.4, ROOF, ROOF + 1.1, para)
	_box(site, 66, 92, -2.6, -2, ROOF, ROOF + 1.1, para)
	_box(site, 91.4, 92, -27.4, -2.6, ROOF, ROOF + 1.1, para)
	_box(site, 66, 66.6, -27.4, -2.6, ROOF, ROOF + 1.1, para)
	_box(site, 78, 80, -16, -14, ROOF, ROOF + 1.5, para)
	_trim(site, 78.6, 79.4, -15.4, -14.6, ROOF + 1.5, ROOF + 14.0, _m(STEELC, 0.7, 0.4))
	_trim(site, 78.3, 79.7, -15.7, -14.3, ROOF + 13.0, ROOF + 14.2, _m(Color(1, 0.1, 0.1), 0.0, 0.4, 3.0))

static func _pool(site: Site, k: int) -> void:
	var s := -1.0 if k == 0 else 1.0
	var cz := 95.0 if k == 0 else -95.0
	var cx := 122.0 * s
	var mat := _m(STEELC.lightened(0.05), 0.6, 0.35)
	# Yard walls on the north and south, a pedestrian exit through the inner end, and a roofed bay.
	_box(site, minf(cx - 28.0, cx + 28.0), maxf(cx - 28.0, cx + 28.0), cz - 12.5, cz - 11.5, 0, 5, mat)
	_box(site, minf(cx - 28.0, cx + 28.0), maxf(cx - 28.0, cx + 28.0), cz + 11.5, cz + 12.5, 0, 5, mat)
	var inner := cx - 16.0 * s
	var gate_c := 8.0 if k == 0 else -8.0
	Builder.add_wall(site.root, "PoolGate", "x", inner - 0.5, inner + 0.5, cz - 12.0, cz + 12.0, 0.0, 5.0, [{"lo": cz + gate_c - 2.0, "hi": cz + gate_c + 2.0, "top": 3.2}], mat)
	var yaw := PI * 0.5 if k == 0 else -PI * 0.5   # facing the boulevard: forward is -z at yaw 0
	var out := -1.0 if k == 0 else 1.0     # toward the boulevard
	site.vspawns.append({"kind": "car", "pos": Vector3(cx + out * 4.0, 0.0, cz), "yaw": yaw})
	site.vspawns.append({"kind": "bike", "pos": Vector3(cx + out * 4.0, 0.0, cz - 7.0), "yaw": yaw})
	site.vspawns.append({"kind": "bike", "pos": Vector3(cx + out * 4.0, 0.0, cz + 7.0), "yaw": yaw})
	# Four infantry spawns in the yard's corners, off the lane.
	for p in [Vector2(8, -9), Vector2(8, 9), Vector2(18, -9), Vector2(18, 9)]:
		site.spawns.append(Vector3(cx + out * p.x, 0.2, cz + p.y))
	_trim(site, cx - 4, cx + 4, cz - 0.1, cz + 0.1, 0.0, 0.03, _m(CYAN, 0.0, 0.5, 1.2))

static func _expressway(site: Site) -> void:
	# A landmark, not a road: a deck over the district's north edge on posts outside every lane.
	var deck := _m(CONCRETE.darkened(0.2))
	_trim(site, -210, 210, -160, -142, 22.0, 24.6, deck)
	for x in range(-180, 181, 60):
		_box(site, x - 1.5, x + 1.5, -157.5, -154.5, 0, 22.0, deck)
	_trim(site, -210, 210, -160, -159.6, 24.6, 25.6, _m(STEELC, 0.5, 0.5))

static func _lamps(site: Site) -> void:
	for p in [Vector3(-52, 5, 24), Vector3(54, 6, 42), Vector3(0, 5.2, -48), Vector3(77, 16, -13), Vector3(-158, 7, 0), Vector3(158, 7, 0),
			Vector3(0, 7, -125), Vector3(0, 7, 125), Vector3(-122, 6, 95), Vector3(122, 6, -95), Vector3(20, 6, -12)]:
		Builder.add_arena_fill(site.root, p, Color(1.0, 0.7, 0.4) if p.y < 9.0 else CYAN, 26.0)

# Residential architecture layers: floor bands, corner piers, balconies with washing and AC boxes,
# ground-floor shopfronts, drainpipes, and rooftop water tanks and stair bulkheads. Everything here
# is non-colliding trim over the existing blocks, so every route, room and stair is unchanged.
static func _architecture(site: Site) -> void:
	var iron := _m(STEELC, 0.52, 0.52)
	var conc := _m(CONCRETE)
	var brick := _m(BRICK.lerp(Color("6a4a3e"), 0.4))
	var band := _m(Color("8a8377"))
	var old := _m(Color("5a5550"))
	var cream := _m(Color("d5bd8c"))
	var wood := _m(Color("654631"))
	var glass := _m(Color("1a2328"), 0.3, 0.2)
	var bulb := _m(AMBER, 0.0, 0.45, 1.35)
	var cloths := [_m(MURAL[0]), _m(MURAL[1]), _m(MURAL[2]), _m(MURAL[3]), _m(Color("b7ada0"))]
	var shops := ["LAUNDRY", "NOODLES", "REPAIR", "TEA", "GROCERY", "HARDWARE", "GAMES", "TAILOR"]
	for i in BLOCKS.size():
		var b: Array = BLOCKS[i]
		var x0: float = b[0]
		var x1: float = b[1]
		var z0: float = b[2]
		var z1: float = b[3]
		var cx := (x0 + x1) * 0.5
		var w := x1 - x0
		var d := z1 - z0
		var family := i % 4
		var wall: StandardMaterial3D = _m(_block_paint(i))
		var trim_mat: StandardMaterial3D = brick if family == 1 else (old if family == 3 else conc)
		# Storey bands and a heavy cornice ring the whole block at the real 14 m height.
		for raw_y: float in [4.55, 8.25, 13.35]:
			var y: float = 5.45 if i == 16 and raw_y < 5.0 else raw_y
			var th: float = 0.7 if y > 13.0 else 0.34
			_trim(site, x0 - 0.24, x1 + 0.24, z0 - 0.24, z0 + 0.06, y, y + th, trim_mat)
			_trim(site, x0 - 0.24, x1 + 0.24, z1 - 0.06, z1 + 0.24, y, y + th, trim_mat)
			_trim(site, x0 - 0.24, x0 + 0.06, z0, z1, y, y + th, trim_mat)
			_trim(site, x1 - 0.06, x1 + 0.24, z0, z1, y, y + th, trim_mat)
		# Corner piers and intermediate pilasters.
		for px: float in [x0 + 0.35, x1 - 0.35]:
			for pz: float in [z0 + 0.35, z1 - 0.35]:
				_trim(site, px - 0.4, px + 0.4, pz - 0.4, pz + 0.4, 0.4, 13.4, trim_mat)
		var step_x := 8.0 if w > 24.0 else 6.5
		var pxpos := x0 + step_x
		while pxpos < x1 - 3.0:
			for pz: float in [z0 - 0.08, z1 - 0.14]:
				_trim(site, pxpos - 0.28, pxpos + 0.28, pz, pz + 0.22, 0.6, 13.3, trim_mat)
			pxpos += step_x
		# Drainpipes down the corners.
		for px: float in [x0 + 1.1, x1 - 1.1]:
			_trim(site, px - 0.1, px + 0.1, z1, z1 + 0.16, 0.0, 13.45, iron)
			_trim(site, px - 0.16, px + 0.16, z1 + 0.02, z1 + 0.18, 4.5, 4.72, iron)
			_trim(site, px - 0.16, px + 0.16, z1 + 0.02, z1 + 0.18, 8.2, 8.42, iron)
		# South-face balconies: slabs, railings, washing and AC boxes.
		var bays := int((w - 6.0) / 5.5)
		if bays < 1:
			bays = 1
		for level: float in ([6.6, 10.1] if family != 3 else [6.6]):
			for k in bays:
				var bx: float = x0 + 3.4 + (w - 6.8) * (float(k) + 0.5) / float(bays)
				if absf(bx - cx) < 2.6:
					continue
				_trim(site, bx - 1.6, bx + 1.6, z1, z1 + 0.95, level, level + 0.16, conc)
				_trim(site, bx - 1.6, bx + 1.6, z1 + 0.88, z1 + 0.96, level + 0.98, level + 1.1, iron)
				_trim(site, bx - 1.6, bx + 1.6, z1 + 0.88, z1 + 0.96, level + 0.42, level + 0.5, iron)
				for sx: float in [-1.0, 1.0]:
					_trim(site, bx + sx * 1.56 - 0.06, bx + sx * 1.56 + 0.06, z1, z1 + 0.96, level + 0.98, level + 1.1, iron)
				for j in 6:
					var rx: float = bx - 1.35 + j * 0.54
					_trim(site, rx - 0.035, rx + 0.035, z1 + 0.9, z1 + 0.95, level + 0.16, level + 1.0, iron)
				if (k + i) % 3 == 0:
					var cloth: StandardMaterial3D = cloths[(k + i + int(level)) % cloths.size()]
					_trim(site, bx - 0.7, bx + 0.55, z1 + 0.8, z1 + 0.84, level + 0.35, level + 1.02, cloth)
				elif (k + i) % 3 == 1:
					_trim(site, bx + 0.1, bx + 0.9, z1 + 0.04, z1 + 0.5, level - 0.58, level - 0.12, glass)
					for g in 4:
						_trim(site, bx + 0.16, bx + 0.84, z1 + 0.5, z1 + 0.53, level - 0.5 + g * 0.09, level - 0.45 + g * 0.09, iron)
		# Side-face balconies on the outer face of each block (radio block keeps its balcony clear).
		if i != 0:
			var sx: float = 1.0 if i % 2 == 0 else -1.0
			var xf: float = x1 if sx > 0.0 else x0
			var s_bays := int((d - 6.0) / 5.8)
			if s_bays < 1:
				s_bays = 1
			for level: float in ([6.6, 10.1] if family != 3 else [10.1]):
				for k in s_bays:
					var bz: float = z0 + 3.4 + (d - 6.8) * (float(k) + 0.5) / float(s_bays)
					var o0: float = xf
					var o1: float = xf + sx * 0.95
					_trim(site, minf(o0, o1), maxf(o0, o1), bz - 1.6, bz + 1.6, level, level + 0.16, conc)
					var r0: float = xf + sx * 0.88
					var r1: float = xf + sx * 0.96
					_trim(site, minf(r0, r1), maxf(r0, r1), bz - 1.6, bz + 1.6, level + 0.98, level + 1.1, iron)
					_trim(site, minf(r0, r1), maxf(r0, r1), bz - 1.6, bz + 1.6, level + 0.42, level + 0.5, iron)
					for j in 6:
						var rz: float = bz - 1.35 + j * 0.54
						_trim(site, minf(r0, r1), maxf(r0, r1), rz - 0.035, rz + 0.035, level + 0.16, level + 1.0, iron)
					if (k + i) % 4 == 0:
						var cloth2: StandardMaterial3D = cloths[(k + i) % cloths.size()]
						_trim(site, minf(xf + sx * 0.78, xf + sx * 0.82), maxf(xf + sx * 0.78, xf + sx * 0.82), bz - 0.6, bz + 0.5, level + 0.35, level + 1.02, cloth2)
		# Ground-floor shopfronts either side of the entrance on the south face.
		var door_half: float = 4.2 if i == 16 else 2.6
		var spans: Array = [[x0 + 0.8, cx - door_half], [cx + door_half, x1 - 0.8]]
		for sp in spans:
			var a: float = sp[0]
			var bb: float = sp[1]
			if bb - a < 1.8:
				continue
			_trim(site, a, bb, z1, z1 + 0.16, 0.0, 0.5, conc)
			var units := maxi(1, int((bb - a) / 3.4))
			for u in units:
				var ux0: float = a + (bb - a) * float(u) / float(units) + 0.18
				var ux1: float = a + (bb - a) * float(u + 1) / float(units) - 0.18
				if ux1 - ux0 < 1.2:
					continue
				var um := (ux0 + ux1) * 0.5
				_trim(site, ux0, ux1, z1 + 0.14, z1 + 0.22, 0.5, 2.95, glass if (u + i) % 3 == 0 else iron)
				for slat in 6:
					_trim(site, ux0, ux1, z1 + 0.22, z1 + 0.27, 0.62 + slat * 0.38, 0.68 + slat * 0.38, iron if (u + i) % 3 != 0 else conc)
				var awn: StandardMaterial3D = cloths[(i + u) % 4]
				_trim(site, ux0 - 0.2, ux1 + 0.2, z1 + 0.16, z1 + 1.05, 3.05, 3.16, awn)
				_trim(site, ux0 - 0.12, ux1 + 0.12, z1 + 0.1, z1 + 0.2, 3.16, 3.62, wall)
				var label := Label3D.new()
				label.text = shops[(i + u) % shops.size()]
				label.font_size = 40
				label.pixel_size = 0.0085
				label.modulate = AMBER
				label.outline_size = 0
				label.double_sided = false
				label.position = Vector3(um, 3.39, z1 + 0.2)
				label.visibility_range_end = 90.0
				site.root.add_child(label)
			# One warm lamp over each shopfront run.
			_trim(site, (a + bb) * 0.5 - 0.35, (a + bb) * 0.5 + 0.35, z1 + 0.24, z1 + 0.34, 3.02, 3.12, bulb)
		# Rooftop water tanks, stair bulkheads and aerials (the radio block keeps its roof route clear).
		if i != 0:
			var tx: float = x0 + 4.2
			var tz: float = z0 + 4.2
			for lx: float in [-1.0, 1.0]:
				for lz: float in [-1.0, 1.0]:
					_trim(site, tx + lx - 0.12, tx + lx + 0.12, tz + lz - 0.12, tz + lz + 0.12, 14.0, 15.5, iron)
			Builder.add_detail_cylinder(site.root, "WaterTank", Vector3(tx, 16.7, tz), 1.45, 1.45, 2.4, _m(Color("7b7468"), 0.35, 0.65))
			Builder.add_detail_cylinder(site.root, "WaterTankLid", Vector3(tx, 18.0, tz), 0.3, 1.5, 0.35, iron)
			var bx: float = x1 - 4.0
			_trim(site, bx - 1.6, bx + 1.6, z1 - 4.2, z1 - 1.8, 14.0, 16.3, wall)
			_trim(site, bx - 1.8, bx + 1.8, z1 - 4.4, z1 - 1.6, 16.3, 16.6, conc)
			_trim(site, bx - 0.55, bx + 0.55, z1 - 1.92, z1 - 1.82, 14.0, 16.0, glass)
			_trim(site, bx - 0.3, bx + 0.3, z1 - 4.26, z1 - 4.16, 15.85, 16.05, bulb)
			if family % 2 == 0:
				_trim(site, cx - 0.07, cx + 0.07, z0 + 2.0, z0 + 2.14, 14.0, 17.4, iron)
				_trim(site, cx - 0.8, cx + 0.8, z0 + 2.02, z0 + 2.12, 16.8, 16.88, iron)
				_trim(site, cx - 0.55, cx + 0.55, z0 + 2.02, z0 + 2.12, 17.2, 17.28, iron)

# Fire escapes down the side faces and washing strung across the narrow gaps. Visual only, so none
# of it can trap or launch anyone.
static func _occupation(site: Site) -> void:
	var iron := _m(STEELC, 0.52, 0.52)
	var conc := _m(CONCRETE)
	var rust := _m(Color("6b4a32"), 0.3, 0.8)
	var cloths := [_m(MURAL[0]), _m(MURAL[1]), _m(MURAL[2]), _m(MURAL[3]), _m(Color("c9c2b3")), _m(Color("8fa3a0"))]
	for i in range(1, BLOCKS.size()):
		var b: Array = BLOCKS[i]
		var x0: float = b[0]
		var x1: float = b[1]
		var z0: float = b[2]
		var z1: float = b[3]
		var cx := (x0 + x1) * 0.5
		var w := x1 - x0
		var d := z1 - z0
		var wall: StandardMaterial3D = _m(_block_paint(i))
		# Fire escape down the east or west face, at the corner, clear of the balconies.
		if i % 2 == 0 or i != 0:
			var sx: float = 1.0 if i % 2 == 0 else -1.0
			var xf: float = x1 if sx > 0.0 else x0
			var fz0 := z0 + 0.5
			var fz1 := z0 + 1.7
			var out := xf + sx * 1.1
			var near := minf(xf, out)
			var far := maxf(xf, out)
			for L: float in [4.2, 7.8, 11.4]:
				_trim(site, near, far, fz0, fz1, L, L + 0.12, iron)
				for t in 7:
					var ty: float = L + 0.47 * float(t + 1)
					var tx: float = xf + sx * (1.0 - 0.12 * float(t))
					_trim(site, minf(xf, tx), maxf(xf, tx), fz0, fz1, ty, ty + 0.07, iron)
				_trim(site, out - 0.04, out + 0.04, fz0, fz0 + 0.06, L, L + 1.0, iron)
				_trim(site, out - 0.04, out + 0.04, fz1 - 0.06, fz1, L, L + 1.0, iron)
			# The bottom flight ends above the street on a dropped ladder.
			_trim(site, out - 0.03, out + 0.03, fz0 + 0.3, fz0 + 0.36, 1.2, 4.2, rust)
			_trim(site, out - 0.03, out + 0.03, fz1 - 0.36, fz1 - 0.3, 1.2, 4.2, rust)
			for rung in 8:
				var ry: float = 1.3 + 0.36 * float(rung)
				_trim(site, out - 0.03, out + 0.03, fz0 + 0.3, fz1 - 0.3, ry, ry + 0.03, rust)
	# Washing strung across the narrow gaps between blocks: a line at eight metres, cloths pegged to it.
	var lines := [
		[-56.0, -48.0, -20.0],
		[30.0, 38.0, 60.0],
		[100.0, 104.0, 44.0],
		[-60.0, -44.0, 72.0],
		[30.0, 50.0, -94.0],
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7741
	for line: Array in lines:
		var xa: float = line[0]
		var xb: float = line[1]
		var z: float = line[2]
		_trim(site, xa, xb, z - 0.03, z + 0.03, 8.0, 8.05, _m(STEELC, 0.5, 0.5))
		var pegs := maxi(2, int((xb - xa) / 3.0))
		for k in pegs:
			var px := xa + (xb - xa) * (float(k) + 0.5) / float(pegs)
			if rng.randf() < 0.25:
				continue
			var cloth: StandardMaterial3D = cloths[rng.randi() % cloths.size()]
			var drop := rng.randf_range(0.55, 0.85)
			_trim(site, px - 0.32, px + 0.32, z - 0.012, z + 0.012, 8.0 - drop, 8.0, cloth)

# Window, brick and door fronts on every block, rooms stacked and jutting where people have added
# them, and whole buildings beyond the wall in place of blank towers.
static func _fronts(site: Site) -> void:
	var kit := Kit.new(site.root)
	for i in BLOCKS.size():
		var b: Array = BLOCKS[i]
		var style := (i * 2 + i / 5) % Kit.STYLES.size()
		# The radio block keeps its east balcony route and roof clear.
		kit.shell(b[0], b[1], b[2], b[3], 4.8 if i != 16 else 5.5, 3, style, "e" if i == 0 else "")
		if i != 0 and i != 1:
			kit.accretions(b, style, i != 16)
	var names := ["Building_Small_1", "Building_Medium_2_001", "Building_Large_2"]
	var n := 0
	for k in 9:
		kit.put(names[n % 3], Transform3D(Basis(Vector3.UP, PI), Vector3(-152 + k * 38, 0, 162)), -1, 1)
		kit.put(names[(n + 1) % 3], Transform3D(Basis.IDENTITY, Vector3(-150 + k * 38, 0, -178)), -1, 2)
		n += 1
	for k in 6:
		kit.put(names[n % 3], Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(192, 0, -100 + k * 40)), -1, 3)
		kit.put(names[(n + 1) % 3], Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-192, 0, -100 + k * 40)), -1, 1)
		n += 1
	kit.commit()

# A few more neighbours in the market, the court and on the footpaths, away from the lanes.
static func _neighbours(site: Site) -> void:
	var crowd = site.root.get_node_or_null("LowlineCivilians")
	if crowd == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 6021
	for entry in [[Vector3(-68.0, 0, 19.0), 0.2], [Vector3(-38.0, 0, 28.5), 2.8], [Vector3(46.0, 0, 36.0), -0.6], [Vector3(64.5, 0, 46.5), 2.4],
			[Vector3(-146.0, 0, 62.0), PI], [Vector3(146.0, 0, -76.0), 0.4], [Vector3(-10.0, 0, 32.0), 0.0], [Vector3(84.0, 0, 10.0), -1.2]]:
		crowd.add("idle", Life._look(rng, rng.randf() < 0.5, false), entry[0], entry[1])

# The district ends at its wall; the city does not. A ring of dark towers stands beyond the
# perimeter, close enough to read through the night haze, so every overview and every rooftop
# has a skyline behind the roofs instead of empty sky. Nothing out there is reachable.
static func _skyline(site: Site) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8817
	var tints := [Color(0.10, 0.12, 0.15), Color(0.13, 0.14, 0.17), Color(0.09, 0.11, 0.13), Color(0.15, 0.14, 0.16)]
	var neon := [_m(Color(0.30, 0.85, 1.0), 0.0, 0.4, 1.5), _m(Color(1.0, 0.45, 0.70), 0.0, 0.4, 1.4), _m(AMBER, 0.0, 0.45, 1.5)]
	var place: Array = []
	for side: float in [-1.0, 1.0]:
		# North and south rows, behind the wall.
		for i in 11:
			place.append(Vector2(-240.0 + i * 48.0 + rng.randf_range(-9.0, 9.0), side * rng.randf_range(196.0, 244.0)))
		# East and west rows, closing the ends.
		for i in 9:
			place.append(Vector2(side * rng.randf_range(216.0, 264.0), -170.0 + i * 42.0 + rng.randf_range(-8.0, 8.0)))
	for p: Vector2 in place:
		var w := rng.randf_range(16.0, 34.0)
		var d := rng.randf_range(16.0, 34.0)
		var h := rng.randf_range(26.0, 66.0)
		var tint: Color = tints[rng.randi() % tints.size()]
		_box(site, p.x - w * 0.5, p.x + w * 0.5, p.y - d * 0.5, p.y + d * 0.5, -14.0, h, _m(tint))
		# A lit crown or a mast on some, so the top line is not one flat height.
		var r := rng.randf()
		if r < 0.30:
			_trim(site, p.x - w * 0.3, p.x + w * 0.3, p.y - d * 0.3, p.y + d * 0.3, h, h + rng.randf_range(2.0, 6.0), _m(tint.lightened(0.12)))
		elif r < 0.5:
			_trim(site, p.x - 0.3, p.x + 0.3, p.y - 0.3, p.y + 0.3, h, h + rng.randf_range(6.0, 14.0), _m(Color(0.2, 0.22, 0.24), 0.5, 0.5))
		# A neon spine on the inner face of a few, facing the district.
		if rng.randf() < 0.16:
			var glow: StandardMaterial3D = neon[rng.randi() % neon.size()]
			var face_y := p.y - d * 0.5 - 0.15 if p.y > 0.0 else p.y + d * 0.5 + 0.15
			var strip_h := h * rng.randf_range(0.4, 0.7)
			_trim(site, p.x - 1.2, p.x + 1.2, face_y, face_y + 0.1, h * 0.3, h * 0.3 + strip_h, glow)

# A staved water tower on the roof of the north-west block: the one silhouette in Lowline that
# is not a rectangle, visible from every overview and from the boulevard.
static func _water_tower(site: Site) -> void:
	var steel := _m(Color(0.17, 0.19, 0.20), 0.3, 0.7)
	var dark := _m(Color(0.12, 0.13, 0.14), 0.35, 0.65)
	var lamp := _m(Color(1.0, 0.25, 0.2), 0.0, 0.4, 1.6)
	var lx := [-121.4, -116.6]
	var lz := [-92.4, -87.6]
	for sx: float in lx:
		for sz: float in lz:
			_box(site, sx - 0.28, sx + 0.28, sz - 0.28, sz + 0.28, 14.0, 20.0, dark)
	# Cross bracing between the legs on all four sides.
	for sz: float in lz:
		_trim(site, -121.4, -116.6, sz - 0.15, sz + 0.15, 16.6, 17.1, dark)
	for sx: float in lx:
		_trim(site, sx - 0.15, sx + 0.15, -92.4, -87.6, 16.6, 17.1, dark)
	# The tank, its conical-ish cap stepped in twice, and its staving bands.
	_box(site, -125.5, -112.5, -96.5, -83.5, 20.0, 25.4, steel)
	_box(site, -124.3, -113.7, -95.3, -84.7, 25.4, 26.4, dark)
	_box(site, -121.0, -117.0, -92.0, -88.0, 26.4, 27.2, steel)
	for y: float in [21.2, 23.0, 24.6]:
		_trim(site, -125.7, -112.3, -96.7, -83.3, y, y + 0.3, dark)
	# Ladder up the south-east leg to the tank floor.
	_trim(site, -117.0, -116.8, -87.75, -87.45, 14.2, 20.4, dark)
	_trim(site, -116.4, -116.2, -87.75, -87.45, 14.2, 20.4, dark)
	for rung in 10:
		_trim(site, -117.0, -116.2, -87.75, -87.45, 14.7 + rung * 0.6, 14.9 + rung * 0.6, dark)
	# Aviation lamp on the cap.
	_trim(site, -119.3, -118.7, -89.3, -88.7, 27.2, 28.0, lamp)

static var _mesh_mat: StandardMaterial3D

static func _chainlink() -> StandardMaterial3D:
	if _mesh_mat == null:
		var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32:
				var line := (x + y) % 8 < 2 or (x - y + 32) % 8 < 2
				img.set_pixel(x, y, Color(0.62, 0.67, 0.70, 0.92) if line else Color(0.1, 0.12, 0.13, 0.0))
		img.generate_mipmaps()
		var tex := ImageTexture.create_from_image(img)
		_mesh_mat = StandardMaterial3D.new()
		_mesh_mat.albedo_color = Color(0.8, 0.84, 0.86)
		_mesh_mat.albedo_texture = tex
		_mesh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_mesh_mat.alpha_scissor_threshold = 0.45
		_mesh_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mesh_mat.roughness = 0.45
		_mesh_mat.metallic = 0.5
		_mesh_mat.uv1_scale = Vector3(42.0, 42.0, 42.0)
	return _mesh_mat

# Brings the market inside the surrounding architecture: a three-storey shop row closes the east side,
# the west block gets a shop arcade over the stalls, and steel trusses carry cloth and lanterns.
static func _market_dress(site: Site) -> void:
	var iron := _m(STEELC, 0.52, 0.52)
	var conc := _m(CONCRETE)
	var dark := _m(Color("141517"), 0.3, 0.65)
	var wood := _m(Color("654631"))
	var cream := _m(Color("d5bd8c"))
	var enamel := _m(Color("698c87"), 0.36, 0.56)
	var wall := _m(BRICK.lerp(CONCRETE, 0.35))
	var glass := _m(Color("1a2328"), 0.3, 0.2)
	var bulb := _m(AMBER, 0.0, 0.45, 1.4)
	var tube := _m(CYAN, 0.0, 0.45, 1.15)
	var cloths := [_m(MURAL[0]), _m(MURAL[1]), _m(MURAL[2]), _m(MURAL[3]), _m(Color("c9b89c"))]
	var shops := ["SEAFOOD", "NOODLES", "TEA HOUSE", "TEXTILES", "REPAIR", "SPICES", "DUMPLINGS", "FRUIT"]
	# Three-storey infill row closing the east side, with a 7 m pedestrian gap left open at z 8..18.
	_box(site, -22.0, -16.5, 18.0, 46.0, 0.0, 9.5, wall)
	_trim(site, -22.2, -16.3, 17.8, 46.2, 9.5, 10.1, conc)
	_trim(site, -16.7, -16.3, 18.0, 46.0, 0.0, 8.9, conc)
	# West arcade: a deep canopy and shop backs over the row of stalls.
	_trim(site, -84.0, -78.2, 4.0, 47.0, 3.35, 3.55, conc)
	_trim(site, -78.35, -78.1, 4.0, 47.0, 3.1, 3.8, enamel)
	for z in range(5, 47, 4):
		_trim(site, -84.0, -78.4, z - 0.09, z + 0.09, 2.95, 3.36, iron)
	for k in 3:
		var z0 := 5.0 + k * 14.0
		_trim(site, -84.0, -83.84, z0, z0 + 12.0, 0.0, 3.1, glass if k == 1 else iron)
		for slat in 6:
			_trim(site, -83.84, -83.78, z0 + 0.2, z0 + 11.8, 0.55 + slat * 0.4, 0.63 + slat * 0.4, iron)
		var sign := Label3D.new()
		sign.text = shops[(k + 1) % shops.size()]
		sign.font_size = 48
		sign.pixel_size = 0.011
		sign.modulate = AMBER
		sign.outline_size = 0
		sign.double_sided = false
		sign.position = Vector3(-83.65, 3.7, z0 + 6.0)
		sign.rotation.y = PI * 0.5
		sign.visibility_range_end = 110.0
		site.root.add_child(sign)
	# East row ground-floor shopfronts, facing into the market lane.
	for k in 4:
		var z0 := 19.0 + k * 6.6
		_trim(site, -22.06, -21.9, z0, z0 + 5.6, 0.0, 3.1, glass if k % 2 == 0 else iron)
		for slat in 6:
			_trim(site, -21.9, -21.84, z0 + 0.2, z0 + 5.4, 0.55 + slat * 0.4, 0.63 + slat * 0.4, iron if k % 2 == 1 else conc)
		var awn: StandardMaterial3D = cloths[k % 4]
		_trim(site, -23.0, -22.0, z0 - 0.2, z0 + 5.8, 3.05, 3.18, awn)
		_trim(site, -21.96, -21.78, z0 + 0.3, z0 + 5.3, 3.3, 3.85, conc)
		var sign2 := Label3D.new()
		sign2.text = shops[(k + 3) % shops.size()]
		sign2.font_size = 40
		sign2.pixel_size = 0.009
		sign2.modulate = AMBER if k % 2 == 0 else CYAN
		sign2.outline_size = 0
		sign2.double_sided = false
		sign2.position = Vector3(-21.74, 3.58, z0 + 2.8)
		sign2.rotation.y = -PI * 0.5
		sign2.visibility_range_end = 90.0
		site.root.add_child(sign2)
		_trim(site, -21.8, -21.68, z0 + 2.2, z0 + 3.4, 2.92, 3.02, bulb)
	# Upper balconies and windows on the shop row.
	for k in 3:
		var bz := 22.0 + k * 8.0
		_trim(site, -22.95, -22.0, bz - 1.6, bz + 1.6, 5.5, 5.66, conc)
		_trim(site, -22.92, -22.84, bz - 1.6, bz + 1.6, 6.46, 6.6, iron)
		for j in 6:
			_trim(site, -22.9, -22.84, bz - 1.35 + j * 0.54, bz - 1.28 + j * 0.54, 5.66, 6.5, iron)
		var cl: StandardMaterial3D = cloths[(k + 2) % 4]
		_trim(site, -22.82, -22.78, bz - 0.5, bz + 0.6, 5.85, 6.48, cl)
		_trim(site, -21.98, -21.86, bz - 1.0, bz + 1.0, 6.9, 8.3, glass)
	# Steel trusses and cloth canopies spanning the lane, with hanging lanterns.
	for z in [14.0, 24.0, 34.0]:
		_trim(site, -84.0, -22.0, z - 0.16, z + 0.16, 5.5, 5.95, iron)
		_trim(site, -84.0, -22.0, z - 0.09, z + 0.09, 5.95, 6.25, iron)
		for x in range(-80, -23, 6):
			_trim(site, x - 0.07, x + 0.07, z - 0.07, z + 0.07, 5.95, 6.65, iron)
		_trim(site, -84.0, -22.0, z - 0.08, z + 0.08, 6.62, 6.72, enamel)
		for k in 4:
			var cloth: StandardMaterial3D = cloths[(int(z) / 2 + k) % 5]
			var c0: float = -80.0 + k * 14.0
			_trim(site, c0, c0 + 11.0, z - 0.03, z + 0.03, 4.85, 5.5, cloth)
			_trim(site, c0 + 0.2, c0 + 0.28, z - 0.05, z + 0.05, 4.85, 5.5, iron)
			_trim(site, c0 + 10.72, c0 + 10.8, z - 0.05, z + 0.05, 4.85, 5.5, iron)
		for x in range(-78, -23, 5):
			_trim(site, x - 0.03, x + 0.03, z - 0.03, z + 0.03, 4.55, 4.9, dark)
			_trim(site, x - 0.16, x + 0.16, z - 0.16, z + 0.16, 4.32, 4.56, bulb)
	# North gateway arch with the market name.
	for x: float in [-81.0, -23.0]:
		_trim(site, x - 0.35, x + 0.35, 3.2, 4.1, 0.0, 6.3, iron)
		_trim(site, x - 0.5, x + 0.5, 3.05, 4.25, 0.0, 0.6, conc)
	_trim(site, -81.5, -22.5, 3.35, 4.25, 5.6, 6.5, dark)
	_trim(site, -81.5, -22.5, 3.29, 3.35, 5.9, 6.15, tube)
	var gate := Label3D.new()
	gate.text = "LOWLINE  NIGHT  MARKET"
	gate.font_size = 64
	gate.pixel_size = 0.014
	gate.modulate = Color(1.0, 0.78, 0.42)
	gate.outline_size = 0
	gate.double_sided = false
	gate.position = Vector3(-52.0, 5.98, 3.18)
	gate.rotation.y = PI
	gate.visibility_range_end = 140.0
	site.root.add_child(gate)
	# Grounded clutter and drainage under the arcade and along the lane.
	for z in range(7, 45, 6):
		_trim(site, -82.6, -81.9, z - 0.35, z + 0.35, 0.0, 0.85, wood)
		_trim(site, -82.7, -81.8, z - 0.45, z + 0.45, 0.85, 0.95, iron)
		_trim(site, -22.1, -21.5, z - 0.4, z + 0.4, 0.0, 1.1 if z % 12 == 0 else 0.6, conc if z % 12 == 0 else wood)
	_trim(site, -52.6, -51.4, 4.0, 46.0, 0.0, 0.03, dark)
	for z in [12.0, 24.0, 36.0]:
		_trim(site, -78.0, -22.0, z - 0.45, z + 0.45, 0.032, 0.05, _m(PATCH, 0.4, 0.3))
	for p in [Vector3(-52, 4.5, 24), Vector3(-66, 4.5, 14), Vector3(-38, 4.5, 34)]:
		Builder.add_arena_fill(site.root, p, Color(1.0, 0.62, 0.30), 15.0)

# The court reads as a neighbourhood gathering place: fenced enclosure, painted keys and arcs,
# proper backboards and rims, bleachers, murals on the three enclosing walls and corner floodlights.
# Inner market rows: four more stalls each side of the centre lane, with cloth overheads and
# lantern strings. Side lanes stay 8-9 m clear and the middle chicane lane stays open.
static func _market_infill(site: Site) -> void:
	var stall := _m(Color(0.30, 0.22, 0.18))
	var iron := _m(STEELC, 0.52, 0.52)
	var conc := _m(CONCRETE)
	var wood := _m(Color("654631"))
	var cloth_mats := [_m(MURAL[0]), _m(MURAL[1]), _m(MURAL[2]), _m(MURAL[3]), _m(Color("c9b89c")), _m(Color("2f6f6a"))]
	var bulb := _m(AMBER, 0.0, 0.45, 1.5)
	var rows := [[-70.6, -67.4, true], [-35.6, -32.4, false]]
	var bays := [19.0, 27.0, 35.0, 43.0]
	for r in rows:
		var x0: float = r[0]
		var x1: float = r[1]
		var west: bool = r[2]
		for k in bays.size():
			var z0: float = bays[k]
			_box(site, x0, x1, z0, z0 + 4.0, 0.0, 1.05, stall)
			_trim(site, x0 - 0.3, x1 + 0.3, z0 - 0.4, z0 + 4.4, 1.05, 1.16, wood)
			for j in 4:
				var produce := _m([Color("c66b43"), Color("82a15c"), Color("d5ad58")][(j + k) % 3])
				_trim(site, x0 + 0.35, x1 - 0.35, z0 + 0.4 + j * 0.82, z0 + 1.0 + j * 0.82, 1.16, 1.44, produce)
			# Back partition and a cloth awning on the side facing away from the centre lane.
			if west:
				_trim(site, x0, x0 + 0.12, z0, z0 + 4.0, 1.1, 2.5, wood)
			else:
				_trim(site, x1 - 0.12, x1, z0, z0 + 4.0, 1.1, 2.5, wood)
			_trim(site, x0 - 0.4, x1 + 0.4, z0 - 0.5, z0 + 4.5, 2.45, 2.6, cloth_mats[(k + (2 if west else 0)) % cloth_mats.size()])
			_trim(site, x0 + 0.2, x0 + 0.32, z0 + 0.2, z0 + 3.8, 2.6, 2.85, iron)
			_trim(site, x1 - 0.32, x1 - 0.2, z0 + 0.2, z0 + 3.8, 2.6, 2.85, iron)
			_trim(site, (x0 + x1) * 0.5 - 0.5, (x0 + x1) * 0.5 + 0.5, z0 + 1.7, z0 + 2.3, 2.12, 2.22, bulb)
		# Cloth overheads joining the inner row to the outer shop backs.
		for k in bays.size():
			var cz: float = float(bays[k]) + 2.0
			var cloth: StandardMaterial3D = cloth_mats[(k + (1 if west else 3)) % cloth_mats.size()]
			if west:
				_trim(site, -78.0, -70.4, cz - 2.3, cz + 2.3, 3.55, 3.66, cloth)
				_trim(site, -74.4, -74.28, cz - 2.4, cz + 2.4, 3.44, 3.68, iron)
			else:
				_trim(site, -32.6, -24.4, cz - 2.3, cz + 2.3, 3.62, 3.73, cloth)
				_trim(site, -28.4, -28.28, cz - 2.4, cz + 2.4, 3.5, 3.75, iron)
	# Lantern strings across the central lane between the two inner rows (clear of vehicles).
	for z in [6.0, 14.0, 22.0, 30.0, 38.0, 46.0]:
		_trim(site, -68.0, -33.0, z - 0.035, z + 0.035, 4.9, 4.98, iron)
		for k in 9:
			var lx: float = -65.5 + k * 3.7
			_trim(site, lx - 0.03, lx + 0.03, z - 0.03, z + 0.03, 4.55, 4.9, iron)
			_trim(site, lx - 0.2, lx + 0.2, z - 0.2, z + 0.2, 4.36, 4.58, bulb if k % 3 != 1 else cloth_mats[(k + int(z)) % cloth_mats.size()])

static func _court_dress(site: Site) -> void:
	var iron := _m(STEELC, 0.52, 0.52)
	var conc := _m(CONCRETE)
	var cream := _m(Color("d5bd8c"))
	var paint := _m(Color("c46a3a"), 0.0, 0.75)
	var wood := _m(Color("654631"))
	var cold := _m(Color(0.74, 0.9, 1.0), 0.0, 0.4, 1.25)
	var cloths := [_m(MURAL[0]), _m(MURAL[1]), _m(MURAL[2]), _m(MURAL[3]), _m(Color("2b2f33")), _m(Color("c9b89c"))]
	var mesh := _chainlink()
	# Chain-link panels over the low cover walls, with posts and top rails; the four entrances stay open.
	for seg in [[38.5, 50.0, 31.55], [58.0, 69.5, 31.55], [38.5, 50.0, 52.45], [58.0, 69.5, 52.45]]:
		var span_len: float = seg[1] - seg[0]
		Builder.add_detail(site.root, "CourtMesh", Vector3((seg[0] + seg[1]) * 0.5, 2.78, seg[2]), Vector3(span_len, 2.9, 0.05), mesh)
		_trim(site, seg[0], seg[1], seg[2] - 0.05, seg[2] + 0.05, 4.18, 4.3, iron)
	for seg in [[32.5, 40.0, 38.45], [44.0, 52.0, 38.45], [32.5, 40.0, 69.55], [44.0, 52.0, 69.55]]:
		var span_len2: float = seg[1] - seg[0]
		Builder.add_detail(site.root, "CourtMesh", Vector3(seg[2], 2.78, (seg[0] + seg[1]) * 0.5), Vector3(0.05, 2.9, span_len2), mesh)
		_trim(site, seg[2] - 0.05, seg[2] + 0.05, seg[0], seg[1], 4.18, 4.3, iron)
	for px: float in [38.4, 50.0, 58.0, 69.6]:
		for pz: float in [31.55, 52.45]:
			_trim(site, px - 0.07, px + 0.07, pz - 0.07, pz + 0.07, 1.2, 4.36, iron)
	for pz: float in [32.4, 40.0, 44.0, 52.0]:
		for px: float in [38.45, 69.55]:
			_trim(site, px - 0.07, px + 0.07, pz - 0.07, pz + 0.07, 1.2, 4.36, iron)
	# Painted keys, free-throw circles and three-point arcs.
	for kx: float in [39.2, 61.5]:
		_trim(site, kx, kx + 7.3, 38.2, 38.34, 0.05, 0.066, cream)
		_trim(site, kx, kx + 7.3, 45.66, 45.8, 0.05, 0.066, cream)
		_trim(site, kx, kx + 0.14, 38.2, 45.8, 0.05, 0.066, cream)
		_trim(site, kx + 7.16, kx + 7.3, 38.2, 45.8, 0.05, 0.066, cream)
	for k in 14:
		var a := TAU * k / 14.0
		Builder.add_detail(site.root, "CourtCircle", Vector3(54.0 + cos(a) * 2.0, 0.058, 42.0 + sin(a) * 2.0), Vector3(0.95, 0.014, 0.12), cream, Vector3(0, -(a + PI * 0.5), 0))
	for hoop in [[42.0, 0.0], [66.0, PI]]:
		var hx: float = hoop[0]
		var base: float = hoop[1]
		for k in 9:
			var off := deg_to_rad(-68.0 + k * 17.0)
			var a: float = base + off
			Builder.add_detail(site.root, "CourtArc", Vector3(hx + cos(a) * 6.4, 0.058, 42.0 + sin(a) * 6.4), Vector3(1.25, 0.014, 0.12), paint, Vector3(0, -(a + PI * 0.5), 0))
		var dir: float = -1.0 if hx < 54.0 else 1.0
		# Backboard behind the rim, projecting toward the centre of the court.
		_trim(site, minf(hx - dir * 0.32, hx - dir * 0.18), maxf(hx - dir * 0.32, hx - dir * 0.18), 41.1, 42.9, 3.15, 4.25, cream)
		_trim(site, minf(hx, hx + dir * 0.7), maxf(hx, hx + dir * 0.7), 41.6, 42.4, 3.02, 3.12, paint)
		for k in 8:
			var na := TAU * k / 8.0
			_trim(site, hx + dir * 0.3 + cos(na) * 0.28 - 0.03, hx + dir * 0.3 + cos(na) * 0.28 + 0.03, 42.0 + sin(na) * 0.28 - 0.03, 42.0 + sin(na) * 0.28 + 0.03, 2.5, 3.02, cream)
		_trim(site, minf(hx + dir * 0.3, hx + dir * 0.3 + 0.04), maxf(hx + dir * 0.3, hx + dir * 0.3 + 0.04), 41.72, 42.28, 2.46, 2.56, cream)
	# Bleachers on the south side, clear of the cover gap.
	_box(site, 44.0, 64.0, 54.2, 55.0, 0.0, 0.45, conc)
	_box(site, 44.0, 64.0, 55.0, 55.8, 0.0, 0.95, conc)
	for lvl in [[54.2, 55.0, 0.45], [55.0, 55.8, 0.95]]:
		_trim(site, 44.0, 64.0, lvl[0], lvl[1], lvl[2], lvl[2] + 0.09, wood)
	_trim(site, 44.0, 64.0, 55.72, 55.82, 0.95, 1.45, wood)
	# Murals on the enclosing walls.
	var back := Layout.Facade.new(site.root, Vector3(54.0, 0.1, 55.94), PI)
	back.panel(0, 2.6, 0.03, 26.0, 5.0, 0.08, _m(Color("27323a")))
	for k in 5:
		back.panel(-10.0 + k * 5.0, 2.6, 0.1, 3.6, 4.2, 0.09, _m(MURAL[k % 4]))
		back.panel(-10.0 + k * 5.0, 1.2 + posmod(k * 3, 3) * 0.7, 0.18, 1.5, 1.0, 0.08, _m(Color("d5bd8c")))
	back.sign_text("COURT  7", Vector3(0, 4.3, 0.28), 1.15, Color(1.0, 0.82, 0.5))
	var west := Layout.Facade.new(site.root, Vector3(30.06, 0.1, 52.0), PI * 0.5)
	west.panel(0, 2.5, 0.03, 15.0, 4.6, 0.08, _m(Color("33282a")))
	west.panel(0, 1.8, 0.1, 5.5, 2.5, 0.09, _m(MURAL[2]))
	west.panel(0, 3.7, 0.1, 10.5, 0.8, 0.09, _m(MURAL[1]))
	west.sign_text("EAST  SIDE", Vector3(0, 3.9, 0.24), 0.85, Color(0.86, 0.9, 0.92))
	var east := Layout.Facade.new(site.root, Vector3(73.94, 0.1, 44.0), -PI * 0.5)
	east.panel(0, 2.5, 0.03, 15.0, 4.6, 0.08, _m(Color("2b3033")))
	east.panel(0, 2.2, 0.1, 4.2, 3.2, 0.09, _m(MURAL[0]))
	east.panel(0, 3.7, 0.1, 11.0, 0.75, 0.09, _m(MURAL[3]))
	east.sign_text("PLAY  LOWLINE", Vector3(0, 3.9, 0.24), 0.8, Color(0.95, 0.82, 0.6))
	# Corner floodlights aimed at the court.
	for p in [Vector2(37.4, 31.4), Vector2(70.6, 31.4), Vector2(37.4, 52.6), Vector2(70.6, 52.6)]:
		var toward: Vector2 = Vector2(54.0, 42.0) - (p as Vector2)
		var yaw := atan2(toward.x, toward.y)
		_trim(site, p.x - 0.12, p.x + 0.12, p.y - 0.12, p.y + 0.12, 0.0, 6.8, steel_pole())
		var head := Vector3(p.x + toward.normalized().x * 0.55, 6.55, p.y + toward.normalized().y * 0.55)
		Builder.add_detail(site.root, "CourtLamp", head, Vector3(0.85, 0.18, 0.42), cold, Vector3(0, yaw, 0))
	for p in [Vector3(38, 5.5, 42), Vector3(70, 5.5, 42)]:
		Builder.add_arena_fill(site.root, p, Color(0.72, 0.86, 1.0), 18.0)

static var _pole_mat: StandardMaterial3D

static func steel_pole() -> StandardMaterial3D:
	if _pole_mat == null:
		_pole_mat = _m(Color(0.2, 0.22, 0.24), 0.55, 0.5)
	return _pole_mat

# The radio roof becomes a legible landmark: lattice mast with stacked aerials, dishes, a lit roof sign,
# service shed, transformer bank and ventilation plant, all clear of the two roof routes.
static func _radio_dress(site: Site) -> void:
	var iron := _m(STEELC, 0.52, 0.52)
	var conc := _m(CONCRETE)
	var zinc := _m(Color("7f8a8e"), 0.5, 0.5)
	var dark := _m(Color("141517"), 0.3, 0.65)
	var ochre := _m(Color("c07931"), 0.35, 0.62)
	var glass := _m(Color("1a2328"), 0.3, 0.2)
	var bulb := _m(AMBER, 0.0, 0.45, 1.4)
	var red := _m(Color(1.0, 0.12, 0.09), 0.0, 0.4, 2.4)
	var tube := _m(CYAN, 0.0, 0.45, 1.25)
	# Lattice bracing around the mast, with stacked crossarms and whip aerials.
	for y in range(16, 28, 2):
		var half: float = 0.95
		for side: float in [-1.0, 1.0]:
			_trim(site, 79.0 - half, 79.0 + half, -15.0 + side * 0.86, -15.0 + side * 0.98, y, y + 0.12, iron)
			_trim(site, 79.0 + side * 0.86, 79.0 + side * 0.98, -15.0 - half, -15.0 + half, y, y + 0.12, iron)
	for y in [17.0, 21.0, 25.0]:
		for side: float in [-1.0, 1.0]:
			Builder.add_detail(site.root, "MastBrace", Vector3(79.0, y + 1.0, -15.0 + side * 0.92), Vector3(0.09, 2.9, 0.09), iron, Vector3(0.62 * side, 0, 0))
			Builder.add_detail(site.root, "MastBrace", Vector3(79.0 + side * 0.92, y + 1.0, -15.0), Vector3(0.09, 2.9, 0.09), iron, Vector3(0, 0, -0.62 * side))
	for arm in [[24.8, 7.5], [26.4, 5.0], [27.8, 3.2]]:
		var ay: float = arm[0]
		var aw: float = arm[1]
		_trim(site, 79.0 - aw, 79.0 + aw, -15.14, -14.86, ay, ay + 0.18, zinc)
		for k in 4:
			var ax: float = 79.0 - aw + k * aw * 2.0 / 3.0
			if k == 1:
				continue
			_trim(site, ax - 0.06, ax + 0.06, -15.08, -14.92, ay + 0.18, ay + 1.9, iron)
			_trim(site, ax - 0.16, ax + 0.16, -15.16, -14.84, ay + 1.85, ay + 1.98, red if k == 0 else bulb)
	_trim(site, 79.0 - 0.08, 79.0 + 0.08, -15.08, -14.92, 28.0, 30.6, iron)
	_trim(site, 79.0 - 0.4, 79.0 + 0.4, -15.4, -14.6, 30.4, 30.9, red)
	# Satellite dish and its pedestal.
	_trim(site, 69.2, 70.4, -25.2, -24.0, ROOF, ROOF + 1.4, zinc)
	Builder.add_detail_cylinder(site.root, "RoofDish", Vector3(69.8, ROOF + 2.0, -24.6), 1.45, 0.22, 0.55, _m(Color("a9b1b3"), 0.45, 0.45), Vector3(-0.7, 0.7, 0))
	# Lit roof sign on the south parapet.
	for px: float in [71.0, 91.0]:
		_trim(site, px - 0.14, px + 0.14, -2.05, -1.77, ROOF, ROOF + 4.7, iron)
		Builder.add_detail(site.root, "SignStrut", Vector3(px, ROOF + 1.6, -2.55), Vector3(0.12, 0.12, 1.1), iron, Vector3(-0.55, 0, 0))
	_trim(site, 70.6, 91.4, -1.96, -1.8, ROOF + 1.15, ROOF + 4.25, dark)
	_trim(site, 70.6, 91.4, -1.8, -1.74, ROOF + 4.25, ROOF + 4.45, tube)
	_trim(site, 70.6, 91.4, -1.8, -1.74, ROOF + 0.95, ROOF + 1.15, tube)
	var sign := Label3D.new()
	sign.text = "LOWLINE  RADIO  101.7"
	sign.font_size = 72
	sign.pixel_size = 0.024
	sign.modulate = Color(0.62, 0.9, 1.0)
	sign.outline_size = 0
	sign.double_sided = false
	sign.position = Vector3(81.0, ROOF + 2.65, -1.72)
	sign.visibility_range_end = 240.0
	site.root.add_child(sign)
	# Equipment on the north half of the roof: AC bank, transformer, service shed and vent stacks.
	_box(site, 68.6, 73.8, -7.5, -4.6, ROOF, ROOF + 0.2, conc)
	for k in 3:
		var ux: float = 69.6 + k * 1.5
		_box(site, ux - 0.58, ux + 0.58, -7.0, -5.2, ROOF + 0.2, ROOF + 1.45, zinc)
		Builder.add_detail_cylinder(site.root, "ACFan", Vector3(ux, ROOF + 1.47, -6.1), 0.42, 0.42, 0.06, dark)
		_trim(site, ux - 0.5, ux + 0.5, -5.24, -5.16, ROOF + 0.5, ROOF + 1.1, iron)
	_box(site, 87.2, 90.2, -9.2, -6.2, ROOF, ROOF + 2.5, dark)
	_trim(site, 87.0, 90.4, -9.4, -6.0, ROOF + 2.5, ROOF + 2.75, zinc)
	for k in 5:
		_trim(site, 87.4 + k * 0.58, 87.52 + k * 0.58, -6.22, -6.02, ROOF + 0.5, ROOF + 2.2, ochre)
	_trim(site, 88.0, 89.4, -6.12, -6.02, ROOF + 1.6, ROOF + 2.1, bulb)
	_box(site, 84.0, 89.5, -27.4, -23.6, ROOF, ROOF + 3.4, conc)
	_trim(site, 83.7, 89.8, -27.7, -23.3, ROOF + 3.4, ROOF + 3.8, iron)
	_trim(site, 85.2, 87.4, -23.7, -23.58, ROOF, ROOF + 2.3, glass)
	_trim(site, 87.8, 88.5, -23.7, -23.58, ROOF + 2.95, ROOF + 3.18, bulb)
	_trim(site, 84.0, 89.5, -23.6, -23.5, ROOF + 0.2, ROOF + 0.5, conc)
	for p in [Vector2(67.4, -26.8), Vector2(67.4, -24.0)]:
		Builder.add_detail_cylinder(site.root, "RoofVent", Vector3(p.x, ROOF + 0.8, p.y), 0.26, 0.3, 1.6, zinc)
		Builder.add_detail_cylinder(site.root, "RoofVentCap", Vector3(p.x, ROOF + 1.7, p.y), 0.42, 0.2, 0.35, iron)
	# Cable tray along the west parapet from the transformer.
	_trim(site, 90.6, 90.9, -27.0, -6.4, ROOF + 0.4, ROOF + 0.55, iron)
	for z in range(-26, -6, 4):
		_trim(site, 90.55, 90.95, z - 0.1, z + 0.1, ROOF, ROOF + 0.42, iron)

# The expressway gets the weight of a real elevated motorway: box girders, hammerhead pier caps,
# drainage, an inspection catwalk, barriers and deck lamps. The inner wall becomes a row of
# neighbourhood service bays, shutters and murals under the deck.
static func _expressway_dress(site: Site) -> void:
	var iron := _m(STEELC, 0.52, 0.52)
	var conc := _m(CONCRETE)
	var dark := _m(Color("141517"), 0.3, 0.65)
	var rust := _m(Color("5a3624"), 0.45, 0.65)
	var ochre := _m(Color("c07931"), 0.35, 0.62)
	var cream := _m(Color("d5bd8c"))
	var glass := _m(Color("1a2328"), 0.3, 0.2)
	var enamel := _m(Color("698c87"), 0.36, 0.56)
	var bulb := _m(AMBER, 0.0, 0.45, 1.4)
	var tube := _m(CYAN, 0.0, 0.45, 1.15)
	var cold := _m(Color(0.74, 0.9, 1.0), 0.0, 0.4, 1.25)
	var cloths := [_m(MURAL[0]), _m(MURAL[1]), _m(MURAL[2]), _m(MURAL[3]), _m(Color("2b2f33"))]
	var names := ["TIRE & EXHAUST", "LOWLINE AUTO", "WASH BAY", "STORAGE 24", "PHONE REPAIR", "KOPI & TOAST", "LOCKSMITH", "BAIT & TACKLE"]
	# Box girders, diaphragms and pier caps.
	for z: float in [-158.0, -151.0, -144.0]:
		_trim(site, -210.0, 210.0, z - 0.55, z + 0.55, 21.25, 22.0, dark)
	for x in range(-195, 196, 15):
		_trim(site, x - 0.28, x + 0.28, -160.0, -142.0, 21.5, 22.0, iron)
	for x in range(-180, 181, 60):
		_trim(site, x - 3.2, x + 3.2, -158.5, -153.5, 19.0, 22.0, conc)
		_trim(site, x - 3.5, x + 3.5, -158.8, -153.2, 18.6, 19.0, ochre)
		_trim(site, x - 2.2, x + 2.2, -158.3, -153.7, 0.0, 1.5, conc)
		_trim(site, x - 0.1, x + 0.1, -153.5, -153.3, 0.0, 21.2, rust)
		for y in [4.0, 9.0, 14.0]:
			_trim(site, x - 0.24, x + 0.24, -153.56, -153.24, y, y + 0.32, iron)
	# Inspection catwalk and its ladder on the wall side of the deck.
	_trim(site, -200.0, 200.0, -143.4, -142.2, 20.4, 20.62, iron)
	_trim(site, -200.0, 200.0, -142.28, -142.16, 21.3, 21.44, ochre)
	_trim(site, -200.0, 200.0, -142.28, -142.16, 20.85, 20.95, iron)
	for x in range(-198, 199, 12):
		_trim(site, x - 0.06, x + 0.06, -142.28, -142.16, 20.62, 21.34, iron)
		if posmod(x, 36) == 0:
			_trim(site, x - 0.22, x + 0.22, -142.2, -141.6, 19.6, 20.45, conc)
	for rail: float in [-0.3, 0.3]:
		_trim(site, -150.0 + rail - 0.06, -150.0 + rail + 0.06, -142.75, -142.63, 12.0, 20.4, iron)
	for r in 10:
		_trim(site, -150.34, -149.66, -142.75, -142.63, 12.3 + r * 0.82, 12.38 + r * 0.82, iron)
	# Deck barrier rails, expansion joints and lamp standards.
	for z: float in [-159.9, -142.1]:
		_trim(site, -210.0, 210.0, z - 0.08, z + 0.08, 24.6, 25.7, conc)
		_trim(site, -210.0, 210.0, z - 0.12, z + 0.12, 25.7, 25.92, iron)
		for x in range(-205, 206, 10):
			_trim(site, x - 0.09, x + 0.09, z - 0.1, z + 0.1, 25.92, 26.35, iron)
	for x: float in [-120.0, -40.0, 40.0, 120.0]:
		_trim(site, x - 0.4, x + 0.4, -160.0, -142.0, 24.6, 24.65, dark)
		_trim(site, x - 1.6, x + 1.6, -160.0, -156.0, 24.65, 24.72, iron)
	for x in range(-180, 181, 45):
		_trim(site, x - 0.16, x + 0.16, -142.7, -142.3, 24.6, 30.2, iron)
		_trim(site, x - 0.1, x + 0.1, -142.6, -141.0, 29.8, 29.96, iron)
		_trim(site, x - 0.32, x + 0.32, -141.5, -140.9, 29.62, 29.82, cold)
	# Service bays along the inner wall face, z -138 toward the road.
	for i in 14:
		var bx: float = -156.0 + i * 24.0
		var x0: float = bx - 10.4
		var x1: float = bx + 10.4
		_trim(site, x0 - 0.3, x1 + 0.3, -138.0, -137.84, 0.0, 0.42, conc)
		_trim(site, x0 - 0.5, x0 - 0.1, -138.0, -137.6, 0.0, 4.1, conc)
		_trim(site, x1 + 0.1, x1 + 0.5, -138.0, -137.6, 0.0, 4.1, conc)
		_trim(site, x0 - 0.5, x1 + 0.5, -138.0, -137.55, 3.55, 4.1, conc)
		var kind := i % 5
		if kind == 0 or kind == 4:
			_trim(site, x0 + 0.4, x1 - 0.4, -137.96, -137.82, 0.42, 3.3, iron)
			for slat in 8:
				_trim(site, x0 + 0.5, x1 - 0.5, -137.82, -137.74, 0.56 + slat * 0.34, 0.64 + slat * 0.34, dark)
			_trim(site, x0 + 0.4, x1 - 0.4, -137.84, -137.7, 0.0, 0.42, ochre)
			if kind == 4:
				_trim(site, x0 - 0.2, x0 + 1.0, -137.2, -136.4, 0.0, 1.15, conc)
				_trim(site, x1 - 1.2, x1 + 0.1, -137.2, -136.4, 0.0, 0.9, rust)
				_trim(site, x0 + 0.1, x0 + 0.7, -137.25, -136.35, 1.15, 1.24, iron)
		elif kind == 1:
			_trim(site, x0 + 0.4, x1 - 5.0, -137.96, -137.82, 0.42, 3.05, glass)
			_trim(site, x1 - 4.6, x1 - 1.6, -137.9, -137.78, 0.42, 3.0, wood_door())
			_trim(site, x1 - 3.9, x1 - 3.5, -137.78, -137.68, 1.5, 1.62, cream)
			_trim(site, (x0 + x1) * 0.5 - 0.4, (x0 + x1) * 0.5 + 0.4, -138.0, -136.9, 3.34, 3.46, cloths[i % 4])
			_trim(site, x1 - 2.5, x1 - 1.8, -137.78, -137.68, 3.05, 3.15, bulb)
		elif kind == 2:
			_trim(site, x0 + 1.0, x0 + 3.6, -137.96, -137.82, 0.42, 3.0, dark)
			for pipe in 3:
				_trim(site, x0 + 4.2 + pipe * 0.55, x0 + 4.42 + pipe * 0.55, -137.95, -137.7, 0.42, 3.3, rust if pipe != 1 else enamel)
			_trim(site, x0 + 6.0, x0 + 9.6, -137.95, -137.78, 1.4, 2.6, dark)
			for k in 2:
				_trim(site, x0 + 6.4 + k * 1.5, x0 + 7.4 + k * 1.5, -137.78, -137.72, 1.8, 2.3, glass)
				_trim(site, x0 + 6.8 + k * 1.5, x0 + 7.0 + k * 1.5, -137.72, -137.68, 2.38, 2.46, bulb)
		else:
			var mural: StandardMaterial3D = cloths[i % 3]
			_trim(site, x0 + 0.4, x1 - 0.4, -137.96, -137.84, 0.5, 3.45, _m(Color("263036")))
			_trim(site, x0 + 1.0, x0 + 8.0, -137.84, -137.76, 1.1, 2.3, mural)
			_trim(site, x0 + 8.8, x1 - 1.0, -137.84, -137.76, 1.8, 2.9, cloths[(i + 1) % 3])
			_trim(site, x0 + 2.0, x0 + 6.0, -137.84, -137.76, 2.5, 3.1, cream)
			_trim(site, x0 + 1.0, x0 + 9.0, -137.96, -137.84, 0.5, 0.72, ochre)
		var sign := Label3D.new()
		sign.text = names[i % names.size()]
		sign.font_size = 48
		sign.pixel_size = 0.011
		sign.modulate = Color(1.0, 0.78, 0.44) if i % 2 == 0 else Color(0.55, 0.86, 0.96)
		sign.outline_size = 0
		sign.double_sided = false
		sign.position = Vector3(bx, 3.82, -137.5)
		sign.visibility_range_end = 150.0
		site.root.add_child(sign)
		_trim(site, bx - 1.8, bx + 1.8, -137.58, -137.42, 3.32, 3.42, bulb if i % 2 == 0 else tube)
	# Main conduit and drainpipes running the length of the wall.
	_trim(site, -170.0, 170.0, -138.0, -137.86, 4.15, 4.38, iron)
	for x in range(-160, 161, 20):
		_trim(site, x - 0.12, x + 0.12, -137.86, -137.7, 4.05, 4.5, iron)
		if posmod(x, 40) == 0:
			_trim(site, x - 0.22, x + 0.22, -137.9, -137.7, 0.0, 4.15, rust)
	# Stored containers and service clutter behind the wall, seen from above.
	for p in [Vector2(-140, -147), Vector2(-90, -150), Vector2(96, -149), Vector2(146, -147)]:
		_trim(site, p.x - 3.0, p.x + 3.0, p.y - 1.3, p.y + 1.3, 0.0, 2.8, cloths[posmod(int(p.x), 4)])
		_trim(site, p.x - 3.05, p.x + 3.05, p.y - 1.35, p.y + 1.35, 2.8, 2.92, dark)
	for p in [Vector3(-130, 4.5, -135.0), Vector3(0, 4.5, -135.0), Vector3(130, 4.5, -135.0)]:
		Builder.add_arena_fill(site.root, p, Color(1.0, 0.66, 0.36), 16.0)

static var _door_mat: StandardMaterial3D

static func wood_door() -> StandardMaterial3D:
	if _door_mat == null:
		_door_mat = _m(Color("654631"), 0.1, 0.85)
	return _door_mat

# ------------------------------------------------------------------ graphs and loot

static func _loot(site: Site) -> void:
	# Four more spawns, one at each infantry hub, off the lanes.
	for p in [Vector3(-30, 0.2, 14), Vector3(-72, 0.2, 52), Vector3(34, 0.2, 36), Vector3(84, 0.2, 14)]:
		site.spawns.append(p)
	# Interleave so the first two are on opposite sides (west pool, east pool), then the rest.
	var west: Array = site.spawns.slice(0, 4)
	var east: Array = site.spawns.slice(4, 8)
	var hubs: Array = site.spawns.slice(8, 12)
	site.spawns = [west[0], east[0], west[1], east[1], west[2], east[2], west[3], east[3]] + hubs
	var spots := [
		Vector3(-30, 0.8, -62), Vector3(30, 0.8, -35), Vector3(-70, 0.8, 24), Vector3(-30, 0.8, 24),
		Vector3(46, 0.8, 36), Vector3(54, 0.8, 36), Vector3(8, 0.8, 8), Vector3(8, 0.8, 34),
		Vector3(77, ROOF + 0.8, -13), Vector3(62, WALK + 0.8, -12), Vector3(30, WALK + 0.8, -12),
		Vector3(-54, 0.8, -20), Vector3(100, 0.8, 8), Vector3(-90, 0.8, 100), Vector3(84, 0.8, -60), Vector3(0, 0.8, 100),
	]
	for i in spots.size():
		site.spots.append(spots[i])
	site.pickups.append({"pos": Vector3(77, ROOF + 0.8, -10), "kind": "sniper"})
	site.pickups.append({"pos": Vector3(50, 0.8, 48), "kind": "health"})
	site.pickups.append({"pos": Vector3(-30, 0.8, -63), "kind": "health"})
	site.pickups.append({"pos": Vector3(-118, 0.8, 85), "kind": "health"})
	site.pickups.append({"pos": Vector3(118, 0.8, -85), "kind": "health"})
	site.pickups.append({"pos": Vector3(30, 0.8, -35), "kind": "ammo"})
	site.pickups.append({"pos": Vector3(-72, 0.8, 8), "kind": "ammo"})
	site.pickups.append({"pos": Vector3(-30, 0.8, 30), "kind": "shotgun"})
	site.pickups.append({"pos": Vector3(54, 0.8, 38), "kind": "launcher"})

static func _graphs(site: Site) -> void:
	# ---------------- vehicles: the boulevard loop with its corners cut, the depot cut, two pool spurs
	var loop := [
		["n_w", -138, -125], ["n_a", -80, -125], ["n_m", 0, -125], ["n_b", 80, -125], ["n_e", 138, -125],
		["ne_s", 158, -105], ["e_dep", 158, -48], ["e_m", 158, 0], ["e_pool", 158, -95],
		["e_s", 158, 60], ["se_n", 158, 105], ["s_e", 138, 125], ["s_b", 80, 125], ["s_m", 0, 125], ["s_a", -80, 125],
		["s_w", -138, 125], ["sw_n", -158, 105], ["w_pool", -158, 95], ["w_m", -158, 0], ["w_dep", -158, -48],
		["nw_s", -158, -105]]
	for p in loop:
		site.vnode(p[0], Vector3(p[1], 0.3, p[2]))
	site.vchain(["n_w", "n_a", "n_m", "n_b", "n_e", "ne_s", "e_pool", "e_dep", "e_m", "e_s", "se_n", "s_e", "s_b", "s_m", "s_a", "s_w",
		"sw_n", "w_pool", "w_m", "w_dep", "nw_s", "n_w"])
	for p in [["d_w2", -100, -48], ["d_w1", -45, -48], ["d_m", 0, -48], ["d_e1", 45, -48], ["d_e2", 100, -48]]:
		site.vnode(p[0], Vector3(p[1], 0.3, p[2]))
	site.vchain(["w_dep", "d_w2", "d_w1", "d_m", "d_e1", "d_e2", "e_dep"])
	# The pool spurs: out of the yard, a turnaround at the junction.
	site.vnode("pw_in", Vector3(-124, 0.3, 95))
	site.vnode("pw_out", Vector3(-142, 0.3, 95))
	site.vchain(["pw_in", "pw_out", "w_pool"])
	site.vnode("pe_in", Vector3(124, 0.3, -95))
	site.vnode("pe_out", Vector3(142, 0.3, -95))
	site.vchain(["pe_in", "pe_out", "e_pool"])
	# ---------------- on foot
	var flat := {
		"pw_a": [-132, 87], "pw_b": [-132, 103], "pw_c": [-116, 87], "pw_d": [-116, 103], "pw_gate": [-106, 103],
		"pe_a": [132, -87], "pe_b": [132, -103], "pe_c": [116, -87], "pe_d": [116, -103], "pe_gate": [106, -103],
		"s_hub": [-72, 96], "e_hub": [104, -70], "alley_w": [-72, 52], "stall_s": [-30, 14], "dep_n": [-28, -50], "dep_m": [0, -48], "dep_we": [-44, -48], "dep_ws": [-42, -39], "dep_sw": [-32, -38],
		"off_n": [-30, -60], "dep_s": [30, -44], "off_s": [30, -35], "mk_w": [-72, 24], "mk_c": [-52, 24], "mk_e": [-30, 24],
		"alley_a": [-10, 10], "alley_b": [-10, 34], "ct_w": [32, 38], "ct_c": [54, 42], "ct_e": [66, 42], "ct_n": [54, 26],
		"w_gr": [-2, -12], "p_gr": [58, 13], "e_gr": [114, -10], "bal_foot": [96, -12], "n_lane": [-52, -42], "ml_n": [-52, 0], "r_hub": [84, 14]}
	for id in flat:
		site.node(id, Vector3(flat[id][0], 0.2, flat[id][1]))
	site.node("w_top", Vector3(14, WALK + 0.2, -12))
	site.node("w_mid", Vector3(40, WALK + 0.2, -12))
	site.node("pad", Vector3(60, WALK + 0.2, -12))
	site.node("pad_s", Vector3(58, WALK + 0.2, -3))
	site.node("a_top", Vector3(62, ROOF + 0.2, -22))
	site.node("roof", Vector3(77, ROOF + 0.2, -13))
	site.node("b_top", Vector3(95, ROOF + 0.2, -22))
	site.node("bal", Vector3(95, WALK + 0.2, -10))
	site.node("bal_s", Vector3(95, WALK + 0.2, -4.5))
	site.node("bal_e", Vector3(98, WALK + 0.2, -10))
	site.chain(["pw_a", "pw_c", "pw_d", "pw_b", "pw_a"])
	site.chain(["pw_c", "pw_gate", "s_hub", "alley_w", "mk_w", "mk_c", "mk_e", "stall_s", "alley_a", "alley_b", "ct_w", "ct_c", "ct_e"])
	site.chain(["ct_c", "ct_n", "ct_w"])
	site.chain(["mk_c", "ml_n", "n_lane", "dep_we", "dep_n", "dep_m", "dep_s", "off_s"])
	site.chain(["dep_n", "off_n"])
	site.chain(["dep_we", "dep_ws", "dep_sw", "w_gr", "w_top", "w_mid", "pad", "a_top", "roof", "b_top", "bal_s", "bal", "bal_e", "e_gr"])
	site.chain(["pad", "pad_s", "p_gr", "ct_w"])
	site.chain(["roof", "r_hub"])
	site.chain(["pe_a", "pe_c", "pe_d", "pe_b", "pe_a"])
	site.chain(["pe_c", "pe_gate", "e_hub", "e_gr"])
	site.chain(["r_hub", "p_gr"])
	site.chain(["alley_a", "w_gr"])
	site.chain(["r_hub", "e_gr"])
	site.chain(["e_gr", "bal_foot"])

