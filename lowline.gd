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
	_living(site)
	_home_residents(site)
	LowlineTransit.build(site, root.get_node("LowlineCivilians"))
	_depot(site)
	_market(site)
	_court(site)
	_radio(site)
	for k in 2:
		_pool(site, k)
	_expressway(site)
	_graphs(site)
	_loot(site)
	_lamps(site)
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
		var mat := _m(BRICK.lerp(CONCRETE, 0.25 * (i % 3)))
		if i == 16:
			# A public house in place of the solid block; its cellar is below the street.
			_room(site, b[0], b[1], b[2], b[3], 5.0, "s", 0.0, 5.0, mat)
			_box(site, b[0], b[1], b[2], b[3], 5.4, b[4], mat)
		elif i == 0:
			_box(site, b[0], b[1], b[2], b[3], 0, b[4], mat)
		else:
			_home(site, b, mat, i)
		# Lit windows are drawn by the facade surface (arena_art.gd); here only the sign.
		_trim(site, (b[0] + b[1]) * 0.5 - 2, (b[0] + b[1]) * 0.5 + 2, b[3], b[3] + 0.1, 8.5, 9.1, _m(CYAN, 0.0, 0.4, 1.6))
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
	if x1 - x0 > 18.0 and z1 - z0 > 18.0:
		# Divide larger ground floors into two rooms, with a clear doorway.
		var middle := (z0 + z1) * 0.5
		_box(site, cx - 0.18, cx + 0.18, z0 + 0.5, middle - 1.6, 0, 3.5, wall)
		_box(site, cx - 0.18, cx + 0.18, middle + 1.6, z1 - 0.5, 0, 3.5, wall)
		_trim(site, cx - 0.24, cx + 0.24, middle - 1.6, middle + 1.6, 3.0, 3.5, wood)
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
	_box(site, -20, 20, -106, -80, -4.4, -4.0, wall)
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

